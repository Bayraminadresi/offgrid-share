import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:offgrid_share/services/history_store.dart';
import 'package:offgrid_share/services/peer_store.dart';
import 'package:offgrid_share/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('ogs_st'));
  tearDown(() async => dir.delete(recursive: true));

  test('PeerStore add / remove / reload', () async {
    final s = PeerStore.instance;
    await s.load(dir);
    await s.add('aa', 'Phone A');
    await s.add('bb', 'Phone B');
    await s.remove('aa');
    await s.add('bb', 'Phone B2');
    await s.load(dir);
    expect(s.isPaired('aa'), isFalse);
    expect(s.isPaired('bb'), isTrue);
    expect(s.all.single.name, 'Phone B2');
  });

  test('HistoryStore keeps newest 500 and survives reload', () async {
    final h = HistoryStore.instance;
    await h.load(dir);
    for (var i = 0; i < 501; i++) {
      await h.add(HistoryEntry(
          dir: i.isEven ? 'sent' : 'received',
          peer: 'p$i',
          files: [HistoryFile('f$i.bin', i, i.isOdd ? 'content://x/$i' : null)],
          outcome: 'ok',
          at: DateTime(2026, 1, 1).add(Duration(minutes: i))));
    }
    await h.load(dir);
    expect(h.all.length, 500);
    expect(h.all.first.peer, 'p500');
    expect(h.all.last.peer, 'p1');
    expect(h.all[1].files.single.uri, 'content://x/499');
    await h.clear();
    await h.load(dir);
    expect(h.all, isEmpty);
  });

  test('Settings persist', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Settings.instance;
    await s.load(defaultName: 'Model X');
    expect(s.deviceName, 'Model X');
    expect(s.lang, 'en');
    await s.setDeviceName('My phone');
    await s.setLang('tr');
    await s.setOnboarded(true);
    await s.load(defaultName: 'Model X');
    expect([s.deviceName, s.lang, s.onboarded], ['My phone', 'tr', true]);
  });
}
