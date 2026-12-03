import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/handshake.dart';
import '../core/identity.dart';
import '../models/peer.dart';
import '../strings.dart';
import 'app_runtime.dart';
import 'discovery.dart';
import 'native_bridge.dart';
import 'peer_store.dart';
import 'settings_service.dart';
import 'transfer_controller.dart';
import 'transfer_server.dart';

enum JoinState { idle, scanning, badQr, connecting, connected, failed, lost }

/// Parsed host QR payload.
class HostQr {
  final String ssid, pw, ip, fp, tk, name;
  final int sec, port;
  HostQr(this.ssid, this.pw, this.sec, this.ip, this.port, this.fp, this.tk, this.name);

  /// Null if this is not an Off-Grid Share v1 code.
  static HostQr? parse(String? raw) {
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map || m['app'] != 'ogs' || m['v'] != 1) return null;
      final fp = '${m['fp']}';
      if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(fp)) return null;
      return HostQr('${m['ssid']}', '${m['pw']}', (m['sec'] as num?)?.toInt() ?? 1, '${m['ip']}',
          (m['port'] as num).toInt(), fp, '${m['tk']}', '${m['name']}');
    } catch (_) {
      return null;
    }
  }
}

/// B mode, joiner side: scan QR, join the hotspot, say hello to the host.
class JoinSession extends ChangeNotifier {
  JoinSession._();
  static final JoinSession instance = JoinSession._();

  JoinState state = JoinState.idle;
  String hostName = '';

  /// The receiving phone after a successful join (send to it right away).
  Peer? joinedPeer;
  String? errorCode;
  StreamSubscription<void>? _lostSub;

  bool get isJoined => state == JoinState.connected;

  void _set(JoinState s) {
    state = s;
    notifyListeners();
  }

  /// Opens the scanner; returns when connected or failed.
  Future<void> scanAndJoin() async {
    errorCode = null;
    _set(JoinState.scanning);
    final raw = await NativeBridge.scanQr(S.scanPrompt);
    if (raw == null) {
      _set(JoinState.idle);
      return;
    }
    final qr = HostQr.parse(raw);
    if (qr == null) {
      _set(JoinState.badQr);
      return;
    }
    await join(qr);
  }

  Future<void> join(HostQr qr) async {
    hostName = qr.name;
    _set(JoinState.connecting);
    AppRuntime.instance.joinActive = true;
    if (!await NativeBridge.isWifiEnabled()) {
      _fail('wifi_off');
      return;
    }
    final ok = await NativeBridge.joinNetwork(qr.ssid, qr.pw, qr.sec);
    if (!ok) {
      _fail('join_failed');
      return;
    }
    _lostSub ??= NativeBridge.networkLost.listen((_) => _onLost());
    await AppRuntime.instance.startServices();
    try {
      final hs = await clientHandshake(
        host: qr.ip,
        port: qr.port,
        identity: Identity.instance,
        myName: Settings.instance.deviceName,
        myPort: TransferServer.instance.port,
        isPaired: PeerStore.instance.isPaired,
        confirmCode: TransferController.instance.onPairingCode ?? (_, _) async => false,
        expectedFp: qr.fp,
        qrFp: qr.fp,
        purpose: 'hello',
        tk: qr.tk,
      );
      hs.socket.destroy();
      if (hs.busy) {
        _fail('busy');
        return;
      }
      if (hs.paired) await PeerStore.instance.add(hs.peerFp, hs.peerName);
      hostName = hs.peerName;
      joinedPeer = Peer(name: hs.peerName, host: qr.ip, port: qr.port, fp: hs.peerFp, manual: true);
      Discovery.instance.addManual(joinedPeer!);
      _set(JoinState.connected);
    } on HandshakeException catch (e) {
      await NativeBridge.leaveNetwork();
      _fail(e.code);
    }
  }

  void _fail(String code) {
    errorCode = code;
    joinedPeer = null;
    AppRuntime.instance.joinActive = false;
    AppRuntime.instance.sessionEnded();
    _set(JoinState.failed);
  }

  void _onLost() {
    if (state != JoinState.connected && state != JoinState.connecting) return;
    joinedPeer = null;
    Discovery.instance.clearManual();
    AppRuntime.instance.joinActive = false;
    AppRuntime.instance.sessionEnded();
    _set(JoinState.lost);
  }

  Future<void> leave() async {
    await NativeBridge.leaveNetwork();
    joinedPeer = null;
    Discovery.instance.clearManual();
    AppRuntime.instance.joinActive = false;
    AppRuntime.instance.sessionEnded();
    _set(JoinState.idle);
  }
}
