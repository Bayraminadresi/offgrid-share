import 'dart:io';

import 'package:flutter/foundation.dart';

import 'json_file.dart';

class HistoryFile {
  final String name;
  final int size;
  final String? uri;
  const HistoryFile(this.name, this.size, [this.uri]);

  Map<String, dynamic> toJson() => {'name': name, 'size': size, 'uri': ?uri};

  static HistoryFile fromJson(Map<String, dynamic> m) =>
      HistoryFile('${m['name']}', (m['size'] as num?)?.toInt() ?? 0, m['uri'] as String?);
}

/// One sent or received transfer.
class HistoryEntry {
  final String dir; // "sent" | "received"
  final String peer;
  final List<HistoryFile> files;
  final String outcome; // TransferOutcome name
  final DateTime at;

  const HistoryEntry(
      {required this.dir, required this.peer, required this.files, required this.outcome, required this.at});

  Map<String, dynamic> toJson() => {
        'dir': dir,
        'peer': peer,
        'files': [for (final f in files) f.toJson()],
        'outcome': outcome,
        'at': at.toIso8601String(),
      };

  static HistoryEntry fromJson(Map<String, dynamic> m) => HistoryEntry(
        dir: m['dir'] == 'received' ? 'received' : 'sent',
        peer: '${m['peer']}',
        files: [
          for (final f in (m['files'] as List? ?? const []))
            HistoryFile.fromJson(Map<String, dynamic>.from(f as Map)),
        ],
        outcome: '${m['outcome']}',
        at: DateTime.tryParse('${m['at']}') ?? DateTime.now(),
      );
}

/// Local transfer history (history.json), newest first, max 500.
class HistoryStore extends ChangeNotifier {
  HistoryStore._();
  static final HistoryStore instance = HistoryStore._();
  static const maxEntries = 500;

  JsonFile? _file;
  List<HistoryEntry> _all = [];

  List<HistoryEntry> get all => List.unmodifiable(_all);

  Future<void> load([Directory? dir]) async {
    final f = _file = await JsonFile.open('history.json', dir);
    _all = [for (final m in await f.read()) HistoryEntry.fromJson(m)];
    notifyListeners();
  }

  Future<void> add(HistoryEntry e) async {
    _all.insert(0, e);
    if (_all.length > maxEntries) _all = _all.sublist(0, maxEntries);
    await _save();
  }

  Future<void> clear() async {
    _all = [];
    await _save();
  }

  Future<void> _save() async {
    notifyListeners();
    await _file?.write([for (final e in _all) e.toJson()]);
  }
}
