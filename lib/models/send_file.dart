import 'dart:io';

import '../services/native_bridge.dart';

/// A file to send: opened lazily as a byte stream, closed after sending.
class SendFile {
  final String name;
  final int size;
  final Stream<List<int>> Function() open;
  final Future<void> Function() close;

  /// Content uri of the source file, kept in the history so it can be opened later.
  final String? uri;

  /// Hex SHA-256 computed while [open]'s stream was produced (native side), asked for
  /// after the stream ended and before [close]. Null: the engine hashes in Dart.
  final Future<String> Function()? digest;

  SendFile(
      {required this.name,
      required this.size,
      required this.open,
      required this.close,
      this.uri,
      this.digest});

  /// A picked/shared content uri {uri, name, size}. The fd is opened in
  /// [open]: the read end of a pipe fed by the native side, read through
  /// /proc/self/fd (no copy to cache; shared-storage fds cannot be re-opened).
  factory SendFile.fromPicked(Map<String, dynamic> m) {
    int? fd;
    return SendFile(
      name: '${m['name']}',
      size: (m['size'] as num).toInt(),
      uri: '${m['uri']}',
      open: () => Stream.fromFuture(NativeBridge.openRead('${m['uri']}')).asyncExpand((r) {
        fd = (r['fd'] as num).toInt();
        return readBig(File('/proc/self/fd/$fd'));
      }),
      digest: () async {
        final f = fd;
        if (f == null) throw const FileSystemException('not open');
        return NativeBridge.readDigest(f);
      },
      close: () async {
        final f = fd;
        fd = null;
        if (f != null) await NativeBridge.closeFd(f);
      },
    );
  }

  /// A plain file on disk (tests).
  factory SendFile.fromFile(File f, {String? name}) => SendFile(
        name: name ?? f.uri.pathSegments.last,
        size: f.lengthSync(),
        open: () => readBig(f),
        close: () async {},
      );
}

/// Reads [f] in chunks of up to 1 MB (File.openRead uses 64 KB): fewer events and
/// fewer, bigger socket writes.
Stream<List<int>> readBig(File f, {int chunk = 1 << 20}) async* {
  final raf = await f.open();
  try {
    while (true) {
      final b = await raf.read(chunk);
      if (b.isEmpty) break;
      yield b;
    }
  } finally {
    await raf.close();
  }
}

/// Where one received file is written. [commit] returns the final uri/path.
class ReceiveTarget {
  final IOSink sink;
  final Future<String?> Function() commit;
  final Future<void> Function() discard;

  /// Hex SHA-256 of everything written, computed natively; called after the last
  /// byte and before [commit]. Null: the engine hashes in Dart.
  final Future<String> Function()? digest;

  ReceiveTarget({required this.sink, required this.commit, required this.discard, this.digest});

  /// A pending MediaStore download in Download/Off-Grid Share.
  static Future<ReceiveTarget> mediaStore(String name) async {
    final r = await NativeBridge.createDownload(name);
    final uri = '${r['uri']}';
    final fd = (r['fd'] as num).toInt();
    final sink = File('/proc/self/fd/$fd').openWrite();
    return ReceiveTarget(
      sink: sink,
      digest: () async {
        await sink.close();
        return NativeBridge.closeDownload(fd);
      },
      commit: () async {
        await sink.close();
        final done = await NativeBridge.finishDownload(uri, fd);
        return '${done['uri']}';
      },
      discard: () async {
        try {
          await sink.close();
        } catch (_) {}
        await NativeBridge.deleteDownload(uri, fd);
      },
    );
  }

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

/// ARCHITECTURE name for the MediaStore target factory.
Future<ReceiveTarget> createMediaStoreTarget(String name) => ReceiveTarget.mediaStore(name);
