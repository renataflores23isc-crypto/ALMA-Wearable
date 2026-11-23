import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../widgets/app_bottom_navigation_bar.dart';
import 'alert_screen.dart';
import 'home_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  late final List<Widget> _screens = [
    HomeScreen(apiService: widget.apiService),
    HistoryScreen(apiService: widget.apiService),
    const SizedBox.shrink(),
    const SettingsScreen(),
  ];

  void _selectDestination(int index) {
    if (index == 2) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => AlertScreen(apiService: widget.apiService),
        ),
      );
      return;
    }

    setState(() {
      _selectedIndex = index;
    });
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
