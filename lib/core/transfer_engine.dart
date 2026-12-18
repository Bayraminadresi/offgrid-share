import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../models/send_file.dart';
import 'handshake.dart' show frameTimeout, peerDecisionTimeout;
import 'protocol.dart';

const dataIdleTimeout = Duration(seconds: 30);
const _flushEvery = 8 * 1024 * 1024;

/// Received bytes are gathered into blocks of this size before they go to the file
/// (TLS delivers ~16 KB pieces; one file write per piece is slow).
const _writeBlock = 1 << 20;

enum TransferOutcome { ok, rejected, busy, cancelled, failed }

class OfferFile {
  final String name;
  final int size;
  const OfferFile(this.name, this.size);
}

class ReceivedFile {
  final String name;
  final int size;
  final String? uri;
  const ReceivedFile(this.name, this.size, this.uri);
}

class TransferResult {
  final TransferOutcome outcome;

  /// Error code from "## Strings" when [outcome] is failed.
  final String? errorCode;
  final List<ReceivedFile> received;
  const TransferResult(this.outcome, {this.errorCode, this.received = const []});
}

/// Set by the UI; the engine reacts by stopping the transfer.
class CancelSignal {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final l in List.of(_listeners)) {
      l();
    }
  }

  void onCancel(void Function() f) => _cancelled ? f() : _listeners.add(f);
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

class _PeerCancelled implements Exception {}

String _codeFor(Object e) {
  if (e is TimeoutException) return 'timeout';
  if (e is ProtocolException) return e.message == 'eof' ? 'connection_lost' : 'protocol';
  if (e is SocketException || e is TlsException) return 'connection_lost';
  if (e is FileSystemException) return 'io';
  return 'io';
}

/// Sends [files] after a successful handshake. [onProgress] gets
/// (file index, bytes done in that file).
Future<TransferResult> runSender(
  SecureSocket socket,
  ByteReader reader,
  List<SendFile> files, {
  void Function(int index, int done)? onProgress,
  void Function()? onAccepted,
  CancelSignal? cancel,
  bool corruptHashForTest = false,
}) async {
  final signal = cancel ?? CancelSignal();
  signal.onCancel(socket.destroy);
  Timer? watchdog;
  Object? peer; // frame or error from the peer while sending
  Future<Object>? watch;
  try {
    socket.add(encodeFrame({
      't': Msg.offer,
      'files': [for (final f in files) {'name': f.name, 'size': f.size}],
    }));
    await socket.flush();
    final ans = await reader.readFrame(timeout: peerDecisionTimeout);
    if (ans['t'] == Msg.cancel) throw _PeerCancelled();
    if (ans['t'] != Msg.answer) throw ProtocolException('expected answer');
    if (ans['accept'] != true) {
      socket.destroy();
      return const TransferResult(TransferOutcome.rejected);
    }
    onAccepted?.call();

    // One pending read watches for done / cancel / error from the receiver.
    watch = reader.readFrame().then<Object>((m) => m, onError: (Object e) => e);
    watch.then((v) => peer = v);

    // Data-idle watchdog: no bytes handed to the socket for 30 s -> abort.
    var lastMove = DateTime.now();
    var idle = false;
    watchdog = Timer.periodic(const Duration(seconds: 5), (_) {
      if (DateTime.now().difference(lastMove) > dataIdleTimeout) {
        idle = true;
        socket.destroy();
      }
    });

    for (var i = 0; i < files.length; i++) {
      if (signal.isCancelled || peer != null) break;
      final f = files[i];
      // Native digest when the file offers one (no hashing on the UI isolate).
      final nativeDigest = f.digest;
      final ds = _DigestSink();
      final hs = nativeDigest == null ? sha256.startChunkedConversion(ds) : null;
      var done = 0;
      String? nativeHash;
      try {
        await socket.addStream(f.open().map((c) {
          hs?.add(c);
          done += c.length;
          lastMove = DateTime.now();
          onProgress?.call(i, done);
          return c;
        }));
        if (nativeDigest != null) nativeHash = await nativeDigest();
      } catch (e) {
        if (idle) throw TimeoutException('idle');
        rethrow;
      } finally {
        await f.close();
      }
      hs?.close();
      if (done != f.size) throw const FileSystemException('size changed');
      var hash = nativeHash ?? ds.value.toString();
      if (corruptHashForTest) hash = hash.replaceRange(0, 1, hash[0] == '0' ? '1' : '0');
      socket.add(encodeFrame({'t': Msg.fileDone, 'i': i, 'sha256': hash}));
      lastMove = DateTime.now();
    }
    if (signal.isCancelled) return const TransferResult(TransferOutcome.cancelled);
    await socket.flush();
    watchdog.cancel();
    final res = await watch.timeout(const Duration(seconds: 60));
    return _senderResult(res, socket);
  } catch (e) {
    watchdog?.cancel();
    socket.destroy();
    if (signal.isCancelled) return const TransferResult(TransferOutcome.cancelled);
    // The peer may have explained why it closed (cancel / error) just before.
    if (watch != null && peer == null) {
      try {
        peer = await watch.timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
    if (peer is Map) return _senderResult(peer!, socket);
    if (e is _PeerCancelled) return const TransferResult(TransferOutcome.cancelled);
    return TransferResult(TransferOutcome.failed, errorCode: _codeFor(e));
  }
}

TransferResult _senderResult(Object res, SecureSocket socket) {
  socket.destroy();
  if (res is Map) {
    switch (res['t']) {
      case Msg.done:
        return const TransferResult(TransferOutcome.ok);
      case Msg.cancel:
        return const TransferResult(TransferOutcome.cancelled);
      case Msg.error:
        return TransferResult(TransferOutcome.failed, errorCode: '${res['code']}');
    }
    return const TransferResult(TransferOutcome.failed, errorCode: 'protocol');
  }
  return TransferResult(TransferOutcome.failed, errorCode: _codeFor(res));
}

/// Receives an offer after a successful handshake.
Future<TransferResult> runReceiver(
  SecureSocket socket,
  ByteReader reader, {
  required Future<bool> Function(List<OfferFile> files) decideOffer,
  required Future<ReceiveTarget> Function(String name) createTarget,
  void Function(int index, int done)? onProgress,
  CancelSignal? cancel,
}) async {
  final signal = cancel ?? CancelSignal();
  final received = <ReceivedFile>[];
  ReceiveTarget? current;
  var inData = false;

  void sendAndClose(Map<String, dynamic> m) {
    try {
      socket.add(encodeFrame(m));
    } catch (_) {}
    Future.delayed(const Duration(milliseconds: 300), socket.destroy);
  }

  signal.onCancel(() => sendAndClose({'t': Msg.cancel}));
  try {
    final offer = await reader.readFrame(timeout: frameTimeout);
    if (offer['t'] == Msg.cancel) throw _PeerCancelled();
    if (offer['t'] != Msg.offer) throw ProtocolException('expected offer');
    final files = [
      for (final f in (offer['files'] as List))
        OfferFile(_safeName('${(f as Map)['name']}'), (f['size'] as num).toInt()),
    ];
    final accept = await decideOffer(files);
    if (signal.isCancelled) return const TransferResult(TransferOutcome.cancelled);
    socket.add(encodeFrame({'t': Msg.answer, 'accept': accept}));
    await socket.flush();
    if (!accept) {
      Future.delayed(const Duration(milliseconds: 300), socket.destroy);
      return const TransferResult(TransferOutcome.rejected);
    }

    for (var i = 0; i < files.length; i++) {
      final f = files[i];
      final target = await createTarget(f.name);
      current = target;
      final nativeDigest = target.digest;
      final ds = _DigestSink();
      final hs = nativeDigest == null ? sha256.startChunkedConversion(ds) : null;
      var done = 0;
      var sinceFlush = 0;
      final block = BytesBuilder(copy: false);
      void writeBlock() {
        final b = block.takeBytes();
        hs?.add(b);
        target.sink.add(b);
      }

      inData = true;
      await for (final chunk in reader.readBytes(f.size, idleTimeout: dataIdleTimeout)) {
        if (signal.isCancelled) throw _PeerCancelled();
        block.add(chunk);
        done += chunk.length;
        sinceFlush += chunk.length;
        if (block.length >= _writeBlock) writeBlock();
        if (sinceFlush >= _flushEvery) {
          await target.sink.flush();
          sinceFlush = 0;
        }
        onProgress?.call(i, done);
      }
      if (block.isNotEmpty) writeBlock();
      inData = false;
      hs?.close();
      onProgress?.call(i, done);
      final fd = await reader.readFrame(timeout: dataIdleTimeout);
      if (fd['t'] == Msg.cancel) throw _PeerCancelled();
      if (fd['t'] != Msg.fileDone || fd['i'] != i) throw ProtocolException('expected file_done');
      final got = nativeDigest != null ? await nativeDigest() : ds.value.toString();
      if (fd['sha256'] != got) {
        current = null;
        await target.discard();
        sendAndClose({'t': Msg.error, 'code': 'hash'});
        return TransferResult(TransferOutcome.failed, errorCode: 'hash', received: received);
      }
      current = null;
      final uri = await target.commit();
      received.add(ReceivedFile(f.name, f.size, uri));
    }
    socket.add(encodeFrame({'t': Msg.done}));
    await socket.flush();
    Future.delayed(const Duration(seconds: 1), socket.destroy);
    return TransferResult(TransferOutcome.ok, received: received);
  } catch (e) {
    final partial = current;
    if (partial != null) {
      try {
        await partial.discard();
      } catch (_) {}
    }
    if (signal.isCancelled || e is _PeerCancelled) {
      if (!signal.isCancelled) socket.destroy();
      return TransferResult(TransferOutcome.cancelled, received: received);
    }
    // A clean EOF in the middle of file data means the sender stopped on purpose.
    if (inData && e is ProtocolException && e.message == 'eof') {
      socket.destroy();
      return TransferResult(TransferOutcome.cancelled, received: received);
    }
    final code = _codeFor(e);
    if (code == 'io') {
      sendAndClose({'t': Msg.error, 'code': 'io'});
    } else {
      socket.destroy();
    }
    return TransferResult(TransferOutcome.failed, errorCode: code, received: received);
  }
}

/// Strips path separators so a peer cannot write outside the target folder.
String _safeName(String name) {
  final base = name.split(RegExp(r'[\\/]')).last.trim();
  if (base.isEmpty || base == '.' || base == '..') return 'file';
  return base;
}
