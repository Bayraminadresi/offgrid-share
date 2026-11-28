import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/identity.dart';
import '../core/pairing.dart';
import '../models/peer.dart';
import '../models/send_file.dart';
import '../services/history_store.dart';
import '../services/native_bridge.dart';
import '../services/peer_store.dart';
import '../services/permissions.dart';
import '../services/settings_service.dart';
import '../services/transfer_controller.dart';
import '../services/transfer_server.dart';

/// Temporary developer screen collecting spike buttons (removed in T31).
class DebugScreen extends StatefulWidget {
  const DebugScreen({super.key});

  @override
  State<DebugScreen> createState() => _DebugScreenState();
}

class _DebugScreenState extends State<DebugScreen> {
  String _model = '…';
  String _hotspot = '';
  String _join = '';
  String _tcp = '';
  final _ssid = TextEditingController();
  final _pw = TextEditingController();
  final _sec = TextEditingController(text: '1');
  final _ip = TextEditingController();
  ServerSocket? _server;

  @override
  void initState() {
    super.initState();
    NativeBridge.deviceModel().then((m) => setState(() => _model = m));
    NativeBridge.hotspotStopped.listen((_) => setState(() => _hotspot = 'Hotspot stopped by system'));
    NativeBridge.networkLost.listen((_) => setState(() => _join = 'Network lost'));
  }

  @override
  void dispose() {
    _server?.close();
    super.dispose();
  }

  Future<bool> _permission(void Function(String) show) async {
    final err = await Permissions.wifiStatus();
    if (err == null) return true;
    if (err == 'location_off') await NativeBridge.openLocationSettings();
    show('Permission: $err');
    return false;
  }

  Future<void> _startHotspot() async {
    void show(String s) => setState(() => _hotspot = s);
    if (!await _permission(show)) return;
    show('Starting…');
    try {
      final r = await NativeBridge.startHotspot();
      show('SSID: ${r['ssid']}\nPassword: ${r['password']}\nSecurity: ${r['security']}\nIP: ${r['ip']}');
      _ssid.text = '${r['ssid']}';
      _pw.text = '${r['password']}';
      _sec.text = '${r['security']}';
    } on PlatformException catch (e) {
      show('Failed: ${e.message}');
    }
  }

  Future<void> _joinNetwork() async {
    void show(String s) => setState(() => _join = s);
    if (!await _permission(show)) return;
    show('Joining…');
    final ok = await NativeBridge.joinNetwork(_ssid.text.trim(), _pw.text, int.tryParse(_sec.text) ?? 1);
    show('Joined: $ok');
  }

  Future<void> _listen() async {
    await _server?.close();
    try {
      _server = await ServerSocket.bind(InternetAddress.anyIPv4, 47820);
      setState(() => _tcp = 'Listening on 47820');
      _server!.listen((s) {
        utf8.decoder.bind(s).join().then((text) {
          setState(() => _tcp = 'Received from ${s.remoteAddress.address}: $text');
        });
      });
    } catch (e) {
      setState(() => _tcp = 'Listen failed: $e');
    }
  }

  Future<void> _sendHello() async {
    try {
      final s = await Socket.connect(_ip.text.trim(), 47820, timeout: const Duration(seconds: 10));
      s.write('hello from $_model');
      await s.flush();
      await s.close();
      setState(() => _tcp = 'Sent hello to ${_ip.text}');
    } catch (e) {
      setState(() => _tcp = 'Send failed: $e');
    }
  }

  String _file = '';
  String _e2e = '';

  Future<void> _ensureCore() async {
    if (!Identity.instance.isLoaded) await Identity.instance.load();
    await Settings.instance.load();
    await PeerStore.instance.load();
    await HistoryStore.instance.load();
    final c = TransferController.instance;
    c.onPairingCode ??= (code, name) async =>
        await _ask('Pairing with $name', 'Code: ${formatCode(code)}', 'Codes match', 'Different');
    c.onIncomingOffer ??= (name, files, total) async => await _ask(
        'Incoming from $name', '${files.length} files, ${(total / 1048576).toStringAsFixed(1)} MB',
        'Accept', 'Reject');
    c.removeListener(_onController);
    c.addListener(_onController);
  }

  void _onController() {
    final c = TransferController.instance;
    if (!mounted) return;
    final mb = c.doneBytes / 1048576;
    setState(() => _e2e = '${c.direction} ${c.phase.name} ${c.peerName}\n'
        '${mb.toStringAsFixed(1)} / ${(c.totalBytes / 1048576).toStringAsFixed(1)} MB  '
        '${(c.speedBps / 1048576).toStringAsFixed(1)} MB/s\n'
        'outcome: ${c.outcome?.name ?? '-'} ${c.errorCode ?? ''}');
  }

  Future<bool> _ask(String title, String text, String yes, String no) async {
    final r = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text, style: const TextStyle(fontSize: 22)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(no)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _hostAndServe() async {
    await _ensureCore();
    await _startHotspot();
    await TransferServer.instance.start();
    setState(() => _e2e = 'Server on port ${TransferServer.instance.port}');
  }

  Future<void> _joinPickSend() async {
    await _ensureCore();
    await TransferServer.instance.start();
    await _joinNetwork();
    final picked = await NativeBridge.pickFiles();
    if (picked.isEmpty) return;
    TransferController.instance.clear();
    await TransferController.instance.send(
      Peer(name: 'Host', host: _ip.text.trim(), port: defaultPort, fp: ''),
      [for (final m in picked) SendFile.fromPicked(m)],
    );
  }

  Future<void> _pickAndHash() async {
    final picked = await NativeBridge.pickFiles();
    if (picked.isEmpty) return;
    final f = SendFile.fromPicked(picked.first);
    setState(() => _file = 'Hashing ${f.name} (${f.size} B)…');
    final sw = Stopwatch()..start();
    try {
      final digest = await sha256.bind(f.open()).first;
      final secs = sw.elapsedMilliseconds / 1000;
      final mbs = secs > 0 ? f.size / 1048576 / secs : 0;
      setState(() => _file = '${f.name}\n${f.size} B\nSHA-256 $digest\n${mbs.toStringAsFixed(1)} MB/s');
    } catch (e) {
      setState(() => _file = 'Read failed: $e');
    } finally {
      await f.close();
    }
  }

  Future<void> _writeTest({required bool keep}) async {
    setState(() => _file = 'Writing 100 MB…');
    try {
      final t = await createMediaStoreTarget('test.bin');
      final chunk = Uint8List(1 << 20);
      for (var i = 0; i < 100; i++) {
        t.sink.add(chunk);
        if (i % 8 == 7) await t.sink.flush();
      }
      if (keep) {
        final uri = await t.commit();
        setState(() => _file = 'Saved: $uri');
      } else {
        await t.discard();
        setState(() => _file = 'Written then deleted');
      }
    } catch (e) {
      setState(() => _file = 'Write failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Off-Grid Share debug')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Model: $_model'),
          const Divider(),
          Wrap(spacing: 8, children: [
            FilledButton(onPressed: _startHotspot, child: const Text('Start hotspot')),
            OutlinedButton(
              onPressed: () async {
                await NativeBridge.stopHotspot();
                setState(() => _hotspot = 'Stopped');
              },
              child: const Text('Stop hotspot'),
            ),
          ]),
          SelectableText(_hotspot),
          const Divider(),
          TextField(controller: _ssid, decoration: const InputDecoration(labelText: 'SSID')),
          TextField(controller: _pw, decoration: const InputDecoration(labelText: 'Password')),
          TextField(controller: _sec, decoration: const InputDecoration(labelText: 'Security (1/2/3)')),
          Wrap(spacing: 8, children: [
            FilledButton(onPressed: _joinNetwork, child: const Text('Join')),
            OutlinedButton(
              onPressed: () async {
                await NativeBridge.leaveNetwork();
                setState(() => _join = 'Left');
              },
              child: const Text('Leave'),
            ),
          ]),
          Text(_join),
          const Divider(),
          TextField(controller: _ip, decoration: const InputDecoration(labelText: 'Host IP')),
          Wrap(spacing: 8, children: [
            FilledButton(onPressed: _listen, child: const Text('Listen')),
            OutlinedButton(onPressed: _sendHello, child: const Text('Send hello')),
          ]),
          SelectableText(_tcp),
          const Divider(),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton(onPressed: _pickAndHash, child: const Text('Pick & hash')),
            OutlinedButton(onPressed: () => _writeTest(keep: true), child: const Text('Write 100 MB')),
            OutlinedButton(onPressed: () => _writeTest(keep: false), child: const Text('Write + delete')),
          ]),
          SelectableText(_file),
          const Divider(),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton(onPressed: _hostAndServe, child: const Text('Start hotspot + server')),
            OutlinedButton(onPressed: _joinPickSend, child: const Text('Join + pick + send to IP')),
            OutlinedButton(
                onPressed: TransferController.instance.cancel, child: const Text('Cancel transfer')),
          ]),
          SelectableText(_e2e),
        ],
      ),
    );
  }
}
