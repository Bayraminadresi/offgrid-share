import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import '../strings.dart';
import '../widgets/tour_kit.dart';

/// First-run tour: welcome and language, how it works in three drawings, privacy.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  Future<void> _setLang(AppLang l) async {
    S.lang = l;
    await Settings.instance.setLang(l == AppLang.tr ? 'tr' : 'en');
    setState(() {});
  }

  Future<void> _finish() async {
    await Settings.instance.setOnboarded(true);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TourScaffold(
      skipLabel: S.skip,
      nextLabel: S.next,
      startLabel: S.start,
      startIcon: Icons.send_outlined,
      onDone: _finish,
      pages: [
        TourPageData(
          panel: scheme.primaryContainer,
          // The launcher icon is still Flutter's default, so the tour draws its own mark.
          art: const _LogoArt(),
          title: S.welcomeTitle,
          text: S.welcomeText,
          extra: TourLanguageChoice<AppLang>(
            value: S.lang,
            options: [(AppLang.en, S.langEnglish), (AppLang.tr, S.langTurkish)],
            onChanged: _setLang,
          ),
        ),
        TourPageData(panel: scheme.secondaryContainer, art: const _SameWifiArt(), title: S.tour1Title, text: S.howSameWifi),
        TourPageData(panel: scheme.tertiaryContainer, art: const _CreateNetworkArt(), title: S.tour2Title, text: S.howCreate),
        TourPageData(panel: scheme.primaryContainer, art: const _PairArt(), title: S.tour3Title, text: S.howPair),
        TourPageData(
          panel: scheme.secondaryContainer,
          art: TourPrivacyArt(
            icon: Icons.lock_outline,
            chips: [
              (Icons.cloud_off, S.chipNoServer),
              (Icons.lock_outline, S.chipEncrypted),
              (Icons.person_off_outlined, S.chipNoAccount),
              (Icons.block, S.chipNoAds),
            ],
          ),
          title: S.privacyTitle,
          text: '${S.privacyNoInternet} ${S.privacyTls}',
          extra: Text(
            S.privacyInternetPerm,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

// Drawings, each on a 280 x 230 canvas.

/// App mark: two phones exchanging a file, and the app name.
class _LogoArt extends StatelessWidget {
  const _LogoArt();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget phone() => Container(
      width: 30,
      height: 52,
      decoration: BoxDecoration(
        border: Border.all(color: scheme.onPrimary, width: 4),
        borderRadius: BorderRadius.circular(8),
      ),
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(
            color: scheme.primary,
            shape: BoxShape.circle,
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              phone(),
              const SizedBox(width: 6),
              Icon(Icons.sync_alt, color: scheme.onPrimary, size: 30),
              const SizedBox(width: 6),
              phone(),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          S.appName,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: scheme.onPrimaryContainer, letterSpacing: 0.3),
        ),
      ],
    );
  }
}

/// A file card shown on a phone screen.
Widget _fileTile(Color accent) => Container(
  margin: const EdgeInsets.symmetric(horizontal: 10),
  padding: const EdgeInsets.all(8),
  decoration: BoxDecoration(color: const Color(0xFFF1F1F4), borderRadius: BorderRadius.circular(10)),
  child: Row(
    children: [
      Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(6)),
        child: const Icon(Icons.image_outlined, size: 16, color: Colors.white),
      ),
      const SizedBox(width: 6),
      const Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TourLine(44, 5, Color(0xFF555555)),
            SizedBox(height: 4),
            TourLine(26, 4, Color(0xFFAAAAAA)),
          ],
        ),
      ),
    ],
  ),
);

/// Two phones on the same Wi-Fi, a file flying from one to the other.
class _SameWifiArt extends StatelessWidget {
  const _SameWifiArt();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(top: 0, child: Icon(Icons.wifi, size: 46, color: scheme.onSecondaryContainer)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            TourPhone(
              width: 92,
              height: 166,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [_fileTile(scheme.primary)]),
            ),
            const SizedBox(width: 14),
            const Padding(padding: EdgeInsets.only(bottom: 64), child: TourArrow()),
            const SizedBox(width: 14),
            TourPhone(
              width: 92,
              height: 166,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _fileTile(scheme.primary),
                  const SizedBox(height: 8),
                  const Icon(Icons.check_circle, color: Color(0xFF2E7D32), size: 22),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// One phone creates a network and shows a QR code, the other scans it.
class _CreateNetworkArt extends StatelessWidget {
  const _CreateNetworkArt();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TourPhone(
          width: 104,
          height: 190,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.wifi_tethering, size: 22, color: scheme.primary),
              const SizedBox(height: 8),
              const SizedBox(width: 70, height: 70, child: CustomPaint(painter: _QrPainter(Color(0xFF111111)))),
            ],
          ),
        ),
        const SizedBox(width: 18),
        TourPhone(
          width: 104,
          height: 190,
          screen: const Color(0xFF2B2B30),
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                const SizedBox(width: 52, height: 52, child: CustomPaint(painter: _QrPainter(Color(0xFFDDDDDD)))),
                SizedBox(width: 78, height: 78, child: CustomPaint(painter: _CornersPainter(scheme.primaryContainer))),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Both phones show the same six-digit code.
class _PairArt extends StatelessWidget {
  const _PairArt();

  @override
  Widget build(BuildContext context) {
    Widget phone() => TourPhone(
      width: 104,
      height: 186,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(Icons.verified_user_outlined, size: 24, color: Color(0xFF2E7D32)),
          SizedBox(height: 10),
          Text(
            '482 913',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: Color(0xFF1F1F1F)),
          ),
          SizedBox(height: 12),
          TourLine(56, 6, Color(0xFFBDBDBD)),
        ],
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        phone(),
        const SizedBox(width: 12),
        const Icon(Icons.drag_handle, size: 30, color: Color(0xFF2E7D32)),
        const SizedBox(width: 12),
        phone(),
      ],
    );
  }
}

/// A QR-like pattern with the three corner squares.
class _QrPainter extends CustomPainter {
  final Color color;
  const _QrPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const n = 21;
    final cell = size.width / n;
    final p = Paint()..color = color;
    bool finder(int x, int y) => (x < 7 && y < 7) || (x >= n - 7 && y < 7) || (x < 7 && y >= n - 7);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (finder(x, y)) continue;
        if (((x * 7 + y * 13 + x * y) % 5) < 2) canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), p);
      }
    }
    for (final (fx, fy) in [(0, 0), (n - 7, 0), (0, n - 7)]) {
      final o = Offset(fx * cell, fy * cell);
      canvas.drawRect(o & Size(cell * 7, cell * 7), p);
      canvas.drawRect((o + Offset(cell, cell)) & Size(cell * 5, cell * 5), Paint()..color = Colors.white);
      canvas.drawRect((o + Offset(cell * 2, cell * 2)) & Size(cell * 3, cell * 3), p);
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) => oldDelegate.color != color;
}

/// Scanner frame corners.
class _CornersPainter extends CustomPainter {
  final Color color;
  const _CornersPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const l = 16.0;
    final w = size.width;
    final h = size.height;
    for (final (x, y, dx, dy) in [(0.0, 0.0, 1.0, 1.0), (w, 0.0, -1.0, 1.0), (0.0, h, 1.0, -1.0), (w, h, -1.0, -1.0)]) {
      canvas.drawLine(Offset(x, y), Offset(x + dx * l, y), p);
      canvas.drawLine(Offset(x, y), Offset(x, y + dy * l), p);
    }
  }

  @override
  bool shouldRepaint(covariant _CornersPainter oldDelegate) => oldDelegate.color != color;
}
