import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'native_bridge.dart';

/// User settings (shared_preferences): deviceName, lang, theme, onboarded.
class Settings extends ChangeNotifier {
  Settings._();
  static final Settings instance = Settings._();

  SharedPreferences? _prefs;
  String deviceName = 'Android';
  String lang = 'en';
  bool onboarded = false;
  ThemeMode themeMode = ThemeMode.system;

  /// [defaultName] replaces the native device model (tests).
  Future<void> load({String? defaultName}) async {
    final p = _prefs = await SharedPreferences.getInstance();
    deviceName = p.getString('deviceName') ?? defaultName ?? await NativeBridge.deviceModel();
    lang = p.getString('lang') == 'tr' ? 'tr' : 'en';
    onboarded = p.getBool('onboarded') ?? false;
    themeMode = switch (p.getString('theme')) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    notifyListeners();
  }

  Future<void> setDeviceName(String name) async {
    final n = name.trim();
    if (n.isEmpty) return;
    deviceName = n;
    await _prefs?.setString('deviceName', n);
    notifyListeners();
  }

  Future<void> setLang(String value) async {
    lang = value == 'tr' ? 'tr' : 'en';
    await _prefs?.setString('lang', lang);
    notifyListeners();
  }

  Future<void> setOnboarded(bool value) async {
    onboarded = value;
    await _prefs?.setBool('onboarded', value);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    await _prefs?.setString('theme', mode.name);
    notifyListeners();
  }
}
