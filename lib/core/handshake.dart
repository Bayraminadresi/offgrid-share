import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'identity.dart';
import 'pairing.dart';
import 'protocol.dart';

const tlsTimeout = Duration(seconds: 10);
const frameTimeout = Duration(seconds: 15);
const decisionTimeout = Duration(seconds: 60);
// The peer may take the full decision time, plus network slack.
const peerDecisionTimeout = Duration(seconds: 75);

/// Handshake failure with an error code from "## Strings".
class HandshakeException implements Exception {
  final String code;
  HandshakeException(this.code);
  @override
  String toString() => 'HandshakeException($code)';
}

class HandshakeResult {
  final SecureSocket socket;
  final ByteReader reader;
  final String peerName;
  final String peerFp;
  final int peerPort;
  final String purpose;

  /// True when the peer was not paired before this handshake (store it).
  final bool paired;

  /// Server answered `busy` (client side only); socket is already closed.
  final bool busy;

  HandshakeResult({
    required this.socket,
    required this.reader,
    required this.peerName,
    required this.peerFp,
    required this.peerPort,
    required this.purpose,
    required this.paired,
    this.busy = false,
  });
}

typedef ConfirmCode = Future<bool> Function(String code, String peerName);

String _sha256Hex(List<int> b) => sha256.convert(b).toString();

void _send(SecureSocket s, Map<String, dynamic> m) => s.add(encodeFrame(m));

Future<Map<String, dynamic>> _expect(ByteReader r, String type, Duration timeout) async {
  final f = await r.readFrame(timeout: timeout);
  if (f['t'] == Msg.cancel) throw HandshakeException('cancelled');
  if (f['t'] != type) throw ProtocolException('expected $type, got ${f['t']}');
  return f;
}

Future<bool> _confirm(ConfirmCode confirm, String code, String name) async {
  try {
    return await confirm(code, name).timeout(decisionTimeout);
  } on TimeoutException {
    return false;
  }
}

/// Both sides confirm the code and exchange `pair{ok}`.
Future<void> _pairStep(SecureSocket s, ByteReader r, ConfirmCode confirm, String code,
    String peerName) async {
  final ok = await _confirm(confirm, code, peerName);
  _send(s, {'t': Msg.pair, 'ok': ok});
  await s.flush();
  if (!ok) throw HandshakeException('pairing_failed');
  final peer = await _expect(r, Msg.pair, peerDecisionTimeout);
  if (peer['ok'] != true) throw HandshakeException('pairing_failed');
}

HandshakeException _wrap(Object e) {
  if (e is HandshakeException) return e;
  if (e is TimeoutException) return HandshakeException('timeout');
  if (e is ProtocolException) return HandshakeException(e.message == 'eof' ? 'connection_lost' : 'protocol');
  if (e is SocketException || e is TlsException) return HandshakeException('connection_lost');
  return HandshakeException('protocol');
}

/// Connects to [host]:[port] and runs steps 1–8 as client.
Future<HandshakeResult> clientHandshake({
  required String host,
  required int port,
  required Identity identity,
  required String myName,
  required int myPort,
  required bool Function(String fp) isPaired,
  required ConfirmCode confirmCode,
  String? expectedFp,
  String? qrFp,
  String purpose = 'send',
  String? tk,
  void Function(SecureSocket socket)? onSocket,
}) async {
  final SecureSocket socket;
  try {
    socket = await SecureSocket.connect(host, port,
        onBadCertificate: (_) => true, timeout: tlsTimeout);
  } catch (e) {
    throw _wrap(e);
  }
  onSocket?.call(socket);
  final reader = ByteReader(socket);
  try {
    // 1. Pin the server certificate.
    final fS = Identity.fingerprintOfDer(socket.peerCertificate!.der);
    if (expectedFp != null && fS != expectedFp) throw HandshakeException('identity_mismatch');

    // 2. hello_s (or busy).
    final first = await reader.readFrame(timeout: frameTimeout);
    if (first['t'] == Msg.busy) {
      socket.destroy();
      return HandshakeResult(
          socket: socket, reader: reader, peerName: '', peerFp: fS, peerPort: port,
          purpose: purpose, paired: false, busy: true);
    }
    if (first['t'] != Msg.helloS) throw ProtocolException('expected hello_s');
    final serverName = '${first['name']}';
    final commit = '${first['commit']}';

    // 3. hello_c with signature over commit + fS.
    final alreadyPaired = isPaired(fS);
    final clientTrusts = alreadyPaired || (qrFp != null && fS == qrFp);
    final nC = randomHex(32);
    _send(socket, {
      't': Msg.helloC,
      'v': protocolVersion,
      'name': myName,
      'cert': identity.certPem,
      'port': myPort,
      'nonce': nC,
      'sig': identity.sign(utf8.encode(commit + fS)),
      'purpose': purpose,
      'trusted': clientTrusts,
      if (tk != null) 'tk': tk,
    });
    await socket.flush();

    // 5. reveal: check commitment.
    final reveal = await _expect(reader, Msg.reveal, frameTimeout);
    final nS = '${reveal['nonce']}';
    if (_sha256Hex(hexToBytes(nS)) != commit) throw ProtocolException('bad commit');
    final serverTrusts = reveal['trusted'] == true;

    // 6. Pairing code if either side does not trust the other.
    if (!(serverTrusts && clientTrusts)) {
      final code = pairingCode(fS, identity.fingerprint, nS, nC);
      await _pairStep(socket, reader, confirmCode, code, serverName);
    }
    return HandshakeResult(
        socket: socket, reader: reader, peerName: serverName, peerFp: fS, peerPort: port,
        purpose: purpose, paired: !alreadyPaired);
  } catch (e) {
    socket.destroy();
    throw _wrap(e);
  }
}

/// Runs steps 2–8 as server on an accepted [socket].
Future<HandshakeResult> serverHandshake({
  required SecureSocket socket,
  required Identity identity,
  required String myName,
  required bool Function(String fp) isPaired,
  required bool Function(String tk) tokenValid,
  required ConfirmCode confirmCode,
  ByteReader? reader,
}) async {
  final r = reader ?? ByteReader(socket);
  try {
    // 2. Commit to nS before seeing nC.
    final nS = randomHex(32);
    final commit = _sha256Hex(hexToBytes(nS));
    _send(socket, {'t': Msg.helloS, 'v': protocolVersion, 'name': myName, 'commit': commit});
    await socket.flush();

    // 4. Verify client key possession.
    final hello = await _expect(r, Msg.helloC, frameTimeout);
    final cert = '${hello['cert']}';
    final sig = '${hello['sig']}';
    if (!Identity.verify(cert, utf8.encode(commit + identity.fingerprint), sig)) {
      throw ProtocolException('bad signature');
    }
    final fC = Identity.fingerprintOfPem(cert);
    final peerName = '${hello['name']}';
    final tk = hello['tk'] as String?;
    final alreadyPaired = isPaired(fC);
    final serverTrusts = alreadyPaired || (tk != null && tokenValid(tk));
    _send(socket, {'t': Msg.reveal, 'nonce': nS, 'trusted': serverTrusts});
    await socket.flush();

    // 6.
    final clientTrusts = hello['trusted'] == true;
    if (!(serverTrusts && clientTrusts)) {
      final code = pairingCode(identity.fingerprint, fC, nS, '${hello['nonce']}');
      await _pairStep(socket, r, confirmCode, code, peerName);
    }
    return HandshakeResult(
        socket: socket, reader: r, peerName: peerName, peerFp: fC,
        peerPort: (hello['port'] as num?)?.toInt() ?? 0,
        purpose: hello['purpose'] == 'hello' ? 'hello' : 'send', paired: !alreadyPaired);
  } catch (e) {
    socket.destroy();
    throw _wrap(e);
  }
}
