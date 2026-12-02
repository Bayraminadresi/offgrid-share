import 'package:material_ui/material_ui.dart';

import '../core/identity.dart';
import '../services/app_runtime.dart';
import '../services/app_share.dart';
import '../services/native_bridge.dart';
import '../services/peer_store.dart';
import '../services/settings_service.dart';
import '../strings.dart';
import 'onboarding_screen.dart';

/// Phone name, language, theme, paired phones, own key, privacy, about.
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

  Widget _block(String title, Widget child) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(title), const SizedBox(height: 8), SizedBox(width: double.infinity, child: child)],
        ),
      );

  Future<void> _shareApp() async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.link),
              title: Text(S.shareAppLink),
              onTap: () => Navigator.pop(c, 0),
            ),
            ListTile(
              leading: const Icon(Icons.android),
              title: Text(S.shareAppApk),
              subtitle: Text(S.shareAppApkSub),
              onTap: () => Navigator.pop(c, 1),
            ),
          ],
        ),
      ),
    );
    try {
      if (choice == 0) await AppShare.shareLink();
      if (choice == 1) await AppShare.shareApk();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(S.shareFailed)));
    }
  }

  void _showTour() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (c) => OnboardingScreen(onDone: () => Navigator.of(c).pop())),
    );
  }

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
            _block(
              S.language,
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'en', label: Text(S.langEnglish)),
                  ButtonSegment(value: 'tr', label: Text(S.langTurkish)),
                ],
                selected: {Settings.instance.lang},
                onSelectionChanged: (v) => Settings.instance.setLang(v.first),
              ),
            ),
            _section(S.appearance),
            _block(
              S.theme,
              SegmentedButton<ThemeMode>(
                segments: [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: const Icon(Icons.brightness_auto_outlined),
                    label: Text(S.themeSystem),
                  ),
                  ButtonSegment(value: ThemeMode.light, icon: const Icon(Icons.light_mode_outlined), label: Text(S.themeLight)),
                  ButtonSegment(value: ThemeMode.dark, icon: const Icon(Icons.dark_mode_outlined), label: Text(S.themeDark)),
                ],
                selected: {Settings.instance.themeMode},
                onSelectionChanged: (v) => Settings.instance.setThemeMode(v.first),
              ),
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
            _section(S.about),
            ListTile(leading: const Icon(Icons.slideshow_outlined), title: Text(S.showTour), onTap: _showTour),
            ListTile(leading: const Icon(Icons.ios_share), title: Text(S.shareApp), onTap: _shareApp),
            ListTile(
              leading: const Icon(Icons.code),
              title: Text(S.sourceCode),
              subtitle: const Text(S.githubUrl),
              onTap: () => NativeBridge.openUrl(S.githubUrl),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(S.version),
              subtitle: const Text('${S.appVersion} · ${S.license}'),
            ),
            const SizedBox(height: 24),
          ]),
        );
      },
    );
  }
}
