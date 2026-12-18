import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/handshake.dart';
import '../core/identity.dart';
import '../core/protocol.dart';
import '../core/transfer_engine.dart';
import '../models/peer.dart';
import '../models/send_file.dart';
import '../strings.dart';
import '../widgets/format.dart';
import 'history_store.dart';
import 'native_bridge.dart';
import 'peer_store.dart';
import 'settings_service.dart';
import 'transfer_server.dart';

enum TransferPhase { idle, connecting, pairing, waitingAnswer, transferring, finished }

class FileProgress {
  final String name;
  final int size;
  int done = 0;

  /// Sent: the source uri. Received: the saved file's uri (set when the transfer ends).
  String? uri;
  FileProgress(this.name, this.size, [this.uri]);
}

/// The single active transfer (send or receive) and its UI state.
class TransferController extends ChangeNotifier {
  TransferController();
  static final TransferController instance = TransferController();

  // Dependencies (replaced in tests).
  Identity Function() identity = () => Identity.instance;
  String Function() myName = () => Settings.instance.deviceName;
  int Function() myPort = () => TransferServer.instance.port;
  bool Function(String fp) isPaired = (fp) => PeerStore.instance.isPaired(fp);
  Future<void> Function(String fp, String name) addPeer = (fp, n) => PeerStore.instance.add(fp, n);
  Future<void> Function(HistoryEntry e) addHistory = (e) => HistoryStore.instance.add(e);
  Future<ReceiveTarget> Function(String name) createTarget = createMediaStoreTarget;
  bool keepAliveEnabled = true;

  // Hooks from HostSession (B mode).
  bool Function(String tk) tokenValid = (_) => false;
  void Function(Peer peer)? onHello;

  // UI hooks set by the app.
  Future<bool> Function(String code, String peerName)? onPairingCode;
  Future<bool> Function(String peerName, List<OfferFile> files, int total)? onIncomingOffer;
  VoidCallback? onTransferStarted;

  TransferPhase phase = TransferPhase.idle;
  String direction = 'send';
  String peerName = '';
  List<FileProgress> files = [];

  /// The phone of the last transfer, so the UI can send (back) to it right away.
  Peer? lastPeer;
  int speedBps = 0;

  /// Bytes per second over the whole data phase; set when a transfer ends.
  int avgBps = 0;

  /// Length of the data phase (first byte to end); set when a transfer ends.
  Duration elapsed = Duration.zero;

  /// Wi-Fi band and link speed of this phone, e.g. "5 GHz · 866 Mbps" ("" = unknown).
  String link = '';
  DateTime? _dataStart;
  TransferOutcome? outcome;
  String? errorCode;

  CancelSignal? _cancel;
  Timer? _speedTimer;
  int _lastTotal = 0;
  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);

  bool get active => phase != TransferPhase.idle && phase != TransferPhase.finished;

  int get totalBytes => files.fold(0, (a, f) => a + f.size);
  int get doneBytes => files.fold(0, (a, f) => a + f.done);

  void _set(TransferPhase p) {
    phase = p;
    notifyListeners();
  }

  Future<bool> _confirm(String code, String name) async {
    peerName = name;
    _set(TransferPhase.pairing);
    final hook = onPairingCode;
    final ok = hook == null ? false : await hook(code, name);
    if (phase == TransferPhase.pairing) _set(TransferPhase.connecting);
    return ok;
  }

  void _progress(int i, int done) {
    if (i < files.length) files[i].done = done;
    final now = DateTime.now();
    if (now.difference(_lastNotify).inMilliseconds >= 100) {
      _lastNotify = now;
      notifyListeners();
    }
  }

  void _startTransferring() {
    _lastTotal = 0;
    speedBps = 0;
    _dataStart = DateTime.now();
    if (keepAliveEnabled) {
      NativeBridge.wifiLink().then((l) {
        link = l;
        notifyListeners();
      }).catchError((Object _) {});
    }
    _set(TransferPhase.transferring);
    _keepAliveStart();
    _speedTimer?.cancel();
    _speedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final total = doneBytes;
      speedBps = total - _lastTotal;
      _lastTotal = total;
      _keepAliveUpdate();
      notifyListeners();
    });
  }

  /// Sends [sendFiles] to [peer]. Returns when the transfer has ended.
  Future<void> send(Peer peer, List<SendFile> sendFiles) async {
    if (active) return;
    direction = 'send';
    peerName = peer.name;
    lastPeer = peer;
    files = [for (final f in sendFiles) FileProgress(f.name, f.size, f.uri)];
    _resetStats();
    outcome = null;
    errorCode = null;
    speedBps = 0;
    final cancel = _cancel = CancelSignal();
    _set(TransferPhase.connecting);
    onTransferStarted?.call();
    HandshakeResult hs;
    try {
      hs = await clientHandshake(
        host: peer.host,
        port: peer.port,
        identity: identity(),
        myName: myName(),
        myPort: myPort(),
        isPaired: isPaired,
        confirmCode: _confirm,
        expectedFp: isPaired(peer.fp) ? peer.fp : null,
        onSocket: (s) => cancel.onCancel(s.destroy),
      );
    } on HandshakeException catch (e) {
      final code = cancel.isCancelled ? 'cancelled' : e.code;
      await _finish(code == 'cancelled' ? TransferOutcome.cancelled : TransferOutcome.failed, code);
      return;
    }
    if (hs.busy) {
      await _finish(TransferOutcome.busy, 'busy');
      return;
    }
    peerName = hs.peerName;
    if (hs.paired) await addPeer(hs.peerFp, hs.peerName);
    if (cancel.isCancelled) {
      hs.socket.destroy();
      await _finish(TransferOutcome.cancelled, 'cancelled');
      return;
    }
    _set(TransferPhase.waitingAnswer);
    final r = await runSender(hs.socket, hs.reader, sendFiles,
        cancel: cancel, onAccepted: _startTransferring, onProgress: _progress);
    await _finish(r.outcome, r.errorCode);
  }

  /// Cancels the current transfer (any phase).
  void cancel() => _cancel?.cancel();

  /// Called by [TransferServer] for each accepted connection.
  Future<void> handleIncoming(SecureSocket socket) async {
    if (active) {
      try {
        socket.add(encodeFrame({'t': Msg.busy}));
        await socket.flush();
      } catch (_) {}
      socket.destroy();
      return;
    }
    direction = 'receive';
    peerName = '';
    files = [];
    _resetStats();
    outcome = null;
    errorCode = null;
    final cancel = _cancel = CancelSignal();
    phase = TransferPhase.connecting; // silent until pairing or offer
    HandshakeResult hs;
    try {
      hs = await serverHandshake(
        socket: socket,
        identity: identity(),
        myName: myName(),
        isPaired: isPaired,
        tokenValid: tokenValid,
        confirmCode: _confirm,
      );
    } catch (_) {
      _reset();
      return;
    }
    peerName = hs.peerName;
    if (hs.paired) await addPeer(hs.peerFp, hs.peerName);
    if (hs.purpose == 'hello') {
      onHello?.call(Peer(
          name: hs.peerName,
          host: socket.remoteAddress.address,
          port: hs.peerPort,
          fp: hs.peerFp,
          manual: true));
      socket.destroy();
      _reset();
      return;
    }
    lastPeer = Peer(
        name: hs.peerName, host: socket.remoteAddress.address, port: hs.peerPort, fp: hs.peerFp, manual: true);
    var accepted = false;
    final r = await runReceiver(
      hs.socket,
      hs.reader,
      cancel: cancel,
      createTarget: createTarget,
      onProgress: _progress,
      decideOffer: (offer) async {
        files = [for (final f in offer) FileProgress(f.name, f.size)];
        _set(TransferPhase.waitingAnswer);
        final hook = onIncomingOffer;
        final total = offer.fold<int>(0, (a, f) => a + f.size);
        var ok = false;
        if (hook != null) {
          try {
            ok = await hook(hs.peerName, offer, total).timeout(decisionTimeout);
          } on TimeoutException {
            ok = false;
          }
        }
        if (ok && !cancel.isCancelled) {
          accepted = true;
          _startTransferring();
          onTransferStarted?.call();
        }
        return ok;
      },
    );
    if (!accepted && r.outcome != TransferOutcome.ok) {
      // Rejected or failed before accepting: nothing to show on a transfer screen.
      await _record(r.outcome, r.received);
      _reset();
      return;
    }
    await _finish(r.outcome, r.errorCode, r.received);
  }

  Future<void> _record(TransferOutcome o, [List<ReceivedFile> received = const []]) async {
    final hf = direction == 'receive' && received.isNotEmpty
        ? [for (final f in received) HistoryFile(f.name, f.size, f.uri)]
        : [for (final f in files) HistoryFile(f.name, f.size, f.uri)];
    try {
      await addHistory(HistoryEntry(
          dir: direction == 'send' ? 'sent' : 'received',
          peer: peerName,
          files: hf,
          outcome: o.name,
          at: DateTime.now()));
    } catch (_) {}
  }

  void _resetStats() {
    avgBps = 0;
    elapsed = Duration.zero;
    link = '';
    _dataStart = null;
  }

  Future<void> _finish(TransferOutcome o, String? code, [List<ReceivedFile> received = const []]) async {
    final start = _dataStart;
    if (start != null) {
      elapsed = DateTime.now().difference(start);
      final ms = elapsed.inMilliseconds;
      avgBps = ms <= 0 ? 0 : doneBytes * 1000 ~/ ms;
    }
    _speedTimer?.cancel();
    _speedTimer = null;
    _keepAliveStop();
    _cancel = null;
    outcome = o;
    errorCode = o == TransferOutcome.ok ? null : (code ?? o.name);
    for (final r in received) {
      for (final f in files) {
        if (f.uri == null && f.name == r.name && f.size == r.size) {
          f.uri = r.uri;
          break;
        }
      }
    }
    speedBps = 0;
    _set(TransferPhase.finished);
    await _record(o, received);
  }

  void _reset() {
    _keepAliveStop();
    _speedTimer?.cancel();
    _speedTimer = null;
    _cancel = null;
    _set(TransferPhase.idle);
  }

  /// UI "Done": back to idle after a finished transfer.
  void clear() {
    if (phase == TransferPhase.finished) _reset();
  }

  // Keep-alive foreground service: started when data starts flowing,
  // updated at most once per second (speed timer), stopped on any outcome.
  bool _keepAliveOn = false;

  String _keepAliveText() {
    final total = totalBytes;
    final pct = total == 0 ? 0 : (doneBytes * 100 ~/ total);
    final who = direction == 'send' ? S.toPeer(peerName) : S.fromPeer(peerName);
    return '$who · $pct% · ${S.speed(formatMbs(speedBps))}';
  }

  void _keepAliveStart() {
    if (!keepAliveEnabled || _keepAliveOn) return;
    _keepAliveOn = true;
    NativeBridge.startKeepAlive(S.keepAliveTitle, _keepAliveText(), S.keepAliveTitle)
        .catchError((Object _) {});
  }

  void _keepAliveUpdate() {
    if (!_keepAliveOn) return;
    final total = totalBytes;
    NativeBridge.updateKeepAlive(_keepAliveText(), total == 0 ? 0 : doneBytes * 100 ~/ total)
        .catchError((Object _) {});
  }

  void _keepAliveStop() {
    if (!_keepAliveOn) return;
    _keepAliveOn = false;
    NativeBridge.stopKeepAlive().catchError((Object _) {});
  }
}
