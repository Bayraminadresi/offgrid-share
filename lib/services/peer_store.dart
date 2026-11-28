import 'dart:io';

import 'package:flutter/foundation.dart';

import 'json_file.dart';

class PairedPeer {
  final String fp;
  final String name;
  final DateTime addedAt;
  const PairedPeer(this.fp, this.name, this.addedAt);

  Map<String, dynamic> toJson() => {'fp': fp, 'name': name, 'addedAt': addedAt.toIso8601String()};

  static PairedPeer fromJson(Map<String, dynamic> m) => PairedPeer(
      '${m['fp']}', '${m['name']}', DateTime.tryParse('${m['addedAt']}') ?? DateTime.now());
}

/// Paired phones (paired.json): fingerprint + name.
class PeerStore extends ChangeNotifier {
  PeerStore._();
  static final PeerStore instance = PeerStore._();

  JsonFile? _file;
  List<PairedPeer> _all = [];

  List<PairedPeer> get all => List.unmodifiable(_all);

  Future<void> load([Directory? dir]) async {
    final f = _file = await JsonFile.open('paired.json', dir);
    _all = [for (final m in await f.read()) PairedPeer.fromJson(m)];
    notifyListeners();
  }

  bool isPaired(String fp) => _all.any((p) => p.fp == fp);

  /// Adds the peer, or refreshes its name if already paired.
  Future<void> add(String fp, String name) async {
    final i = _all.indexWhere((p) => p.fp == fp);
    if (i >= 0) {
      if (_all[i].name == name) return;
      _all[i] = PairedPeer(fp, name, _all[i].addedAt);
    } else {
      _all.add(PairedPeer(fp, name, DateTime.now()));
    }
    await _save();
  }

  Future<void> remove(String fp) async {
    _all.removeWhere((p) => p.fp == fp);
    await _save();
  }

  Future<void> _save() async {
    notifyListeners();
    await _file?.write([for (final p in _all) p.toJson()]);
  }
}
