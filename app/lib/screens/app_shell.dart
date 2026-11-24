import 'dart:async';

import 'package:flutter/material.dart';

import '../services/alma_ai_service.dart';
import '../services/api_service.dart';
import '../services/ble_service.dart';
import '../models/perfil_cuidador.dart';
import '../widgets/app_bottom_navigation_bar.dart';
import 'alert_screen.dart';
import 'home_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.apiService,
    this.profile,
    this.onUpdateProfile,
    this.onSignOut,
    this.aiService,
    this.bleService,
  });

  final ApiService? apiService;
  final PerfilCuidador? profile;
  final Future<void> Function(PerfilCuidador profile)? onUpdateProfile;
  final Future<void> Function()? onSignOut;
  final AlmaAiService? aiService;
  final BleService? bleService;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  late final AlmaAiService _aiService = widget.aiService ?? AlmaAiService();
  late final BleService _bleService = widget.bleService ?? BleService();
  late final bool _ownsAiService = widget.aiService == null;
  late final bool _ownsBleService = widget.bleService == null;

  List<Widget> get _screens => [
    HomeScreen(
      apiService: widget.apiService,
      aiService: _aiService,
      bleService: _bleService,
      adultoMayor: widget.profile?.adultoMayor,
    ),
    HistoryScreen(
      apiService: widget.apiService,
      bleService: _bleService,
      adultoMayor: widget.profile?.adultoMayor,
    ),
    const SizedBox.shrink(),
    SettingsScreen(
      aiService: _aiService,
      bleService: _bleService,
      profile: widget.profile,
      onUpdateProfile: widget.onUpdateProfile,
      onSignOut: widget.onSignOut,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _actualizarPerfilEnAlma();
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile) {
      _actualizarPerfilEnAlma();
    }
  }

  void _actualizarPerfilEnAlma() {
    final profile = widget.profile;
    _aiService.actualizarNombreAdultoMayor(profile?.adultoMayor.nombreCompleto);
    if (profile != null) {
      _aiService.actualizarConfiguracion(
        nuevoTelefono: profile.cuidador.telefono,
      );
    }
  }

  void _selectDestination(int index) {
    if (index != 0) {
      unawaited(_aiService.detenerEscucha());
    }

    if (index == 2) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => AlertScreen(
            apiService: widget.apiService,
            aiService: _aiService,
            bleService: _bleService,
            adultoMayor: widget.profile?.adultoMayor,
          ),
        ),
      );
      return;
    }

    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  void dispose() {
    if (_ownsAiService) _aiService.dispose();
    if (_ownsBleService) _bleService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _screens),
      bottomNavigationBar: AppBottomNavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectDestination,
      ),
    );
  }
}
