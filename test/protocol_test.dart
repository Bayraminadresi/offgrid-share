import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:offgrid_share/core/protocol.dart';

/// Splits [data] into random-sized chunks (1..70000 bytes).
Stream<Uint8List> chunked(Uint8List data, Random r) async* {
  var i = 0;
  while (i < data.length) {
    final n = min(1 + r.nextInt(70000), data.length - i);
    yield Uint8List.fromList(data.sublist(i, i + n));
    i += n;
  }
}

void main() {
  test('frames and raw bytes survive random splitting', () async {
    final r = Random(7);
    final raw = Uint8List(10 * 1024 * 1024);
    for (var i = 0; i < raw.length; i++) {
      raw[i] = (i * 31 + 7) & 0xff;
    }
    final b = BytesBuilder();
    b.add(encodeFrame({'t': 'a', 'n': 1}));
    b.add(encodeFrame({'t': 'b', 's': 'ğüş'}));
    b.add(encodeFrame({'t': 'c'}));
    b.add(raw);
    b.add(encodeFrame({'t': 'd'}));
    final reader = ByteReader(chunked(b.takeBytes(), r));
    expect((await reader.readFrame())['n'], 1);
    expect((await reader.readFrame())['s'], 'ğüş');
    expect((await reader.readFrame())['t'], 'c');
    final got = BytesBuilder(copy: true);
    await for (final c in reader.readBytes(raw.length)) {
      got.add(c);
    }
    expect(got.takeBytes(), raw);
    expect((await reader.readFrame())['t'], 'd');
  });

  test('oversized frame throws', () async {
    final head = Uint8List(4);
    ByteData.sublistView(head).setUint32(0, maxFrame + 1);
    final reader = ByteReader(Stream.value(head));
    expect(reader.readFrame(), throwsA(isA<ProtocolException>()));
  });

  test('early EOF throws', () async {
    final f = encodeFrame({'t': 'x', 'pad': 'yyyyyyyy'});
    final reader = ByteReader(Stream.value(Uint8List.sublistView(f, 0, f.length - 3)));
    expect(reader.readFrame(), throwsA(isA<ProtocolException>()));
    final reader2 = ByteReader(Stream.value(Uint8List(10)));
    expect(reader2.readBytes(20).drain<void>(), throwsA(isA<ProtocolException>()));
  });
}
