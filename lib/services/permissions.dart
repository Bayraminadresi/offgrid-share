import 'package:permission_handler/permission_handler.dart';

import 'native_bridge.dart';

/// Runtime permission helpers. Return null when OK, otherwise an error code
/// (`permission_denied`, `location_off`).
class Permissions {
  /// Wi-Fi permission needed before creating or joining a network.
  /// API >= 33: nearby Wi-Fi devices. API <= 32: location + location service on.
  static Future<String?> wifiStatus({bool request = true}) async {
    final sdk = await NativeBridge.sdkInt();
    final perm = sdk >= 33 ? Permission.nearbyWifiDevices : Permission.location;
    var status = await perm.status;
    if (!status.isGranted && request) status = await perm.request();
    if (!status.isGranted) {
      return status.isPermanentlyDenied ? 'permission_denied_forever' : 'permission_denied';
    }
    if (sdk <= 32 && !await NativeBridge.isLocationEnabled()) return 'location_off';
    return null;
  }
}
