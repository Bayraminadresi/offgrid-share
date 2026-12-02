import 'package:material_ui/material_ui.dart';

import '../core/transfer_engine.dart';
import '../services/transfer_controller.dart';
import '../strings.dart';
import '../widgets/format.dart';
import 'home_screen.dart';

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

  void _done(BuildContext context, TransferController c) {
    if (c.outcome == TransferOutcome.ok && c.direction == 'send') pendingFiles.value = [];
    c.clear();
    Navigator.of(context).pop();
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
                const SizedBox(height: 20),
                for (final f in c.files)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(f.size > 0 && f.done >= f.size ? Icons.check : Icons.insert_drive_file_outlined),
                    title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: LinearProgressIndicator(value: f.size == 0 ? (ok ? 1 : 0) : f.done / f.size),
                    trailing: Text(formatSize(f.size)),
                  ),
              ],
            ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: finished
                    ? FilledButton(onPressed: () => _done(context, c), child: Text(S.done))
                    : OutlinedButton(onPressed: c.cancel, child: Text(S.cancel)),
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
