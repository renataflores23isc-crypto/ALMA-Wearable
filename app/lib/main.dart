import 'package:flutter/material.dart';

import 'screens/session_gate.dart';
import 'services/session_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AlmaApp());
}

class AlmaApp extends StatefulWidget {
  const AlmaApp({super.key});

  @override
  State<AlmaApp> createState() => _AlmaAppState();
}

class _AlmaAppState extends State<AlmaApp> {
  late final SessionService _sessionService = SessionService();

  @override
  void dispose() {
    _sessionService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ALMA-Wearable',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: SessionGate(sessionService: _sessionService),
    );
  }
}
