import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:offgrid_share/core/identity.dart';
import 'package:offgrid_share/core/pairing.dart';

void main() {
  test('signature verifies, fails with another cert and changed data', () async {
    final d1 = await Directory.systemTemp.createTemp('ogs_a');
    final d2 = await Directory.systemTemp.createTemp('ogs_b');
    final id = Identity.instance;
    await id.load(d2);
    final otherCert = id.certPem;
    await id.load(d1);
    final data = utf8.encode('commit+fingerprint');
    final sig = id.sign(data);
    expect(Identity.verify(id.certPem, data, sig), isTrue);
    expect(Identity.verify(otherCert, data, sig), isFalse);
    expect(Identity.verify(id.certPem, utf8.encode('commit+fingerprinT'), sig), isFalse);
    expect(Identity.verify(id.certPem, data, 'not-base64!'), isFalse);
    await d1.delete(recursive: true);
    await d2.delete(recursive: true);
  });

  test('pairing code is stable and sensitive', () {
    final fS = 'a' * 64, fC = 'b' * 64, nS = randomHex(32), nC = randomHex(32);
    final c1 = pairingCode(fS, fC, nS, nC);
    expect(c1, matches(RegExp(r'^\d{6}$')));
    expect(pairingCode(fS, fC, nS, nC), c1);
    final nC2 = (nC[0] == '0' ? '1' : '0') + nC.substring(1);
    expect(pairingCode(fS, fC, nS, nC2), isNot(c1));
    expect(formatCode('123456'), '123 456');
    expect(randomHex(32).length, 64);
  });
}
