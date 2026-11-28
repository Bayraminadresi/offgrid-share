import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:basic_utils/basic_utils.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// This phone's self-signed TLS identity (EC P-256), created once and kept on disk.
class Identity {
  /// Use [instance] in the app; separate objects are only for tests.
  Identity();
  static final Identity instance = Identity();

  late String certPem;
  late String keyPem;
  late String fingerprint;
  late ECPrivateKey _privateKey;
  bool _loaded = false;

  bool get isLoaded => _loaded;

  /// Loads or creates `identity/cert.pem` + `key.pem`. [dir] overrides the
  /// app support directory (tests).
  Future<void> load([Directory? dir]) async {
    final base = dir ?? await getApplicationSupportDirectory();
    final folder = Directory(p.join(base.path, 'identity'));
    final certFile = File(p.join(folder.path, 'cert.pem'));
    final keyFile = File(p.join(folder.path, 'key.pem'));
    if (await certFile.exists() && await keyFile.exists()) {
      certPem = await certFile.readAsString();
      keyPem = await keyFile.readAsString();
    } else {
      final pair = CryptoUtils.generateEcKeyPair();
      final priv = pair.privateKey as ECPrivateKey;
      final pub = pair.publicKey as ECPublicKey;
      final csr = X509Utils.generateEccCsrPem({'CN': 'Off-Grid Share'}, priv, pub);
      certPem = X509Utils.generateSelfSignedCertificate(priv, csr, 7300);
      keyPem = CryptoUtils.encodeEcPrivateKeyToPem(priv);
      await folder.create(recursive: true);
      await keyFile.writeAsString(keyPem, flush: true);
      await certFile.writeAsString(certPem, flush: true);
    }
    _privateKey = CryptoUtils.ecPrivateKeyFromPem(keyPem);
    fingerprint = fingerprintOfPem(certPem);
    _loaded = true;
  }

  /// Lowercase hex SHA-256 of the certificate DER.
  static String fingerprintOfPem(String certPem) => fingerprintOfDer(_derOf(certPem));

  static String fingerprintOfDer(List<int> der) => sha256.convert(der).toString();

  static Uint8List _derOf(String certPem) {
    final body = certPem
        .replaceAll('-----BEGIN CERTIFICATE-----', '')
        .replaceAll('-----END CERTIFICATE-----', '')
        .replaceAll(RegExp(r'\s'), '');
    return base64.decode(body);
  }

  /// Base64 DER ECDSA signature (SHA-256) over [data].
  String sign(List<int> data) {
    final sig = CryptoUtils.ecSign(_privateKey, Uint8List.fromList(data),
        algorithmName: 'SHA-256/ECDSA');
    return CryptoUtils.ecSignatureToBase64(sig);
  }

  /// Verifies [sigB64] over [data] with the public key inside [certPem].
  static bool verify(String certPem, List<int> data, String sigB64) {
    try {
      // cert SEQ -> [0] tbs SEQ -> element 6 = SubjectPublicKeyInfo.
      final der = _derOf(certPem);
      final cert = _children(der, 0);
      final tbs = _children(der, cert[0]);
      final spkiStart = tbs[6];
      final spkiEnd = _tlvEnd(der, spkiStart);
      final pub = CryptoUtils.ecPublicKeyFromDerBytes(
          Uint8List.sublistView(der, spkiStart, spkiEnd));
      return CryptoUtils.ecVerify(
          pub, Uint8List.fromList(data), CryptoUtils.ecSignatureFromBase64(sigB64),
          algorithm: 'SHA-256/ECDSA');
    } catch (_) {
      return false;
    }
  }

  /// Returns (header length, content length) of the DER TLV at [pos].
  static (int, int) _tlvHead(Uint8List d, int pos) {
    final first = d[pos + 1];
    if (first < 0x80) return (2, first);
    final n = first & 0x7f;
    var len = 0;
    for (var i = 0; i < n; i++) {
      len = (len << 8) | d[pos + 2 + i];
    }
    return (2 + n, len);
  }

  static int _tlvEnd(Uint8List d, int pos) {
    final (h, l) = _tlvHead(d, pos);
    return pos + h + l;
  }

  /// Start offsets of the child TLVs of the constructed TLV at [pos].
  static List<int> _children(Uint8List d, int pos) {
    final (h, l) = _tlvHead(d, pos);
    final out = <int>[];
    var i = pos + h;
    final end = pos + h + l;
    while (i < end) {
      out.add(i);
      i = _tlvEnd(d, i);
    }
    return out;
  }

  SecurityContext serverContext() => SecurityContext()
    ..useCertificateChainBytes(utf8.encode(certPem))
    ..usePrivateKeyBytes(utf8.encode(keyPem));
}
