import 'package:flutter/material.dart';

import '../core/identity.dart';
import '../services/app_runtime.dart';
import '../services/peer_store.dart';
import '../services/settings_service.dart';
import '../strings.dart';

/// Phone name, language, paired phones, own key, privacy, version.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _name = TextEditingController(text: Settings.instance.deviceName);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final n = _name.text.trim();
    if (n.isEmpty || n == Settings.instance.deviceName) return;
    await Settings.instance.setDeviceName(n);
    await AppRuntime.instance.restartDiscovery();
    if (mounted) FocusScope.of(context).unfocus();
  }

  /// First 16 hex characters in groups of 4: "a1b2 c3d4 e5f6 0718".
  String _shortFp(String fp) {
    final s = fp.substring(0, fp.length < 16 ? fp.length : 16);
    return [for (var i = 0; i < s.length; i += 4) s.substring(i, i + 4 > s.length ? s.length : i + 4)].join(' ');
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
        child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.primary)),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Settings.instance, PeerStore.instance]),
      builder: (context, _) {
        final peers = PeerStore.instance.all;
        return Scaffold(
          appBar: AppBar(title: Text(S.settings)),
          body: ListView(children: [
            _section(S.deviceName),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _name,
                maxLength: 40,
                decoration: InputDecoration(
                  helperText: S.deviceNameHint,
                  suffixIcon: IconButton(icon: const Icon(Icons.check), tooltip: S.save, onPressed: _saveName),
                ),
                onSubmitted: (_) => _saveName(),
              ),
            ),
            _section(S.language),
            RadioGroup<String>(
              groupValue: Settings.instance.lang,
              onChanged: (v) => Settings.instance.setLang(v ?? 'en'),
              child: const Column(children: [
                RadioListTile<String>(value: 'en', title: Text(S.langEnglish)),
                RadioListTile<String>(value: 'tr', title: Text(S.langTurkish)),
              ]),
            ),
            _section(S.pairedPhones),
            if (peers.isEmpty)
              ListTile(title: Text(S.noPaired))
            else ...[
              for (final p in peers)
                ListTile(
                  leading: const Icon(Icons.smartphone),
                  title: Text(p.name),
                  subtitle: Text(_shortFp(p.fp)),
                  trailing: IconButton(
                    tooltip: S.delete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => PeerStore.instance.remove(p.fp),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(S.unpairHint, style: Theme.of(context).textTheme.bodySmall),
              ),
            ],
            _section(S.myFingerprint),
            ListTile(
              leading: const Icon(Icons.key),
              title: Text(_shortFp(Identity.instance.fingerprint),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 18)),
            ),
            _section(S.privacy),
            ListTile(leading: const Icon(Icons.cloud_off), title: Text(S.privacyNoInternet)),
            ListTile(leading: const Icon(Icons.lock), title: Text(S.privacyTls)),
            ListTile(leading: const Icon(Icons.visibility_off), title: Text(S.privacyNothingLeaves)),
            ListTile(leading: const Icon(Icons.folder), title: Text(S.saveFolder)),
            _section(S.version),
            const ListTile(title: Text('${S.appName} ${S.appVersion}'), subtitle: Text(S.githubUrl)),
            const SizedBox(height: 24),
          ]),
        );
      },
    );
  }
}
