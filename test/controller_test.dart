import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:offgrid_share/core/identity.dart';
import 'package:offgrid_share/core/transfer_engine.dart';
import 'package:offgrid_share/models/peer.dart';
import 'package:offgrid_share/models/send_file.dart';
import 'package:offgrid_share/services/history_store.dart';
import 'package:offgrid_share/services/transfer_controller.dart';
import 'package:offgrid_share/services/transfer_server.dart';

import 'engine_helpers.dart';

/// A phone in the test: identity, controller, server, stores in memory.
class Phone {
  final String name;
  final Identity id = Identity();
  final TransferController c = TransferController();
  late TransferServer server;
  final paired = <String, String>{};
  final history = <HistoryEntry>[];
  late Directory out;
  final codes = <String>[];

  Phone(this.name);

  Future<void> start(Directory base) async {
    await id.load(Directory('${base.path}/$name'));
    out = await Directory('${base.path}/$name/out').create(recursive: true);
    server = TransferServer(identity: id, controller: c, address: InternetAddress.loopbackIPv4);
    c
      ..identity = (() => id)
      ..myName = (() => name)
      ..myPort = (() => server.port)
      ..isPaired = paired.containsKey
      ..addPeer = ((fp, n) async => paired[fp] = n)
      ..addHistory = ((e) async => history.add(e))
      ..createTarget = ((n) => ReceiveTarget.inDirectory(out, n))
      ..keepAliveEnabled = false
      ..onPairingCode = ((code, _) async {
        codes.add(code);
        return true;
      })
      ..onIncomingOffer = ((_, _, _) async => true);
    await server.start();
  }

  Peer get asPeer => Peer(name: name, host: '127.0.0.1', port: server.port, fp: id.fingerprint);
}

void main() {
  final p = Pair();
  setUp(p.setUp);
  tearDown(p.tearDown);

  test('A -> B send ok, both pair, history recorded', () async {
    final a = Phone('A'), b = Phone('B');
    await a.start(p.tmp);
    await b.start(p.tmp);
    final f = await p.makeFile('photo.jpg', 2 * 1024 * 1024);
    await a.c.send(b.asPeer, [SendFile.fromFile(f)]);
    await Future.delayed(const Duration(milliseconds: 300));
    expect(a.c.outcome, TransferOutcome.ok);
    expect(b.c.outcome, TransferOutcome.ok);
    expect(a.codes, b.codes);
    expect(a.paired[b.id.fingerprint], 'B');
    expect(b.paired[a.id.fingerprint], 'A');
    expect(a.history.single.dir, 'sent');
    expect(b.history.single.dir, 'received');
    expect(b.history.single.files.single.uri, isNotNull);
    expect(await File('${b.out.path}/photo.jpg').length(), 2 * 1024 * 1024);

    // Second send: already paired, no new code.
    a.codes.clear();
    a.c.clear();
    b.c.clear();
    await a.c.send(b.asPeer, [SendFile.fromFile(f)]);
    await Future.delayed(const Duration(milliseconds: 300));
    expect(a.c.outcome, TransferOutcome.ok);
    expect(a.codes, isEmpty);
    await a.server.stop();
    await b.server.stop();
  });

  test('third connection during a transfer gets busy', timeout: const Timeout(Duration(minutes: 2)), () async {
    final a = Phone('A'), b = Phone('B'), c = Phone('C');
    await a.start(p.tmp);
    await b.start(p.tmp);
    await c.start(p.tmp);
    final big = await p.makeFile('big.bin', 60 * 1024 * 1024);
    final small = await p.makeFile('s.bin', 10);
    final cDone = Completer<void>();
    b.c.addListener(() {
      if (b.c.phase == TransferPhase.transferring && !cDone.isCompleted) {
        cDone.complete(c.c.send(b.asPeer, [SendFile.fromFile(small)]));
      }
    });
    await a.c.send(b.asPeer, [SendFile.fromFile(big)]);
    await cDone.future;
    expect(a.c.outcome, TransferOutcome.ok);
    expect(c.c.outcome, TransferOutcome.busy);
    for (final ph in [a, b, c]) {
      await ph.server.stop();
    }
  });
}
