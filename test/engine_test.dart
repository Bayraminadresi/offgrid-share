import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:offgrid_share/core/transfer_engine.dart';
import 'package:offgrid_share/models/send_file.dart';

import 'engine_helpers.dart';

void main() {
  final p = Pair();
  setUp(p.setUp);
  tearDown(p.tearDown);

  test('0 B, 1 KB and 50 MB arrive byte-identical', () async {
    final files = [
      await p.makeFile('empty.bin', 0),
      await p.makeFile('small.txt', 1024),
      await p.makeFile('big.bin', 50 * 1024 * 1024),
    ];
    final out = await p.outDir();
    final (cli, srv) = await p.connect();
    final recv = runReceiver(srv.socket, srv.reader,
        decideOffer: (f) async => f.length == 3 && f[2].size == 50 * 1024 * 1024,
        createTarget: (n) => ReceiveTarget.inDirectory(out, n));
    var last = 0;
    final send = await runSender(cli.socket, cli.reader, [for (final f in files) SendFile.fromFile(f)],
        onProgress: (i, d) => last = d);
    final r = await recv;
    expect(send.outcome, TransferOutcome.ok);
    expect(r.outcome, TransferOutcome.ok);
    expect(r.received.length, 3);
    expect(last, 50 * 1024 * 1024);
    for (final f in files) {
      final got = File('${out.path}/${f.uri.pathSegments.last}');
      expect(await got.readAsBytes(), await f.readAsBytes());
    }
  });

  test('receiver rejects -> rejected', () async {
    final f = await p.makeFile('a.bin', 10);
    final out = await p.outDir();
    final (cli, srv) = await p.connect();
    final recv = runReceiver(srv.socket, srv.reader,
        decideOffer: (_) async => false, createTarget: (n) => ReceiveTarget.inDirectory(out, n));
    final send = await runSender(cli.socket, cli.reader, [SendFile.fromFile(f)]);
    expect(send.outcome, TransferOutcome.rejected);
    expect((await recv).outcome, TransferOutcome.rejected);
    expect(out.listSync(), isEmpty);
  });
}
