import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

/// Message type values (`"t"` key of every frame).
class Msg {
  static const busy = 'busy';
  static const helloS = 'hello_s';
  static const helloC = 'hello_c';
  static const reveal = 'reveal';
  static const pair = 'pair';
  static const offer = 'offer';
  static const answer = 'answer';
  static const fileDone = 'file_done';
  static const done = 'done';
  static const cancel = 'cancel';
  static const error = 'error';
}

const int maxFrame = 1024 * 1024;
const int protocolVersion = 1;

class ProtocolException implements Exception {
  final String message;
  ProtocolException(this.message);
  @override
  String toString() => 'ProtocolException: $message';
}

/// 4-byte big-endian length + UTF-8 JSON.
Uint8List encodeFrame(Map<String, dynamic> m) {
  final body = utf8.encode(jsonEncode(m));
  if (body.length > maxFrame) throw ProtocolException('frame too large');
  final out = Uint8List(4 + body.length);
  ByteData.sublistView(out).setUint32(0, body.length);
  out.setRange(4, out.length, body);
  return out;
}

/// Pull-based reader over a byte stream: frames and exact raw byte counts.
class ByteReader {
  final StreamIterator<Uint8List> _it;
  Uint8List _buf = Uint8List(0);
  int _off = 0;

  ByteReader(Stream<Uint8List> s) : _it = StreamIterator(s);

  int get _left => _buf.length - _off;

  Future<bool> _fill(Duration? timeout) async {
    var f = _it.moveNext();
    if (timeout != null) f = f.timeout(timeout);
    if (!await f) return false;
    _buf = _it.current;
    _off = 0;
    return true;
  }

  Future<Uint8List> _readExact(int n, Duration? timeout) async {
    final out = Uint8List(n);
    var got = 0;
    while (got < n) {
      if (_left == 0 && !await _fill(timeout)) throw ProtocolException('eof');
      final take = (n - got) < _left ? (n - got) : _left;
      out.setRange(got, got + take, _buf, _off);
      _off += take;
      got += take;
    }
    return out;
  }

  /// Reads one frame. Throws [ProtocolException] on EOF/oversize/bad JSON and
  /// [TimeoutException] when [timeout] passes without data.
  Future<Map<String, dynamic>> readFrame({Duration? timeout}) async {
    final head = await _readExact(4, timeout);
    final len = ByteData.sublistView(head).getUint32(0);
    if (len > maxFrame) throw ProtocolException('frame too large');
    final body = await _readExact(len, timeout);
    final Object? m;
    try {
      m = jsonDecode(utf8.decode(body));
    } catch (_) {
      throw ProtocolException('bad json');
    }
    if (m is! Map<String, dynamic> || m['t'] is! String) throw ProtocolException('bad frame');
    return m;
  }

  /// Yields exactly [n] raw bytes in chunks. [idleTimeout] applies per chunk.
  Stream<Uint8List> readBytes(int n, {Duration? idleTimeout}) async* {
    var left = n;
    while (left > 0) {
      if (_left == 0 && !await _fill(idleTimeout)) throw ProtocolException('eof');
      final take = left < _left ? left : _left;
      final chunk = Uint8List.sublistView(_buf, _off, _off + take);
      _off += take;
      left -= take;
      yield chunk;
    }
  }

  Future<void> cancel() => _it.cancel();
}
