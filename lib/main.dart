import 'package:flutter/material.dart';
import 'communication.dart';
import 'tts.dart';

void main() {
  runApp(const MaterialApp(home: BlePage(), debugShowCheckedModeBanner: false));
}

class BlePage extends StatefulWidget {
  const BlePage({super.key});

  @override
  State<BlePage> createState() => _BlePageState();
}

class _BlePageState extends State<BlePage> {
  final BleCommunication _ble = BleCommunication();

  String _logText = "準備就緒";
  String _receivedData = "等待數據";
  bool _isConnected = false;

  @override
  void initState() {
    super.initState();

    TTSHelper.init();

    // 1. 監聽日誌
    _ble.logStream.listen((message) {
      setState(() => _logText = message);
    });
    // 2. 監聽連接狀態
    _ble.connectionStream.listen((connected) {
      setState(() {
        _isConnected = connected;
        _receivedData = connected ? "已連線\n等待傳送..." : "已斷線";
      });
    });

    // 3. ★ 監聽數據流 (這是自動更新的關鍵)
    _ble.dataStream.listen((data) {
      setState(() {
        _receivedData = data.split(' ')[0] + "公里"; // 一收到資料，馬上更新 UI
      });

      if(data.isNotEmpty){
        String modified_data = "限速" + data.split(' ')[0] + "公里";
        TTSHelper.speakDataTwice(modified_data);
      }
    });

    _ble.checkPermissions();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("速限即時判斷"),
        backgroundColor: Colors.blueAccent,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            // 狀態列
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(8),
              ),
              width: double.infinity,
              child: Text(
                "系統訊息: $_logText",
                style: TextStyle(color: Colors.grey[700], fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 20),

            // 連接/斷開 按鈕
            if (!_isConnected)
              ElevatedButton.icon(
                onPressed: () => _ble.scanAndConnect(),
                icon: const Icon(Icons.bluetooth_searching),
                label: const Text("掃描並連接"),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: () => _ble.disconnect(),
                icon: const Icon(Icons.bluetooth_disabled),
                label: const Text("斷開連接"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),

            const Spacer(),

            // --- 圓形資料顯示區 ---
            Stack(
              alignment: Alignment.center,
              children: [
                // 外圈動畫效果 (可選：讓它看起來像在運作)
                if (_isConnected)
                  CircularProgressIndicator(
                    value: null, // 轉圈圈動畫
                    strokeWidth: 1,
                    color: Colors.blue.withOpacity(0.3),
                  ),

                // 實體外圈
                Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isConnected ? Colors.blue.withOpacity(0.05) : Colors.grey.withOpacity(0.05),
                    border: Border.all(
                      color: _isConnected ? Colors.blue : Colors.grey,
                      width: 4,
                    ),
                  ),
                ),
                // 內圈內容
                Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        spreadRadius: 2,
                      )
                    ],
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text("限速", style: TextStyle(color: Colors.grey, fontSize: 14)),
                          const SizedBox(height: 10),
                          Text(
                            _receivedData,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: _isConnected ? Colors.blue[800] : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const Spacer(),
          ],
        ),
      ),
    );
  }
}