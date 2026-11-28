import 'package:flutter/material.dart';

import 'screens/debug_screen.dart';
import 'services/native_bridge.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  NativeBridge.init();
  runApp(const OffGridShareApp());
}

class OffGridShareApp extends StatelessWidget {
  const OffGridShareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Off-Grid Share',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const DebugScreen(),
    );
  }
}
