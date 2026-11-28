import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:offgrid_share/core/handshake.dart';
import 'package:offgrid_share/core/identity.dart';
import 'package:offgrid_share/core/protocol.dart';

void main() {
  late Identity a; // server
  late Identity b; // client
  late SecureServerSocket server;
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('ogs_hs');
    a = Identity();
    await a.load(Directory('${tmp.path}/a'));
    b = Identity();
    await b.load(Directory('${tmp.path}/b'));
  });
  tearDownAll(() async => tmp.delete(recursive: true));

  setUp(() async {
    server = await SecureServerSocket.bind(InternetAddress.loopbackIPv4, 0, a.serverContext());
  });
  tearDown(() async => server.close());

  /// Runs one server + client handshake and returns both outcomes.
  Future<(Object, Object)> run({
    Set<String> serverPaired = const {},
    Set<String> clientPaired = const {},
    bool serverSays = true,
    bool clientSays = true,
    String? expectedFp,
    String? qrFp,
    String? tk,
    List<String>? codes,
  }) async {
    final serverDone = Completer<Object>();
    server.first.then((s) async {
      try {
        serverDone.complete(await serverHandshake(
          socket: s,
          identity: a,
          myName: 'A',
          isPaired: serverPaired.contains,
          tokenValid: (t) => t == 'tok',
          confirmCode: (code, name) async {
            codes?.add('server:$code:$name');
            return serverSays;
          },
        ));
      } catch (e) {
        serverDone.complete(e);
      }
    });
    Object client;
    try {
      client = await clientHandshake(
        host: '127.0.0.1',
        port: server.port,
        identity: b,
        myName: 'B',
        myPort: 1234,
        isPaired: clientPaired.contains,
        confirmCode: (code, name) async {
          codes?.add('client:$code:$name');
          return clientSays;
        },
        expectedFp: expectedFp,
        qrFp: qrFp,
        tk: tk,
      );
    } catch (e) {
      client = e;
    }
    final srv = await serverDone.future.timeout(const Duration(seconds: 10),
        onTimeout: () => 'no server result');
    for (final r in [client, srv]) {
      if (r is HandshakeResult) r.socket.destroy();
    }
    return (client, srv);
  }

  test('unpaired: both see the same code, both confirm -> success', () async {
    final codes = <String>[];
    final (c, s) = await run(codes: codes);
    expect(c, isA<HandshakeResult>());
    expect(s, isA<HandshakeResult>());
    expect(codes.length, 2);
    final sc = codes.firstWhere((x) => x.startsWith('server')).split(':');
    final cc = codes.firstWhere((x) => x.startsWith('client')).split(':');
    expect(sc[1], cc[1]);
    expect(sc[2], 'B');
    expect(cc[2], 'A');
    final cr = c as HandshakeResult, sr = s as HandshakeResult;
    expect(cr.peerFp, a.fingerprint);
    expect(sr.peerFp, b.fingerprint);
    expect(sr.peerPort, 1234);
    expect(cr.paired && sr.paired, isTrue);
  });

  test('one side says Different -> failure', () async {
    final (c, s) = await run(clientSays: false);
    expect(c, isA<HandshakeException>());
    expect(s, isA<HandshakeException>());
    expect((s as HandshakeException).code, 'pairing_failed');
  });

  test('already paired -> no code asked', () async {
    final codes = <String>[];
    final (c, s) = await run(
        serverPaired: {b.fingerprint}, clientPaired: {a.fingerprint}, codes: codes);
    expect(c, isA<HandshakeResult>());
    expect(s, isA<HandshakeResult>());
    expect(codes, isEmpty);
    expect((c as HandshakeResult).paired, isFalse);
  });

  test('valid token + QR fingerprint -> no code asked, pairs', () async {
    final codes = <String>[];
    final (c, s) = await run(tk: 'tok', qrFp: a.fingerprint, codes: codes);
    expect(c, isA<HandshakeResult>());
    expect(s, isA<HandshakeResult>());
    expect(codes, isEmpty);
    expect((s as HandshakeResult).paired, isTrue);
  });

  test('only one side paired -> code still asked', () async {
    final codes = <String>[];
    final (c, _) = await run(serverPaired: {b.fingerprint}, codes: codes);
    expect(c, isA<HandshakeResult>());
    expect(codes.length, 2);
  });

  test('wrong expectedFp -> identity_mismatch', () async {
    final (c, _) = await run(expectedFp: 'f' * 64);
    expect((c as HandshakeException).code, 'identity_mismatch');
  });

  test('bad signature -> server closes the connection', () async {
    final serverDone = Completer<Object>();
    server.first.then((s) async {
      try {
        await serverHandshake(
            socket: s, identity: a, myName: 'A', isPaired: (_) => false,
            tokenValid: (_) => false, confirmCode: (_, _) async => true);
        serverDone.complete('ok');
      } catch (e) {
        serverDone.complete(e);
      }
    });
    final s = await SecureSocket.connect('127.0.0.1', server.port, onBadCertificate: (_) => true);
    final r = ByteReader(s);
    final hello = await r.readFrame();
    s.add(encodeFrame({
      't': Msg.helloC, 'v': 1, 'name': 'X', 'cert': b.certPem, 'port': 1, 'nonce': '00' * 32,
      'sig': b.sign(utf8.encode('${hello['commit']}wrong')), 'purpose': 'send', 'trusted': false,
    }));
    await s.flush();
    expect(r.readFrame(timeout: const Duration(seconds: 5)), throwsA(isA<ProtocolException>()));
    expect(await serverDone.future, isA<HandshakeException>());
    s.destroy();
  });
}
