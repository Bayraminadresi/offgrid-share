import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// 6-digit pairing code both phones show. Inputs are hex strings:
/// server fingerprint, client fingerprint, server nonce, client nonce.
String pairingCode(String fS, String fC, String nS, String nC) {
  final d = sha256.convert(utf8.encode(fS + fC + nS + nC)).bytes;
  final v = (d[0] << 24) | (d[1] << 16) | (d[2] << 8) | d[3];
  return (v % 1000000).toString().padLeft(6, '0');
}

/// [bytes] cryptographically random bytes as lowercase hex.
String randomHex(int bytes) {
  final r = Random.secure();
  final sb = StringBuffer();
  for (var i = 0; i < bytes; i++) {
    sb.write(r.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

/// "123456" -> "123 456".
String formatCode(String code) =>
    code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

/// Lowercase hex -> bytes.
List<int> hexToBytes(String hex) => [
      for (var i = 0; i + 1 < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16),
    ];
