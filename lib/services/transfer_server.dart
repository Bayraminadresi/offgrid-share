import 'dart:async';
import 'dart:io';

import '../core/identity.dart';
import 'transfer_controller.dart';

const defaultPort = 47820;

/// TLS server; every accepted socket goes to [TransferController.handleIncoming].
class TransferServer {
  TransferServer({Identity? identity, TransferController? controller, this.address})
      : identityOverride = identity,
        controllerOverride = controller;
  static final TransferServer instance = TransferServer();

  final Identity? identityOverride;
  final TransferController? controllerOverride;
  final InternetAddress? address;
  SecureServerSocket? _server;
  StreamSubscription<SecureSocket>? _sub;
  int port = 0;

  bool get running => _server != null;

  Future<void> start() async {
    if (_server != null) return;
    final ctx = (identityOverride ?? Identity.instance).serverContext();
    final addr = address ?? InternetAddress.anyIPv4;
    SecureServerSocket s;
    try {
      s = await SecureServerSocket.bind(addr, defaultPort, ctx);
    } on SocketException {
      s = await SecureServerSocket.bind(addr, 0, ctx);
    }
    _server = s;
    port = s.port;
    final c = controllerOverride ?? TransferController.instance;
    // Failed TLS handshakes arrive as errors; they never stop the server.
    _sub = s.listen(c.handleIncoming, onError: (_) {}, cancelOnError: false);
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    await _server?.close();
    _server = null;
  }
}
