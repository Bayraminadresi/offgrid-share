import 'package:flutter/material.dart';

import '../strings.dart';

/// Placeholder until its task.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(S.settings)));
}
