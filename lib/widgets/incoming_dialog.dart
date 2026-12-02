import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/transfer_engine.dart';
import '../strings.dart';
import 'format.dart';

/// Incoming offer: sender, file names, total size, 60 s countdown. true = Accept.
Future<bool> showIncomingDialog(
    BuildContext context, String peerName, List<OfferFile> files, int total) async {
  final r = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _IncomingDialog(peerName: peerName, files: files, total: total),
  );
  return r ?? false;
}

class _IncomingDialog extends StatefulWidget {
  final String peerName;
  final List<OfferFile> files;
  final int total;
  const _IncomingDialog({required this.peerName, required this.files, required this.total});

  @override
  State<_IncomingDialog> createState() => _IncomingDialogState();
}

class _IncomingDialogState extends State<_IncomingDialog> {
  int _left = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_left <= 1) {
        t.cancel();
        Navigator.of(context).pop(false);
      } else {
        setState(() => _left--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.files.take(6).toList();
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(S.incomingTitle(widget.peerName)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(S.filesSummary(widget.files.length, formatSize(widget.total)),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          for (final f in shown)
            Text('• ${f.name}', maxLines: 1, overflow: TextOverflow.ellipsis),
          if (widget.files.length > shown.length) Text('… +${widget.files.length - shown.length}'),
          const SizedBox(height: 12),
          Text(S.autoReject(_left), style: Theme.of(context).textTheme.bodySmall),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(S.reject)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(S.accept)),
        ],
      ),
    );
  }
}
