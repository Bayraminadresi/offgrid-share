import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/history_store.dart';
import '../services/host_session.dart';
import '../services/join_session.dart';
import '../services/native_bridge.dart';
import '../strings.dart';
import '../widgets/format.dart';
import '../widgets/open_file.dart';
import 'history_screen.dart';
import 'host_screen.dart';
import 'send_screen.dart';
import 'settings_screen.dart';

/// Home: "Share files" and "Receive files", then the most recent files.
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
    NativeBridge.takeSharedFiles().then(_shared).catchError((Object _) {});
    _sharedSub = NativeBridge.sharedFiles.listen(_shared);
    JoinSession.instance.addListener(_onJoin);
  }

  @override
  void dispose() {
    _sharedSub?.cancel();
    JoinSession.instance.removeListener(_onJoin);
    super.dispose();
  }

  void _shared(List<Map<String, dynamic>> files) {
    if (files.isEmpty || !mounted) return;
    pendingFiles.value = files;
    if (!SendScreen.isOpen) _openSend();
  }

  void _onJoin() {
    final s = JoinSession.instance.state;
    if (s == JoinState.lost && _lastJoin != JoinState.lost && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(S.networkLost)));
    }
    _lastJoin = s;
  }

  void _openSend() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SendScreen()));

  void _openReceive() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HostScreen()));

  String _time(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    final now = DateTime.now();
    final today = d.year == now.year && d.month == now.month && d.day == now.day;
    final clock = '${two(d.hour)}:${two(d.minute)}';
    return today ? clock : '${two(d.day)}.${two(d.month)} $clock';
  }

  Widget _recent() => ListenableBuilder(
        listenable: HistoryStore.instance,
        builder: (context, _) {
          final items = [
            for (final e in HistoryStore.instance.all)
              if (e.outcome == 'ok')
                for (final f in e.files) (e, f),
          ].take(8).toList();
          if (items.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(S.noRecentFiles, style: Theme.of(context).textTheme.bodyMedium),
            );
          }
          final scheme = Theme.of(context).colorScheme;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(S.tapToOpen, style: Theme.of(context).textTheme.bodySmall),
            for (final (e, f) in items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: e.dir == 'received' ? scheme.secondaryContainer : scheme.primaryContainer,
                  child: Icon(e.dir == 'received' ? Icons.download : Icons.upload, size: 20),
                ),
                title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  '${e.dir == 'received' ? S.receivedFrom(e.peer) : S.sentTo(e.peer)} · ${_time(e.at)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(formatSize(f.size), style: Theme.of(context).textTheme.bodySmall),
                onTap: f.uri == null ? null : () => openFile(context, f.uri!),
              ),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text(S.appName),
        actions: [
          IconButton(
            tooltip: S.history,
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HistoryScreen())),
          ),
          IconButton(
            tooltip: S.settings,
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SessionBanners(),
          const SizedBox(height: 4),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: _ActionCard(
                  icon: Icons.upload_rounded,
                  title: S.shareFiles,
                  subtitle: S.shareFilesSub,
                  color: scheme.primaryContainer,
                  onColor: scheme.onPrimaryContainer,
                  onTap: _openSend,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActionCard(
                  icon: Icons.download_rounded,
                  title: S.receiveFiles,
                  subtitle: S.receiveFilesSub,
                  color: scheme.secondaryContainer,
                  onColor: scheme.onSecondaryContainer,
                  onTap: _openReceive,
                ),
              ),
            ]),
          ),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: Text(S.recentFiles, style: Theme.of(context).textTheme.titleMedium)),
            TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HistoryScreen())),
              child: Text(S.seeAll),
            ),
          ]),
          _recent(),
        ],
      ),
    );
  }
}

/// A large tappable card: icon, title, one line of explanation.
class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final Color color, onColor;
  final VoidCallback onTap;
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 40, color: onColor),
            const SizedBox(height: 14),
            Text(title, style: t.titleLarge?.copyWith(color: onColor, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(subtitle, style: t.bodySmall?.copyWith(color: onColor)),
          ]),
        ),
      ),
    );
  }
}

/// Banners while this phone is receiving (its own network) or has joined a receiver.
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
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HostScreen())),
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
