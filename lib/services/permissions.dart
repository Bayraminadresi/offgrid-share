import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../strings.dart';
import 'native_bridge.dart';

/// Runtime permission helpers.
class Permissions {
  /// Wi-Fi permission needed before creating or joining a network.
  /// API >= 33: nearby Wi-Fi devices. API <= 32: location + location service on.
  /// Returns null when OK, otherwise `permission_denied(_forever)` / `location_off`.
  static Future<String?> wifiStatus({bool request = true, bool needWifiOn = false}) async {
    final sdk = await NativeBridge.sdkInt();
    final perm = sdk >= 33 ? Permission.nearbyWifiDevices : Permission.location;
    var status = await perm.status;
    if (!status.isGranted && request) status = await perm.request();
    if (!status.isGranted) {
      return status.isPermanentlyDenied ? 'permission_denied_forever' : 'permission_denied';
    }
    if (sdk <= 32 && !await NativeBridge.isLocationEnabled()) return 'location_off';
    if (needWifiOn && !await NativeBridge.isWifiEnabled()) return 'wifi_off';
    return null;
  }

  /// Like [wifiStatus] but explains problems with a dialog. Returns the error
  /// code (null = OK) so the caller can show `S.error(code)`.
  /// [needWifiOn]: joining a network needs Wi-Fi switched on (not connected to anything).
  static Future<String?> ensureWifiPermission(BuildContext context, {bool needWifiOn = false}) async {
    final err = await wifiStatus(needWifiOn: needWifiOn);
    if (err == null || !context.mounted) return err;
    if (err == 'wifi_off') {
      final go = await _explain(context, S.wifiOffTitle, S.wifiOffText, S.turnOnWifi);
      if (go) await NativeBridge.openWifiPanel();
      return err;
    }
    if (err == 'location_off') {
      final go = await _explain(context, S.locationOffTitle, S.locationOffText, S.openSettings);
      if (go) await NativeBridge.openLocationSettings();
      return err;
    }
    final go = await _explain(context, S.wifiPermTitle, S.wifiPermText,
        err == 'permission_denied_forever' ? S.openSettings : null);
    if (go) await openAppSettings();
    return 'permission_denied';
  }

  /// Asked before the first transfer. Denied = the transfer still runs, just
  /// without a progress notification.
  static Future<void> ensureNotification() async {
    try {
      final s = await Permission.notification.status;
      if (!s.isGranted && !s.isPermanentlyDenied) await Permission.notification.request();
    } catch (_) {}
  }

  static Future<bool> _explain(BuildContext context, String title, String text, String? action) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(action == null ? S.ok : S.close)),
          if (action != null) FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    );
    return r ?? false;
  }
}
