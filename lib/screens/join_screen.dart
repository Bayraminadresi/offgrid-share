import 'package:material_ui/material_ui.dart';

import '../services/join_session.dart';
import '../services/permissions.dart';
import '../strings.dart';

/// "Join network": scans the host QR, joins its hotspot, then returns to Home.
class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key});

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  String? _permError;

  @override
  void initState() {
    super.initState();
    JoinSession.instance.addListener(_onChange);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scan());
  }

  @override
  void dispose() {
    JoinSession.instance.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final s = JoinSession.instance;
    if (s.state == JoinState.idle && mounted && _permError == null) {
      Navigator.of(context).maybePop(); // scanner cancelled
    }
    if (s.state == JoinState.connected) {
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  Future<void> _scan() async {
    final err = await Permissions.ensureWifiPermission(context, needWifiOn: true);
    if (!mounted) return;
    setState(() => _permError = err);
    if (err != null) return;
    await JoinSession.instance.scanAndJoin();
  }

  @override
  Widget build(BuildContext context) {
    final s = JoinSession.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        Widget body;
        if (_permError != null) {
          body = _message(Icons.block, S.error(_permError));
        } else {
          switch (s.state) {
            case JoinState.idle:
            case JoinState.scanning:
              body = const CircularProgressIndicator();
            case JoinState.badQr:
              body = _message(Icons.qr_code_2, S.badQr);
            case JoinState.connecting:
              body = Column(mainAxisSize: MainAxisSize.min, children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(S.joinConnecting, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(S.joinTapConnect, textAlign: TextAlign.center),
              ]);
            case JoinState.connected:
              body = Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.check_circle, size: 56, color: Colors.green),
                const SizedBox(height: 12),
                Text(S.joinConnected(s.hostName), style: Theme.of(context).textTheme.titleMedium),
              ]);
            case JoinState.failed:
              body = _message(Icons.error_outline, S.error(s.errorCode));
            case JoinState.lost:
              body = _message(Icons.wifi_off, S.networkLost);
          }
        }
        return Scaffold(
          appBar: AppBar(title: Text(S.joinTitle)),
          body: Center(child: Padding(padding: const EdgeInsets.all(24), child: body)),
        );
      },
    );
  }

  Widget _message(IconData icon, String text) => Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 48),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(onPressed: _scan, child: Text(S.scanAgain)),
      ]);
}
