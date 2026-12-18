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

  /// Path of the installed APK, for sharing the app itself.
  static Future<String?> apkPath() => _ch.invokeMethod<String>('apkPath');

  /// Opens a web page in the browser.
  static Future<bool> openUrl(String url) async =>
      await _ch.invokeMethod<bool>('openUrl', {'url': url}) ?? false;

  static Future<int> sdkInt() async => await _ch.invokeMethod<int>('sdkInt') ?? 30;

  static Future<bool> isLocationEnabled() async =>
      await _ch.invokeMethod<bool>('isLocationEnabled') ?? false;

  static Future<bool> isWifiEnabled() async => await _ch.invokeMethod<bool>('isWifiEnabled') ?? true;

  /// Android's Wi-Fi panel (apps cannot turn Wi-Fi on themselves).
  static Future<void> openWifiPanel() => _ch.invokeMethod('openWifiPanel');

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

  /// Returns [{uri, name, size}]; cancel -> [].
  static Future<List<Map<String, dynamic>>> pickFiles({bool media = false}) async =>
      _fileList(await _ch.invokeMethod('pickFiles', {'media': media}));

  /// Returns {fd, name, size}.
  static Future<Map<String, dynamic>> openRead(String uri) async =>
      Map<String, dynamic>.from(await _ch.invokeMethod<Map>('openRead', {'uri': uri}) ?? const {});

  static Future<void> closeFd(int fd) => _ch.invokeMethod('closeFd', {'fd': fd});

  /// Hex SHA-256 of a file read through [openRead], once it has been read to the end.
  static Future<String> readDigest(int fd) async =>
      await _ch.invokeMethod<String>('readDigest', {'fd': fd}) ?? '';

  /// Waits until a pending download is written; returns its hex SHA-256.
  static Future<String> closeDownload(int fd) async {
    final r = await _ch.invokeMethod<Map>('closeDownload', {'fd': fd});
    return '${r?['sha256'] ?? ''}';
  }

  /// Wi-Fi link used for transfers, e.g. "5 GHz · 866 Mbps"; "" if unknown.
  static Future<String> wifiLink() async => await _ch.invokeMethod<String>('wifiLink') ?? '';

  /// Returns {uri, fd} of a pending file in Download/Off-Grid Share.
  static Future<Map<String, dynamic>> createDownload(String name) async =>
      Map<String, dynamic>.from(
          await _ch.invokeMethod<Map>('createDownload', {'name': name}) ?? const {});

  /// Returns {uri, name} (final name after MediaStore rename).
  static Future<Map<String, dynamic>> finishDownload(String uri, int fd) async =>
      Map<String, dynamic>.from(
          await _ch.invokeMethod<Map>('finishDownload', {'uri': uri, 'fd': fd}) ?? const {});

  /// Opens the zxing scanner; null when cancelled.
  static Future<String?> scanQr(String prompt) => _ch.invokeMethod<String>('scanQr', {'prompt': prompt});

  static Future<bool> openUri(String uri) async =>
      await _ch.invokeMethod<bool>('openUri', {'uri': uri}) ?? false;

  /// Files from the launch share intent (then cleared).
  static Future<List<Map<String, dynamic>>> takeSharedFiles() async =>
      _fileList(await _ch.invokeMethod('takeSharedFiles'));

  static Future<void> startKeepAlive(String title, String text, String channel) =>
      _ch.invokeMethod('startKeepAlive', {'title': title, 'text': text, 'channel': channel});

  static Future<void> updateKeepAlive(String text, int percent) =>
      _ch.invokeMethod('updateKeepAlive', {'text': text, 'percent': percent});

  static Future<void> stopKeepAlive() => _ch.invokeMethod('stopKeepAlive');

  static Future<void> deleteDownload(String uri, int fd) =>
      _ch.invokeMethod('deleteDownload', {'uri': uri, 'fd': fd});
}
