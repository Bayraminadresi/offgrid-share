import 'package:flutter/material.dart';

import '../services/native_bridge.dart';

/// Temporary developer screen collecting spike buttons (removed in T31).
class DebugScreen extends StatefulWidget {
  const DebugScreen({super.key});

  @override
  State<DebugScreen> createState() => _DebugScreenState();
}

class _DebugScreenState extends State<DebugScreen> {
  String _model = '…';

  @override
  void initState() {
    super.initState();
    NativeBridge.deviceModel().then((m) => setState(() => _model = m));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Off-Grid Share debug')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Model: $_model'),
        ],
      ),
    );
  }
}
