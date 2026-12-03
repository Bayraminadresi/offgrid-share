import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/identity.dart';
import '../core/pairing.dart';
import '../models/peer.dart';
import 'app_runtime.dart';
import 'discovery.dart';
import 'native_bridge.dart';
import 'settings_service.dart';
import 'transfer_controller.dart';
import 'transfer_server.dart';

enum HostState { idle, starting, open, closed, failed }

/// B mode, host side: local-only hotspot + QR with network, address, key and token.
class HostSession extends ChangeNotifier {
  HostSession._();
  static final HostSession instance = HostSession._();

  HostState state = HostState.idle;
  String qrData = '';
  String ssid = '';
  String? joinedName;

  /// The phone that joined this network (send files back to it).
  Peer? joinedPeer;
  String? errorCode;
  String _token = '';
  StreamSubscription<void>? _stoppedSub;

  bool get isOpen => state == HostState.open || state == HostState.starting;

  Future<void> start() async {
    if (isOpen) return;
    state = HostState.starting;
    joinedName = null;
    joinedPeer = null;
    errorCode = null;
    notifyListeners();
    AppRuntime.instance.hostActive = true;
    try {
      await AppRuntime.instance.startServices();
      final r = await NativeBridge.startHotspot();
      final ip = '${r['ip'] ?? ''}';
      if (ip.isEmpty) throw PlatformException(code: 'hotspot_failed', message: 'no ip');
      ssid = '${r['ssid']}';
      _token = randomHex(16);
      qrData = jsonEncode({
        'app': 'ogs',
        'v': 1,
        'ssid': ssid,
        'pw': '${r['password']}',
        'sec': (r['security'] as num?)?.toInt() ?? 1,
        'ip': ip,
        'port': TransferServer.instance.port,
        'fp': Identity.instance.fingerprint,
        'tk': _token,
        'name': Settings.instance.deviceName,
      });
      final c = TransferController.instance;
      c.tokenValid = (tk) => isOpen && tk == _token;
      c.onHello = (peer) {
        Discovery.instance.addManual(peer);
        joinedName = peer.name;
        joinedPeer = peer;
        notifyListeners();
      };
      _stoppedSub ??= NativeBridge.hotspotStopped.listen((_) => _closed(HostState.closed));
      state = HostState.open;
      notifyListeners();
    } catch (e) {
      try {
        await NativeBridge.stopHotspot();
      } catch (_) {}
      errorCode = 'hotspot_failed';
      _closed(HostState.failed);
    }
  }

  Future<void> stop() async {
    if (!isOpen) return;
    try {
      await NativeBridge.stopHotspot();
    } catch (_) {}
    _closed(HostState.closed);
  }

  void _closed(HostState s) {
    state = s;
    _token = '';
    qrData = '';
    joinedName = null;
    joinedPeer = null;
    final c = TransferController.instance;
    c.tokenValid = (_) => false;
    c.onHello = null;
    Discovery.instance.clearManual();
    AppRuntime.instance.hostActive = false;
    AppRuntime.instance.sessionEnded();
    notifyListeners();
  }
}
