import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/host_session.dart';
import '../services/permissions.dart';
import '../strings.dart';
import 'send_screen.dart';

/// "Receive files": starts this phone's own network and shows the QR the sender scans.
/// Once a phone has joined, files can be sent back to it from here.
/// Back keeps the network on (Home shows a banner); "Close network" stops it.
class HostScreen extends StatefulWidget {
  const HostScreen({super.key});

  @override
  State<HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends State<HostScreen> {
  String? _permError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final s = HostSession.instance;
    if (s.isOpen) return;
    final err = await Permissions.ensureWifiPermission(context);
    if (!mounted) return;
    setState(() => _permError = err);
    if (err != null) return;
    await s.start();
  }

  Widget _body(HostSession s) {
    if (_permError != null) {
      return _message(Icons.block, S.error(_permError), retry: true);
    }
    switch (s.state) {
      case HostState.idle:
      case HostState.starting:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(S.hostStarting),
        ]);
      case HostState.failed:
        return _message(Icons.error_outline, S.error(s.errorCode), retry: true);
      case HostState.closed:
        return _message(Icons.wifi_off, S.hostClosed, retry: true);
      case HostState.open:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Text(S.hostScan, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: QrImageView(data: s.qrData, size: 260, backgroundColor: Colors.white),
          ),
          const SizedBox(height: 16),
          Text(s.ssid, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 16),
          if (s.joinedName == null)
            Row(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Text(S.hostWaiting),
            ])
          else
            Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.check_circle, color: Colors.green),
                const SizedBox(width: 8),
                Flexible(child: Text(S.hostJoined(s.joinedName!), style: Theme.of(context).textTheme.titleMedium)),
              ]),
              if (s.joinedPeer != null) ...[
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => SendScreen(target: s.joinedPeer))),
                  icon: const Icon(Icons.send),
                  label: Text(S.sendToPeer(s.joinedName!)),
                ),
              ],
            ]),
          const SizedBox(height: 12),
          Text(S.hostKeepOpen, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        ]);
    }
  }

  Widget _message(IconData icon, String text, {bool retry = false}) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center),
          if (retry) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: _start, child: Text(S.tryAgain)),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    final s = HostSession.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(S.hostTitle)),
        body: Center(
          child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: _body(s)),
        ),
        bottomNavigationBar: s.isOpen
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await s.stop();
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.wifi_off),
                    label: Text(S.closeNetwork),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
