import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:offgrid_share/core/handshake.dart';
import 'package:offgrid_share/core/identity.dart';

/// Two identities that already trust each other + a connected pair after handshake.
class Pair {
  late Identity a, b;
  late Directory tmp;

  Future<void> setUp() async {
    tmp = await Directory.systemTemp.createTemp('ogs_eng');
    a = Identity();
    await a.load(Directory('${tmp.path}/a'));
    b = Identity();
    await b.load(Directory('${tmp.path}/b'));
  }

  Future<void> tearDown() async => tmp.delete(recursive: true);

  /// Returns (client = sender, server = receiver) handshake results.
  Future<(HandshakeResult, HandshakeResult)> connect() async {
    final server = await SecureServerSocket.bind(InternetAddress.loopbackIPv4, 0, a.serverContext());
    final srv = Completer<HandshakeResult>();
    server.first.then((s) async {
      srv.complete(await serverHandshake(
          socket: s, identity: a, myName: 'A', isPaired: (f) => f == b.fingerprint,
          tokenValid: (_) => false, confirmCode: (_, _) async => true));
      await server.close();
    });
    final cli = await clientHandshake(
        host: '127.0.0.1', port: server.port, identity: b, myName: 'B', myPort: 0,
        isPaired: (f) => f == a.fingerprint, confirmCode: (_, _) async => true);
    return (cli, await srv.future);
  }

  /// Writes a file of [size] pseudo-random bytes.
  Future<File> makeFile(String name, int size) async {
    final dir = await Directory('${tmp.path}/src').create(recursive: true);
    final f = File('${dir.path}/$name');
    final sink = f.openWrite();
    var left = size;
    var seed = size;
    while (left > 0) {
      final n = left < 1 << 20 ? left : 1 << 20;
      final chunk = Uint8List(n);
      for (var i = 0; i < n; i++) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        chunk[i] = seed >> 16;
      }
      sink.add(chunk);
      left -= n;
    }
    await sink.close();
    return f;
  }

  Future<Directory> outDir() => Directory('${tmp.path}/out').create(recursive: true);
}
