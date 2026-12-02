import 'package:material_ui/material_ui.dart';

import '../services/history_store.dart';
import '../services/native_bridge.dart';
import '../strings.dart';
import '../widgets/format.dart';

/// Local list of sent and received transfers. Received files can be opened.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  String _date(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _open(BuildContext context, HistoryFile f) async {
    final ok = await NativeBridge.openUri(f.uri!);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(S.fileMissing)));
    }
  }

  Future<void> _clear(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(S.clearHistory),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(S.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(S.delete)),
        ],
      ),
    );
    if (yes == true) await HistoryStore.instance.clear();
  }

  @override
  Widget build(BuildContext context) {
    final h = HistoryStore.instance;
    return ListenableBuilder(
      listenable: h,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(S.history),
          actions: [
            if (h.all.isNotEmpty)
              IconButton(
                  tooltip: S.clearHistory, icon: const Icon(Icons.delete_sweep), onPressed: () => _clear(context)),
          ],
        ),
        body: h.all.isEmpty
            ? Center(child: Text(S.historyEmpty))
            : ListView.builder(
                itemCount: h.all.length,
                itemBuilder: (context, i) {
                  final e = h.all[i];
                  final received = e.dir == 'received';
                  final total = e.files.fold<int>(0, (a, f) => a + f.size);
                  final ok = e.outcome == 'ok';
                  return ExpansionTile(
                    leading: Icon(received ? Icons.download : Icons.upload,
                        color: ok ? null : Theme.of(context).colorScheme.error),
                    title: Text('${received ? S.received : S.sent} · ${e.peer}'),
                    subtitle: Text('${S.filesSummary(e.files.length, formatSize(total))}\n'
                        '${_date(e.at)} · ${S.outcomeLabel(e.outcome)}'),
                    children: [
                      for (final f in e.files)
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.insert_drive_file_outlined),
                          title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: Text(formatSize(f.size)),
                          onTap: received && f.uri != null ? () => _open(context, f) : null,
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
