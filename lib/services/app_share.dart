import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../strings.dart';
import 'native_bridge.dart';

/// Sharing the app itself: as a link, or as the installed APK (works offline).
class AppShare {
  static Future<void> shareLink() async {
    await SharePlus.instance.share(ShareParams(text: S.shareAppText));
  }

  static Future<void> shareApk() async {
    final source = await NativeBridge.apkPath();
    if (source == null) throw StateError('APK path not available');
    final dir = Directory(p.join((await getTemporaryDirectory()).path, 'apk'));
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    final target = File(p.join(dir.path, 'Off-Grid_Share_${S.appVersion}.apk'));
    await File(source).copy(target.path);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(target.path, mimeType: 'application/vnd.android.package-archive')],
        text: S.appName,
      ),
    );
  }
}
