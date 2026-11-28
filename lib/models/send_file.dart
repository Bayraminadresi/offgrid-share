import 'dart:io';

/// A file to send: opened lazily as a byte stream, closed after sending.
class SendFile {
  final String name;
  final int size;
  final Stream<List<int>> Function() open;
  final Future<void> Function() close;

  SendFile({required this.name, required this.size, required this.open, required this.close});

  /// A plain file on disk (tests).
  factory SendFile.fromFile(File f, {String? name}) => SendFile(
        name: name ?? f.uri.pathSegments.last,
        size: f.lengthSync(),
        open: () => f.openRead(),
        close: () async {},
      );
}

/// Where one received file is written. [commit] returns the final uri/path.
class ReceiveTarget {
  final IOSink sink;
  final Future<String?> Function() commit;
  final Future<void> Function() discard;

  ReceiveTarget({required this.sink, required this.commit, required this.discard});

  /// A temp file renamed to [name] in [dir] on commit (tests).
  static Future<ReceiveTarget> inDirectory(Directory dir, String name) async {
    final part = File('${dir.path}${Platform.pathSeparator}$name.part');
    final sink = part.openWrite();
    return ReceiveTarget(
      sink: sink,
      commit: () async {
        await sink.close();
        final done = await part.rename('${dir.path}${Platform.pathSeparator}$name');
        return done.path;
      },
      discard: () async {
        try {
          await sink.close();
        } catch (_) {}
        if (await part.exists()) await part.delete();
      },
    );
  }
}
