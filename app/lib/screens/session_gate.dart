import 'package:flutter/material.dart';

import '../services/session_service.dart';
import '../theme/app_theme.dart';
import 'app_shell.dart';
import 'welcome_screen.dart';

class SessionGate extends StatefulWidget {
  const SessionGate({super.key, required this.sessionService});

  final SessionService sessionService;

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  bool _restoring = true;

  @override
  void initState() {
    super.initState();
    widget.sessionService.addListener(_onSessionChanged);
    _restore();
  }

  @override
  void didUpdateWidget(covariant SessionGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionService != widget.sessionService) {
      oldWidget.sessionService.removeListener(_onSessionChanged);
      widget.sessionService.addListener(_onSessionChanged);
    }
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _restore() async {
    setState(() {
      _restoring = true;
    });
    await widget.sessionService.restore();
    if (mounted) {
      setState(() {
        _restoring = false;
      });
    }
  }

  @override
  void dispose() {
    widget.sessionService.removeListener(_onSessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_restoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final service = widget.sessionService;
    final profile = service.perfil;
    if (profile != null) {
      return AppShell(
        apiService: service.apiService,
        profile: profile,
        onUpdateProfile: service.actualizarPerfil,
        onSignOut: service.cerrarSesion,
      );
    }

    if (service.error != null && service.hasSavedSession) {
      return _connectionError(service.error!);
    }

    return WelcomeScreen(sessionService: service);
  }

  Widget _connectionError(String message) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppTheme.card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_off_outlined,
                      color: AppTheme.warning,
                      size: 44,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No se pudo recuperar el perfil',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.secondaryText,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _restore,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Reintentar'),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        try {
                          await widget.sessionService.cerrarSesion();
                        } catch (_) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'No se pudo borrar la sesión segura.',
                                ),
                              ),
                            );
                          }
                        }
                      },
                      child: const Text('Usar otra cuenta'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
