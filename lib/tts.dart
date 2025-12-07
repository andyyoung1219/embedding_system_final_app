import 'package:flutter_tts/flutter_tts.dart';

class TTSHelper {
  static final FlutterTts _flutterTts = FlutterTts();
  static bool _isInitialized = false;
  static DateTime? _lastSpokenTime;

  // 初始化 TTS 設定
  static Future<void> init() async {
    if (_isInitialized) return;

    try {
      // 取得可用語音
      // List<dynamic> voices = await _flutterTts.getVoices;
      // print("可用語音: $voices");

      await _flutterTts.setEngine("com.google.android.tts");
      await _flutterTts.setLanguage("zh-TW");
      await _flutterTts.setSpeechRate(0.5);
      await _flutterTts.setVolume(1.0);
      await _flutterTts.setPitch(1.0);

      _isInitialized = true;
      print("TTS 初始化完成");
    } catch (e) {
      print("TTS 初始化失敗: $e");
    }
  }

  static Future<void> speakDataTwice(String message) async {
    if (!_isInitialized) {
      await init();
    }
    try {
      await _flutterTts.stop();

      String textToSpeak = "$message 。。。。。。。。 $message";

      await _flutterTts.speak(textToSpeak);
    } catch (e) {
      print("語音播報失敗: $e");
    }
  }


}