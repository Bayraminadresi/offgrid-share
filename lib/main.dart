import 'package:flutter/material.dart';

void main() {
  runApp(const OffGridShareApp());
}

class OffGridShareApp extends StatelessWidget {
  const OffGridShareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Off-Grid Share',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const Scaffold(
        body: Center(child: Text('Off-Grid Share')),
      ),
    );
  }
}
