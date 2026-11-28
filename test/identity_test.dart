import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:offgrid_share/core/identity.dart';

void main() {
  late Directory dir;

  setUp(() async => dir = await Directory.systemTemp.createTemp('ogs_id'));
  tearDown(() async => dir.delete(recursive: true));

  test('identity is created and reloaded with the same fingerprint', () async {
    final id = Identity.instance;
    await id.load(dir);
    final fp = id.fingerprint;
    expect(fp, matches(RegExp(r'^[0-9a-f]{64}$')));
    await id.load(dir);
    expect(id.fingerprint, fp);
  });

  test('TLS handshake on 127.0.0.1, client sees the same fingerprint', () async {
    final id = Identity.instance;
    await id.load(dir);
    final server = await SecureServerSocket.bind(InternetAddress.loopbackIPv4, 0, id.serverContext());
    final accepted = Completer<SecureSocket>();
    server.listen(accepted.complete);
    final client = await SecureSocket.connect('127.0.0.1', server.port,
        onBadCertificate: (_) => true, timeout: const Duration(seconds: 10));
    final seen = Identity.fingerprintOfDer(client.peerCertificate!.der);
    expect(seen, id.fingerprint);
    client.destroy();
    (await accepted.future).destroy();
    await server.close();
  });
}
