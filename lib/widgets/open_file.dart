import 'package:material_ui/material_ui.dart';

import '../services/native_bridge.dart';
import '../strings.dart';

/// Opens a sent or received file with another app; tells the user when it is gone.
Future<void> openFile(BuildContext context, String uri) async {
  final ok = await NativeBridge.openUri(uri);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(S.fileMissing)));
  }
}
