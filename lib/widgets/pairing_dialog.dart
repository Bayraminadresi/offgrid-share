import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/pairing.dart';
import '../strings.dart';

/// Shows the 6-digit code; true = "Codes match". Closes itself after 60 s (false).
Future<bool> showPairingDialog(BuildContext context, String code, String peerName) async {
  final r = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PairingDialog(code: code, peerName: peerName),
  );
  return r ?? false;
}

class _PairingDialog extends StatefulWidget {
  final String code;
  final String peerName;
  const _PairingDialog({required this.code, required this.peerName});

  @override
  State<_PairingDialog> createState() => _PairingDialogState();
}

class _PairingDialogState extends State<_PairingDialog> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 60), () {
      if (mounted) Navigator.of(context).pop(false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(S.pairTitle),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(S.pairText(widget.peerName), textAlign: TextAlign.center),
          const SizedBox(height: 20),
          Text(formatCode(widget.code),
              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  fontWeight: FontWeight.bold, letterSpacing: 4, fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(S.codesDifferent)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(S.codesMatch)),
        ],
      ),
    );
  }
}
