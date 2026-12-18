import 'package:material_ui/material_ui.dart';

import '../core/transfer_engine.dart';
import '../models/send_file.dart';
import '../services/native_bridge.dart';
import '../services/transfer_controller.dart';
import '../strings.dart';
import '../widgets/format.dart';
import '../widgets/open_file.dart';
import 'send_screen.dart';

/// Progress of the single active transfer; opened by `onTransferStarted`.
class TransferScreen extends StatelessWidget {
  const TransferScreen({super.key});

  /// True while this screen is on the navigator stack.
  static bool isOpen = false;

  String _status(TransferController c) {
    switch (c.phase) {
      case TransferPhase.idle:
      case TransferPhase.connecting:
        return S.connecting;
      case TransferPhase.pairing:
        return S.pairing;
      case TransferPhase.waitingAnswer:
        return c.direction == 'send' ? S.waitingAnswer : S.connecting;
      case TransferPhase.transferring:
        return '${S.speed(formatMbs(c.speedBps))} · ${formatSize(c.doneBytes)} / ${formatSize(c.totalBytes)}';
      case TransferPhase.finished:
        if (c.outcome == TransferOutcome.ok) return c.direction == 'send' ? S.sentOk : S.receivedOk;
        return S.error(c.errorCode ?? c.outcome?.name);
    }
  }

  /// "Done": back to Home (a successful send also leaves the share screen).
  void _done(BuildContext context, TransferController c) {
    final sentOk = c.outcome == TransferOutcome.ok && c.direction == 'send';
    c.clear();
    final nav = Navigator.of(context);
    if (sentOk) {
      nav.popUntil((r) => r.isFirst);
    } else {
      nav.pop();
    }
  }

  /// Sender: back to the share screen with the same files, to pick another phone.
  void _another(BuildContext context, TransferController c) {
    c.clear();
    final nav = Navigator.of(context)..pop();
    if (!SendScreen.isOpen) nav.push(MaterialPageRoute(builder: (_) => const SendScreen()));
  }

  /// "Add files" (sender) / "Send files back" (receiver): pick more files and send
  /// them straight to the same phone, staying on this screen. The network stays
  /// up and the phones are already paired, so no QR and no code again.
  Future<void> _addFiles(BuildContext context, TransferController c) async {
    final peer = c.lastPeer;
    if (peer == null) return;
    final media = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.folder_open),
            title: Text(S.files),
            onTap: () => Navigator.of(ctx).pop(false),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(S.photosVideos),
            onTap: () => Navigator.of(ctx).pop(true),
          ),
        ]),
      ),
    );
    if (media == null) return;
    final picked = await NativeBridge.pickFiles(media: media);
    if (picked.isEmpty || c.active) return;
    // "Send to another phone" then offers these latest files.
    pendingFiles.value = picked;
    c.clear();
    await c.send(peer, [for (final m in picked) SendFile.fromPicked(m)]);
  }

  @override
  Widget build(BuildContext context) {
    final c = TransferController.instance;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final finished = c.phase == TransferPhase.finished || c.phase == TransferPhase.idle;
        final total = c.totalBytes;
        final pct = total == 0 ? (c.outcome == TransferOutcome.ok ? 1.0 : 0.0) : c.doneBytes / total;
        final ok = c.outcome == TransferOutcome.ok;
        return PopScope(
          canPop: finished,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) c.clear();
          },
          child: Scaffold(
            appBar: AppBar(
              automaticallyImplyLeading: finished,
              title: Text(c.direction == 'send' ? S.sending : S.receiving),
            ),
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(c.direction == 'send' ? S.toPeer(c.peerName) : S.fromPeer(c.peerName),
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 16),
                Row(children: [
                  if (finished)
                    Icon(ok ? Icons.check_circle : Icons.error_outline,
                        color: ok ? Colors.green : Theme.of(context).colorScheme.error),
                  if (finished) const SizedBox(width: 8),
                  Expanded(child: Text(_status(c), style: Theme.of(context).textTheme.bodyLarge)),
                  Text('${(pct * 100).floor()}%', style: Theme.of(context).textTheme.titleLarge),
                ]),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                    value: c.phase == TransferPhase.transferring || finished ? pct : null, minHeight: 8),
                // Measurement line: average speed and time when done, Wi-Fi band and link speed.
                if ((finished && c.avgBps > 0) || c.link.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      [
                        if (finished && c.avgBps > 0) S.average(formatMbs(c.avgBps), formatDuration(c.elapsed)),
                        if (c.link.isNotEmpty) S.wifiLink(c.link),
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 20),
                if (finished && ok)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(S.tapToOpen, style: Theme.of(context).textTheme.bodySmall),
                  ),
                for (final f in c.files)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(f.size > 0 && f.done >= f.size ? Icons.check : Icons.insert_drive_file_outlined),
                    title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: LinearProgressIndicator(value: f.size == 0 ? (ok ? 1 : 0) : f.done / f.size),
                    trailing: Text(formatSize(f.size)),
                    onTap: finished && ok && f.uri != null ? () => openFile(context, f.uri!) : null,
                  ),
              ],
            ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: !finished
                    ? OutlinedButton(onPressed: c.cancel, child: Text(S.cancel))
                    : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (ok && c.direction == 'send' && c.lastPeer != null) ...[
                          FilledButton.tonalIcon(
                            onPressed: () => _addFiles(context, c),
                            icon: const Icon(Icons.add),
                            label: Text(S.addFilesTo(c.peerName)),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (ok && c.direction == 'send')
                          OutlinedButton.icon(
                            onPressed: () => _another(context, c),
                            icon: const Icon(Icons.forward),
                            label: Text(S.sendToAnother),
                          ),
                        if (ok && c.direction == 'receive' && c.lastPeer != null)
                          FilledButton.tonalIcon(
                            onPressed: () => _addFiles(context, c),
                            icon: const Icon(Icons.reply),
                            label: Text(S.sendBack),
                          ),
                        if (ok) const SizedBox(height: 8),
                        FilledButton(onPressed: () => _done(context, c), child: Text(S.done)),
                      ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Pushes the transfer screen unless it is already open.
void openTransferScreen(NavigatorState nav) {
  if (TransferScreen.isOpen) return;
  TransferScreen.isOpen = true;
  nav.push(MaterialPageRoute(builder: (_) => const TransferScreen())).whenComplete(() {
    TransferScreen.isOpen = false;
  });
}
