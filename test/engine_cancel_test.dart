import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:offgrid_share/core/transfer_engine.dart';
import 'package:offgrid_share/models/send_file.dart';

import 'engine_helpers.dart';

void main() {
  final p = Pair();
  setUp(p.setUp);
  tearDown(p.tearDown);

  test('sender cancels mid-file: partial deleted, earlier file kept', () async {
    final first = await p.makeFile('first.bin', 1024);
    final big = await p.makeFile('big.bin', 200 * 1024 * 1024);
    final out = await p.outDir();
    final (cli, srv) = await p.connect();
    final recv = runReceiver(srv.socket, srv.reader,
        decideOffer: (_) async => true, createTarget: (n) => ReceiveTarget.inDirectory(out, n));
    final cancel = CancelSignal();
    final send = await runSender(cli.socket, cli.reader, [SendFile.fromFile(first), SendFile.fromFile(big)],
        cancel: cancel, onProgress: (i, d) {
      if (i == 1 && d > 20 * 1024 * 1024) cancel.cancel();
    });
    final r = await recv;
    expect(send.outcome, TransferOutcome.cancelled);
    expect(r.outcome, TransferOutcome.cancelled);
    final names = out.listSync().map((e) => e.uri.pathSegments.last).toList();
    expect(names, ['first.bin']);
  });

  test('receiver cancels -> sender cancelled', () async {
    final big = await p.makeFile('big.bin', 200 * 1024 * 1024);
    final out = await p.outDir();
    final (cli, srv) = await p.connect();
    final cancel = CancelSignal();
    final recv = runReceiver(srv.socket, srv.reader,
        decideOffer: (_) async => true,
        createTarget: (n) => ReceiveTarget.inDirectory(out, n),
        cancel: cancel,
        onProgress: (i, d) {
          if (d > 10 * 1024 * 1024) cancel.cancel();
        });
    final send = await runSender(cli.socket, cli.reader, [SendFile.fromFile(big)]);
    expect(send.outcome, TransferOutcome.cancelled);
    expect((await recv).outcome, TransferOutcome.cancelled);
    expect(out.listSync(), isEmpty);
  });

  test('corrupted data -> failed / hash, file discarded', () async {
    final f = await p.makeFile('x.bin', 3 * 1024 * 1024);
    final out = await p.outDir();
    final (cli, srv) = await p.connect();
    final recv = runReceiver(srv.socket, srv.reader,
        decideOffer: (_) async => true, createTarget: (n) => ReceiveTarget.inDirectory(out, n));
    final send = await runSender(cli.socket, cli.reader, [SendFile.fromFile(f)], corruptHashForTest: true);
    final r = await recv;
    expect(r.outcome, TransferOutcome.failed);
    expect(r.errorCode, 'hash');
    expect(send.outcome, TransferOutcome.failed);
    expect(send.errorCode, 'hash');
    expect(out.listSync().whereType<File>(), isEmpty);
  });
}
