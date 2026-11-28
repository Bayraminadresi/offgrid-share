import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:nsd/nsd.dart' as nsd;

import '../models/peer.dart';

const serviceType = '_offgridshare._tcp';

/// Phones found by mDNS on the same Wi-Fi, plus manual peers from B mode.
class Discovery extends ChangeNotifier {
  Discovery._();
  static final Discovery instance = Discovery._();

  nsd.Registration? _registration;
  nsd.Discovery? _discovery;
  final Map<String, Peer> _found = {}; // by service name
  final Map<String, Peer> _manual = {}; // by fp
  String _ownFp = '';
  bool _starting = false;

  bool get running => _discovery != null || _registration != null;

  /// mDNS ∪ manual, deduped by fingerprint (manual wins), own phone skipped.
  List<Peer> get peers {
    final byFp = <String, Peer>{};
    for (final p in _found.values) {
      if (p.fp.isNotEmpty && p.fp != _ownFp) byFp[p.fp] = p;
    }
    for (final p in _manual.values) {
      byFp[p.fp] = p;
    }
    return byFp.values.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Future<void> start({required String name, required int port, required String fp}) async {
    if (running || _starting) return;
    _starting = true;
    _ownFp = fp;
    try {
      _registration = await nsd.register(nsd.Service(
        name: name,
        type: serviceType,
        port: port,
        txt: {'fp': Uint8List.fromList(utf8.encode(fp))},
      ));
    } catch (e) {
      debugPrint('mDNS register failed: $e');
    }
    try {
      final d = await nsd.startDiscovery(serviceType, ipLookupType: nsd.IpLookupType.v4);
      d.addServiceListener(_onService);
      _discovery = d;
    } catch (e) {
      debugPrint('mDNS discovery failed: $e');
    }
    _starting = false;
  }

  void _onService(nsd.Service s, nsd.ServiceStatus status) {
    final key = s.name ?? '';
    if (status == nsd.ServiceStatus.lost) {
      if (_found.remove(key) != null) notifyListeners();
      return;
    }
    final fpBytes = s.txt?['fp'];
    final fp = fpBytes == null ? '' : utf8.decode(fpBytes, allowMalformed: true);
    final v4 = s.addresses?.where((a) => a.type == InternetAddressType.IPv4).toList() ?? const [];
    final host = v4.isNotEmpty ? v4.first.address : (s.host ?? '');
    if (fp.isEmpty || host.isEmpty || s.port == null) return;
    _found[key] = Peer(name: key, host: host, port: s.port!, fp: fp);
    notifyListeners();
  }

  Future<void> stop() async {
    final d = _discovery, r = _registration;
    _discovery = null;
    _registration = null;
    try {
      if (d != null) await nsd.stopDiscovery(d);
    } catch (_) {}
    try {
      if (r != null) await nsd.unregister(r);
    } catch (_) {}
    if (_found.isNotEmpty) {
      _found.clear();
      notifyListeners();
    }
  }

  /// Re-registers with a new name (Settings name change).
  Future<void> restart({required String name, required int port, required String fp}) async {
    await stop();
    await start(name: name, port: port, fp: fp);
  }

  void addManual(Peer p) {
    _manual[p.fp] = p;
    notifyListeners();
  }

  void clearManual() {
    if (_manual.isEmpty) return;
    _manual.clear();
    notifyListeners();
  }
}
