import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/transfer_screen.dart';
import 'services/app_runtime.dart';
import 'services/permissions.dart';
import 'services/settings_service.dart';
import 'services/transfer_controller.dart';
import 'strings.dart';
import 'widgets/incoming_dialog.dart';
import 'widgets/pairing_dialog.dart';

/// Lets the transfer controller show dialogs and screens from anywhere.
final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppRuntime.instance.init();
  _registerHooks();
  runApp(const OffGridShareApp());
  AppRuntime.instance.startServices();
}

void _registerHooks() {
  final c = TransferController.instance;
  c.onPairingCode = (code, name) async {
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return false;
    return showPairingDialog(ctx, code, name);
  };
  c.onIncomingOffer = (name, files, total) async {
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return false;
    final ok = await showIncomingDialog(ctx, name, files, total);
    if (ok) await Permissions.ensureNotification();
    return ok;
  };
  c.onTransferStarted = () {
    final nav = navigatorKey.currentState;
    if (nav != null) openTransferScreen(nav);
  };
}

class OffGridShareApp extends StatelessWidget {
  const OffGridShareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Settings.instance,
      builder: (context, _) {
        S.lang = Settings.instance.lang == 'tr' ? AppLang.tr : AppLang.en;
        return MaterialApp(
          navigatorKey: navigatorKey,
          title: S.appName,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
          darkTheme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true, brightness: Brightness.dark),
          themeMode: Settings.instance.themeMode,
          home: Settings.instance.onboarded
              ? const HomeScreen()
              : OnboardingScreen(
                  onDone: () => navigatorKey.currentState!
                      .pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen())),
                ),
        );
      },
    );
  }
}
