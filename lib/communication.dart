import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';

class BleCommunication {
  // -------------------------
  // Singleton 設定
  // -------------------------
  static final BleCommunication _instance = BleCommunication._internal();
  factory BleCommunication() => _instance;
  BleCommunication._internal();

  // -------------------------
  // 設定 UUID
  // -------------------------
  final String _serviceUuid = "12345678-1234-5678-1234-56789abcdef0";
  final String _charUuid    = "12345678-1234-5678-1234-56789abcdef1";

  // -------------------------
  // 變數
  // -------------------------
  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _targetCharacteristic;
  StreamSubscription? _scanSubscription;
  StreamSubscription? _notificationSubscription; // 新增：用於管理通知監聽

  // 用於顯示 Log
  final _logController = StreamController<String>.broadcast();
  Stream<String> get logStream => _logController.stream;

  // 用於監聽連接狀態
  final _connectionStateController = StreamController<bool>.broadcast();
  Stream<bool> get connectionStream => _connectionStateController.stream;

  // ★ 新增：用於即時傳送收到的數據給 UI
  final _dataStreamController = StreamController<String>.broadcast();
  Stream<String> get dataStream => _dataStreamController.stream;

  bool get isConnected => _targetCharacteristic != null;

  // -------------------------
  // 1. 請求權限
  // -------------------------
  Future<bool> checkPermissions() async {
    if (Platform.isAndroid) {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      final int sdkInt = androidInfo.version.sdkInt;

      List<Permission> permissionsToRequest = [];
      if (sdkInt >= 31) {
        permissionsToRequest.add(Permission.bluetoothScan);
        permissionsToRequest.add(Permission.bluetoothConnect);
      } else {
        permissionsToRequest.add(Permission.bluetooth);
        permissionsToRequest.add(Permission.location);
      }

      Map<Permission, PermissionStatus> statuses = await permissionsToRequest.request();
      bool allGranted = statuses.values.every((status) => status.isGranted);

      if (!allGranted) {
        _log("權限請求被拒絕");
        openAppSettings();
      }
      return allGranted;
    }
    return true;
  }

  // -------------------------
  // 2. 掃描並連接
  // -------------------------
  Future<void> scanAndConnect() async {
    if (isConnected) return;
    if (!await checkPermissions()) return;

    _log("開始掃描 Raspberry Pi...");

    try {
      await FlutterBluePlus.startScan(
        withServices: [Guid(_serviceUuid)],
        timeout: const Duration(seconds: 10),
      );
    } catch (e) {
      _log("掃描啟動失敗: $e");
      return;
    }

    _scanSubscription = FlutterBluePlus.scanResults.listen((results) async {
      for (ScanResult r in results) {
        if (r.advertisementData.serviceUuids.contains(Guid(_serviceUuid))) {
          _log("找到設備: ${r.device.platformName}");
          await FlutterBluePlus.stopScan();
          _scanSubscription?.cancel();
          await _connectToDevice(r.device);
          break;
        }
      }
    });
  }

  // -------------------------
  // 內部連接邏輯 (包含開啟 Notify)
  // -------------------------
  Future<void> _connectToDevice(BluetoothDevice device) async {
    try {
      _log("正在連接...");
      await device.connect(autoConnect: false);
      _connectedDevice = device;

      device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          _log("已斷線");
          _cleanup();
        }
      });

      _log("正在尋找服務...");
      List<BluetoothService> services = await device.discoverServices();

      bool charFound = false;
      for (var service in services) {
        if (service.uuid.toString() == _serviceUuid) {
          for (var characteristic in service.characteristics) {
            if (characteristic.uuid.toString() == _charUuid) {
              _targetCharacteristic = characteristic;
              charFound = true;
              break;
            }
          }
        }
      }

      if (charFound) {
        _log("連接成功");
        _connectionStateController.add(true);

        await _targetCharacteristic!.setNotifyValue(true);

        // 監聽特徵值變化
        _notificationSubscription = _targetCharacteristic!.lastValueStream.listen((value) {
          if (value.isNotEmpty) {
            String decoded = utf8.decode(value, allowMalformed: true);
            _log("收到資料: $decoded");
            // 將資料推送到 Stream，UI 會自動收到
            _dataStreamController.add(decoded);
          }
        });

      } else {
        _log("未找到目標特徵值");
        await disconnect();
      }

    } catch (e) {
      _log("連接錯誤: $e");
      await disconnect();
    }
  }

  // -------------------------
  // 斷開連接
  // -------------------------
  Future<void> disconnect() async {
    // 記得取消通知監聽
    _notificationSubscription?.cancel();
    if (_connectedDevice != null) {
      await _connectedDevice!.disconnect();
    }
    _cleanup();
  }

  void _cleanup() {
    _connectedDevice = null;
    _targetCharacteristic = null;
    _connectionStateController.add(false);
  }

  void _log(String message) {
    print("[BLE] $message");
    _logController.add(message);
  }

  void dispose() {
    _logController.close();
    _connectionStateController.close();
    _dataStreamController.close();
  }
}