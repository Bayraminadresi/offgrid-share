import 'dart:async';

import 'package:flutter/services.dart';

/// Thin wrapper around the single native MethodChannel.
class NativeBridge {
  static const MethodChannel _ch = MethodChannel('offgrid_share/native');

  static final StreamController<void> _hotspotStopped = StreamController<void>.broadcast();
  static final StreamController<void> _networkLost = StreamController<void>.broadcast();
  static final StreamController<List<Map<String, dynamic>>> _sharedFiles =
      StreamController<List<Map<String, dynamic>>>.broadcast();

  /// Fires when Android closes the local-only hotspot.
  static Stream<void> get hotspotStopped => _hotspotStopped.stream;

  /// Fires when the joined hotspot network is lost.
  static Stream<void> get networkLost => _networkLost.stream;

  /// Files shared into the running app (onNewIntent).
  static Stream<List<Map<String, dynamic>>> get sharedFiles => _sharedFiles.stream;

  /// Registers the handler for Kotlin -> Dart calls.
  static void init() {
    _ch.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'hotspotStopped':
          _hotspotStopped.add(null);
        case 'networkLost':
          _networkLost.add(null);
        case 'sharedFiles':
          _sharedFiles.add(_fileList(call.arguments));
      }
    });
  }

  static List<Map<String, dynamic>> _fileList(Object? raw) => [
        for (final e in (raw as List? ?? const [])) Map<String, dynamic>.from(e as Map),
      ];

  static Future<String> deviceModel() async =>
      await _ch.invokeMethod<String>('deviceModel') ?? 'Android';

  static Future<int> sdkInt() async => await _ch.invokeMethod<int>('sdkInt') ?? 30;

  static Future<bool> isLocationEnabled() async =>
      await _ch.invokeMethod<bool>('isLocationEnabled') ?? false;

  static Future<void> openLocationSettings() => _ch.invokeMethod('openLocationSettings');

  /// Returns {ssid, password, security, ip}. Throws PlatformException('hotspot_failed').
  static Future<Map<String, dynamic>> startHotspot() async =>
      Map<String, dynamic>.from(await _ch.invokeMethod<Map>('startHotspot') ?? const {});

  static Future<void> stopHotspot() => _ch.invokeMethod('stopHotspot');

  static Future<bool> joinNetwork(String ssid, String password, int security) async =>
      await _ch.invokeMethod<bool>(
          'joinNetwork', {'ssid': ssid, 'password': password, 'security': security}) ??
      false;

  static Future<void> leaveNetwork() => _ch.invokeMethod('leaveNetwork');
}
