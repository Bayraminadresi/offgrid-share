import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import '../strings.dart';

/// First-run tour: language, how it works, privacy.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;

  Future<void> _setLang(AppLang l) async {
    S.lang = l;
    await Settings.instance.setLang(l == AppLang.tr ? 'tr' : 'en');
    setState(() {});
  }

  Future<void> _next() async {
    if (_page < 2) {
      await _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      return;
    }
    await Settings.instance.setOnboarded(true);
    widget.onDone();
  }

  Widget _point(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 14),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16))),
        ]),
      );

  Widget _pageBody(String title, List<Widget> children) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 20),
          ...children,
        ],
      );

  @override
  Widget build(BuildContext context) {
    final langPage = _pageBody(S.languageTitle, [
      Text(S.languageText),
      const SizedBox(height: 16),
      RadioGroup<AppLang>(
        groupValue: S.lang,
        onChanged: (v) => _setLang(v!),
        child: Column(children: [
          for (final l in AppLang.values)
            RadioListTile<AppLang>(
              value: l,
              title: Text(l == AppLang.en ? S.langEnglish : S.langTurkish),
            ),
        ]),
      ),
    ]);
    final howPage = _pageBody(S.howTitle, [
      _point(Icons.wifi, S.howSameWifi),
      _point(Icons.qr_code_2, S.howCreate),
      _point(Icons.pin, S.howPair),
    ]);
    final privacyPage = _pageBody(S.privacyTitle, [
      _point(Icons.cloud_off, S.privacyNoInternet),
      _point(Icons.lock, S.privacyTls),
      _point(Icons.visibility_off, S.privacyNothingLeaves),
      _point(Icons.info_outline, S.privacyInternetPerm),
    ]);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (p) => setState(() => _page = p),
              children: [langPage, howPage, privacyPage],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              for (var i = 0; i < 3; i++)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _page
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              const Spacer(),
              FilledButton(onPressed: _next, child: Text(_page < 2 ? S.next : S.start)),
            ]),
          ),
        ]),
      ),
    );
  }
}
