import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Small JSON list file in the app support dir, written via temp + rename.
class JsonFile {
  final File file;
  JsonFile(this.file);

  static Future<JsonFile> open(String name, [Directory? dir]) async {
    final base = dir ?? await getApplicationSupportDirectory();
    await base.create(recursive: true);
    return JsonFile(File(p.join(base.path, name)));
  }

  Future<List<Map<String, dynamic>>> read() async {
    try {
      if (!await file.exists()) return [];
      final data = jsonDecode(await file.readAsString());
      return [for (final e in data as List) Map<String, dynamic>.from(e as Map)];
    } catch (_) {
      return [];
    }
  }

  Future<void> write(List<Map<String, dynamic>> list) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(list), flush: true);
    await tmp.rename(file.path);
  }
}
