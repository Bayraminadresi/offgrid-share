import 'package:material_ui/material_ui.dart';

import '../models/peer.dart';
import '../models/send_file.dart';
import '../services/discovery.dart';
import '../services/join_session.dart';
import '../services/native_bridge.dart';
import '../services/peer_store.dart';
import '../services/permissions.dart';
import '../services/transfer_controller.dart';
import '../strings.dart';
import '../widgets/format.dart';
import 'join_screen.dart';

/// Files picked or shared, waiting to be sent: [{uri, name, size}].
/// Kept after a transfer so the same files can go to another phone.
final pendingFiles = ValueNotifier<List<Map<String, dynamic>>>([]);

/// "Share files": pick files, then choose a nearby phone or scan the receiver's QR.
/// With [target] (send back / send to the phone that joined), a button sends straight to it.
class SendScreen extends StatefulWidget {
  final Peer? target;
  const SendScreen({super.key, this.target});

  /// True while this screen is on the navigator stack.
  static bool isOpen = false;

  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  @override
  void initState() {
    super.initState();
    SendScreen.isOpen = true;
  }

  @override
  void dispose() {
    SendScreen.isOpen = false;
    pendingFiles.value = [];
    super.dispose();
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(text)));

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

  Future<void> _send(Peer peer) async {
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

  /// Joins the receiver's network by its QR, then sends the picked files to it.
  Future<void> _scan() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const JoinScreen()));
    final peer = JoinSession.instance.joinedPeer;
    if (!mounted || peer == null || !JoinSession.instance.isJoined) return;
    if (pendingFiles.value.isNotEmpty) await _send(peer);
  }

  Widget _filesCard() => ValueListenableBuilder(
        valueListenable: pendingFiles,
        builder: (context, files, _) {
          final scheme = Theme.of(context).colorScheme;
          if (files.isEmpty) {
            return Card(
              child: ListTile(
                leading: const Icon(Icons.attach_file),
                title: Text(S.noFilesYet),
              ),
            );
          }
          final total = files.fold<int>(0, (a, f) => a + ((f['size'] as num?)?.toInt() ?? 0));
          final names = files.take(3).map((f) => '${f['name']}').join(', ');
          return Card(
            color: scheme.primaryContainer,
            child: ListTile(
              leading: const Icon(Icons.attach_file),
              title: Text(S.filesSummary(files.length, formatSize(total))),
              subtitle: Text(files.length > 3 ? '$names…' : names, maxLines: 2, overflow: TextOverflow.ellipsis),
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
              padding: const EdgeInsets.symmetric(vertical: 16),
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
                  onTap: () => _send(p),
                ),
              ),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) {
    final target = widget.target;
    return Scaffold(
      appBar: AppBar(title: Text(S.shareFiles)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _filesCard(),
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
          if (target != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _send(target),
              icon: const Icon(Icons.send),
              label: Text(S.sendToPeer(target.name)),
            ),
          ],
          const SizedBox(height: 24),
          Text(S.sendToTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _peerList(),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _scan,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(S.scanReceiver),
          ),
          const SizedBox(height: 8),
          Text(S.scanReceiverHint, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
