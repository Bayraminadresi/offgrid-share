import 'dart:async';

import 'package:flutter/material.dart';

import '../models/peer.dart';
import '../models/send_file.dart';
import '../services/discovery.dart';
import '../services/host_session.dart';
import '../services/join_session.dart';
import '../services/native_bridge.dart';
import '../services/peer_store.dart';
import '../services/permissions.dart';
import '../services/transfer_controller.dart';
import '../strings.dart';
import '../widgets/format.dart';
import 'debug_screen.dart';
import 'history_screen.dart';
import 'host_screen.dart';
import 'join_screen.dart';
import 'settings_screen.dart';

/// Files picked or shared, waiting for a peer tap: [{uri, name, size}].
final pendingFiles = ValueNotifier<List<Map<String, dynamic>>>([]);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  StreamSubscription<List<Map<String, dynamic>>>? _sharedSub;
  JoinState _lastJoin = JoinSession.instance.state;

  @override
  void initState() {
    super.initState();
    // Files shared from another app: on cold start and while already open.
    NativeBridge.takeSharedFiles().then((f) {
      if (f.isNotEmpty) pendingFiles.value = f;
    }).catchError((Object _) {});
    _sharedSub = NativeBridge.sharedFiles.listen((f) => pendingFiles.value = f);
    JoinSession.instance.addListener(_onJoin);
  }

  @override
  void dispose() {
    _sharedSub?.cancel();
    JoinSession.instance.removeListener(_onJoin);
    super.dispose();
  }

  void _onJoin() {
    final s = JoinSession.instance.state;
    if (s == JoinState.lost && _lastJoin != JoinState.lost && mounted) _snack(S.networkLost);
    _lastJoin = s;
  }

  Future<void> _pick({required bool media}) async {
    final picked = await NativeBridge.pickFiles(media: media);
    if (picked.isEmpty) return;
    final known = {for (final f in pendingFiles.value) f['uri']};
    pendingFiles.value = [
      ...pendingFiles.value,
      for (final f in picked)
        if (!known.contains(f['uri'])) f,
    ];
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _tapPeer(Peer peer) async {
    final files = pendingFiles.value;
    if (files.isEmpty) {
      _snack(S.pickFirst);
      return;
    }
    final c = TransferController.instance;
    if (c.active) {
      _snack(S.busyNow);
      return;
    }
    await Permissions.ensureNotification();
    c.clear();
    await c.send(peer, [for (final m in files) SendFile.fromPicked(m)]);
  }

  Widget _filesBar() => ValueListenableBuilder(
        valueListenable: pendingFiles,
        builder: (context, files, _) {
          if (files.isEmpty) return const SizedBox.shrink();
          final total = files.fold<int>(0, (a, f) => a + ((f['size'] as num?)?.toInt() ?? 0));
          return Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: ListTile(
              leading: const Icon(Icons.attach_file),
              title: Text(S.filesSummary(files.length, formatSize(total))),
              subtitle: Text(S.tapToSend),
              trailing: TextButton(onPressed: () => pendingFiles.value = [], child: Text(S.clearFiles)),
            ),
          );
        },
      );

  Widget _peerList() => ListenableBuilder(
        listenable: Listenable.merge([Discovery.instance, PeerStore.instance]),
        builder: (context, _) {
          final peers = Discovery.instance.peers;
          if (peers.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Row(children: [
                const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 16),
                Expanded(child: Text(S.searching)),
              ]),
            );
          }
          return Column(children: [
            for (final p in peers)
              Card(
                child: ListTile(
                  leading: Icon(p.manual ? Icons.wifi_tethering : Icons.smartphone),
                  title: Text(p.name),
                  subtitle: PeerStore.instance.isPaired(p.fp)
                      ? Row(children: [
                          const Icon(Icons.verified, size: 16, color: Colors.green),
                          const SizedBox(width: 4),
                          Text(S.paired),
                        ])
                      : null,
                  trailing: const Icon(Icons.send),
                  onTap: () => _tapPeer(p),
                ),
              ),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onLongPress: () =>
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DebugScreen())),
          child: const Text(S.appName),
        ),
        actions: [
          IconButton(
            tooltip: S.history,
            icon: const Icon(Icons.history),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HistoryScreen())),
          ),
          IconButton(
            tooltip: S.settings,
            icon: const Icon(Icons.settings),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SessionBanners(),
          _filesBar(),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => _pick(media: false),
                icon: const Icon(Icons.folder_open),
                label: Text(S.files),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => _pick(media: true),
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(S.photosVideos),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HostScreen())),
                icon: const Icon(Icons.wifi_tethering),
                label: Text(S.createNetwork),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const JoinScreen())),
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(S.joinNetwork),
              ),
            ),
          ]),
          const SizedBox(height: 20),
          Text(S.nearbyPhones, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _peerList(),
        ],
      ),
    );
  }
}

/// Banners while this phone hosts a network or has joined one.
class SessionBanners extends StatelessWidget {
  const SessionBanners({super.key});

  @override
  Widget build(BuildContext context) {
    final host = HostSession.instance, join = JoinSession.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([host, join]),
      builder: (context, _) => Column(children: [
        if (host.isOpen)
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: ListTile(
              leading: const Icon(Icons.wifi_tethering),
              title: Text(S.hostActive),
              subtitle: host.joinedName == null ? null : Text(S.hostJoined(host.joinedName!)),
              trailing: Wrap(spacing: 4, children: [
                IconButton(
                  tooltip: S.showQr,
                  icon: const Icon(Icons.qr_code_2),
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HostScreen())),
                ),
                IconButton(tooltip: S.closeNetwork, icon: const Icon(Icons.close), onPressed: host.stop),
              ]),
            ),
          ),
        if (join.isJoined)
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: ListTile(
              leading: const Icon(Icons.wifi),
              title: Text(S.joinedTo(join.hostName)),
              trailing: TextButton(onPressed: join.leave, child: Text(S.leaveNetwork)),
            ),
          ),
      ]),
    );
  }
}
