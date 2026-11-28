import 'package:flutter/material.dart';

import '../strings.dart';

/// Placeholder until its task.
class HostScreen extends StatelessWidget {
  const HostScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(S.hostTitle)));
}
