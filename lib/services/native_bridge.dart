import 'package:flutter/services.dart';

/// Thin wrapper around the single native MethodChannel.
class NativeBridge {
  static const MethodChannel _ch = MethodChannel('offgrid_share/native');

  /// Registers the handler for Kotlin -> Dart calls.
  static void init() {
    _ch.setMethodCallHandler((call) async {});
  }

  static Future<String> deviceModel() async =>
      await _ch.invokeMethod<String>('deviceModel') ?? 'Android';

  static Future<int> sdkInt() async => await _ch.invokeMethod<int>('sdkInt') ?? 30;
}
