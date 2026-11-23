import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/evento.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class AlertScreen extends StatefulWidget {
  const AlertScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<AlertScreen> createState() => _AlertScreenState();
}

class _AlertScreenState extends State<AlertScreen> {
  late final ApiService _apiService;

  bool _cargando = true;
  String? _error;
  bool _hayAlerta = false;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? ApiService();
    _consultarAlerta();
  }

  Future<void> _consultarAlerta() async {
    if (!mounted) return;

    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final adultos = await _apiService.obtenerAdultosMayores();

      final activos = adultos.where((adulto) => adulto.activo).toList();

      if (activos.isEmpty) {
        if (!mounted) return;

        setState(() {
          _hayAlerta = false;
          _cargando = false;
        });
        return;
      }

      final adulto = activos.first;

      final eventos = await _apiService.obtenerEventos(adulto.idAdulto);

      // Eventos que requieren atención por una posible emergencia.
      const tiposEmergencia = {
        'CAIDA_DETECTADA',
        'PULSO_ANOMALO',
        'ASISTENCIA_VOZ',
      };

      final alertasPendientes = eventos.where((Evento evento) {
        return evento.estadoAtencion == 'PENDIENTE' &&
            tiposEmergencia.contains(evento.tipoEvento);
      }).toList();

      if (!mounted) return;

      setState(() {
        _hayAlerta = alertasPendientes.isNotEmpty;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _cargando = false;
      });
    }
  }

  Future<void> _llamarEmergencias() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.card,
        title: const Text('Llamar a emergencias'),
        content: const Text('¿Deseas iniciar una llamada al 911?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Llamar al 911'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    try {
      final uri = Uri(scheme: 'tel', path: '911');
      final iniciado = await launchUrl(uri);

      if (!iniciado && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No fue posible iniciar la llamada desde este dispositivo.',
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo iniciar la llamada.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SizedBox.expand(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _hayAlerta
                  ? [AppTheme.alertBackgroundStart, AppTheme.background]
                  : [AppTheme.background, AppTheme.background],
            ),
          ),
          child: SafeArea(
            child: Stack(
              children: [
                SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 58, 24, 24),
                  child: Center(child: _contenido()),
                ),

                Positioned(
                  top: 0,
                  left: 0,
                  child: IconButton(
                    tooltip: 'Regresar',
                    onPressed: () {
                      Navigator.of(context).maybePop();
                    },
                    icon: const Icon(Icons.arrow_back),
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _contenido() {
    if (_cargando) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: CircularProgressIndicator(),
      );
    }

    if (_error != null) {
      return _mensaje(
        icon: Icons.cloud_off_outlined,
        titulo: 'No se pudo consultar el estado',
        descripcion: 'Verifica la conexión con el servidor.',
        boton: true,
      );
    }

    if (!_hayAlerta) {
      return _mensaje(
        icon: Icons.verified_user_outlined,
        titulo: 'Sin alertas activas',
        descripcion: 'ALMA continúa monitoreando.',
        boton: true,
      );
    }

    return _alertaEmergencia();
  }

  Widget _alertaEmergencia() {
    return Column(
      children: [
        Container(
          width: 82,
          height: 82,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.warning, width: 1.5),
          ),
          child: const Icon(
            Icons.warning_amber_outlined,
            color: AppTheme.warning,
            size: 42,
          ),
        ),

        const SizedBox(height: 22),

        const Text(
          '¡ALMA detectó una emergencia!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            height: 1.2,
          ),
        ),

        const SizedBox(height: 14),

        const Text(
          'Se requiere atención del cuidador.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.secondaryText,
            fontSize: 14,
            height: 1.5,
          ),
        ),

        const SizedBox(height: 40),

        SizedBox(
          width: double.infinity,
          height: 55,
          child: ElevatedButton.icon(
            onPressed: _llamarEmergencias,
            icon: const Icon(Icons.call),
            label: const Text(
              'Llamar a Emergencias (911)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),
        ),

        const SizedBox(height: 16),

        TextButton.icon(
          onPressed: _consultarAlerta,
          icon: const Icon(Icons.refresh),
          label: const Text('Actualizar'),
        ),
      ],
    );
  }

  Widget _mensaje({
    required IconData icon,
    required String titulo,
    required String descripcion,
    bool boton = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 42, color: AppTheme.secondaryText),

          const SizedBox(height: 18),

          Text(
            titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 10),

          Text(
            descripcion,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.secondaryText,
              fontSize: 13,
              height: 1.5,
            ),
          ),

          if (boton) ...[
            const SizedBox(height: 16),

            TextButton.icon(
              onPressed: _consultarAlerta,
              icon: const Icon(Icons.refresh),
              label: const Text('Actualizar'),
            ),
          ],
        ],
      ),
    );
  }
}
