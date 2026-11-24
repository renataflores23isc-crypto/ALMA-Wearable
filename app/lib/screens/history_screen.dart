import 'package:flutter/material.dart';

import '../models/adulto_mayor.dart';
import '../models/evento.dart';
import '../models/sensor_data.dart';
import '../services/api_service.dart';
import '../services/ble_service.dart';
import '../theme/app_theme.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    this.apiService,
    this.bleService,
    this.adultoMayor,
  });

  final ApiService? apiService;
  final BleService? bleService;
  final AdultoMayor? adultoMayor;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final ApiService _apiService;

  bool _cargando = true;
  String? _error;

  List<Evento> _eventos = [];
  AdultoMayor? _adulto;

  @override
  void initState() {
    super.initState();

    _apiService = widget.apiService ?? ApiService();
    widget.bleService?.addListener(_onBleStateChanged);
    _adulto = widget.adultoMayor;

    _cargarHistorial();
  }

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.adultoMayor?.idAdulto != widget.adultoMayor?.idAdulto) {
      _adulto = widget.adultoMayor;
      _cargarHistorial();
    }
  }

  void _onBleStateChanged() {
    if (mounted) setState(() {});
  }

  List<EventoRegistro> get _eventosLocales =>
      widget.bleService?.historial
          .where((evento) => evento.tipo != 'NORMAL')
          .toList() ??
      [];

  @override
  void dispose() {
    widget.bleService?.removeListener(_onBleStateChanged);
    super.dispose();
  }

  Future<void> _cargarHistorial() async {
    if (!mounted) return;

    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      var selectedAdult = widget.adultoMayor ?? _adulto;
      if (selectedAdult == null) {
        final adults = await _apiService.obtenerAdultosMayores();
        for (final adult in adults) {
          if (adult.activo) {
            selectedAdult = adult;
            break;
          }
        }
      }
      if (selectedAdult == null) {
        if (!mounted) return;

        setState(() {
          _adulto = null;
          _eventos = [];
          _cargando = false;
        });

        return;
      }

      final eventos = await _apiService.obtenerEventos(selectedAdult.idAdulto);

      if (!mounted) return;

      setState(() {
        _adulto = selectedAdult;
        _eventos = eventos;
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

  String _formatearFecha(DateTime? fecha) {
    if (fecha == null) {
      return 'Fecha no disponible';
    }

    final date = fecha.toLocal();

    const meses = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];

    return '${date.day} ${meses[date.month - 1]} ${date.year}';
  }

  String _formatearHora(DateTime? fecha) {
    if (fecha == null) {
      return '--:--';
    }

    final date = fecha.toLocal();

    final hora = date.hour.toString().padLeft(2, '0');
    final minuto = date.minute.toString().padLeft(2, '0');

    return '$hora:$minuto';
  }

  String _tituloEvento(Evento evento) {
    if (evento.titulo.isNotEmpty) {
      return evento.titulo;
    }

    switch (evento.tipoEvento) {
      case 'CAIDA_DETECTADA':
        return 'Caída detectada';

      case 'PULSO_ANOMALO':
        return 'Pulso anómalo';

      case 'ASISTENCIA_VOZ':
        return 'Asistencia de voz';

      case 'BATERIA_BAJA':
        return 'Batería baja';

      case 'DESCONEXION':
        return 'Desconexión';

      default:
        return 'Evento registrado';
    }
  }

  Color _colorEvento(Evento evento) {
    switch (evento.nivelPrioridad) {
      case 'CRITICA':
      case 'ALTA':
        return AppTheme.danger;

      case 'MEDIA':
        return Colors.orange;

      default:
        return AppTheme.primary;
    }
  }

  String _estadoEvento(String estado) {
    switch (estado) {
      case 'PENDIENTE':
        return 'Pendiente';

      case 'ATENDIDO':
        return 'Atendido';

      case 'FALSA_ALARMA':
        return 'Falsa alarma';

      case 'CERRADO':
        return 'Cerrado';

      default:
        return estado;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _cargarHistorial,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 32, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Historial de Eventos',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 4),

              Text(
                _adulto != null
                    ? 'Monitoreo de ${_adulto!.nombreCompleto}'
                    : 'Registro de actividad del dispositivo',
                style: const TextStyle(
                  color: AppTheme.secondaryText,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 20),

              if (_cargando)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(35),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_error != null) ...[
                _estadoMensaje(
                  icon: Icons.cloud_off_outlined,
                  titulo: 'No se pudo cargar el historial',
                  descripcion: 'Verifica la conexión con el servidor.',
                  boton: true,
                ),
                ..._construirEventosLocales(),
              ] else if (_adulto == null && _eventosLocales.isEmpty)
                _estadoMensaje(
                  icon: Icons.person_outline,
                  titulo: 'No hay adultos registrados',
                  descripcion: 'No se encontró un adulto mayor activo.',
                )
              else if (_eventos.isEmpty && _eventosLocales.isEmpty)
                _estadoMensaje(
                  icon: Icons.history,
                  titulo: 'Sin eventos registrados',
                  descripcion:
                      'Cuando ALMA detecte una actividad o emergencia, '
                      'aparecerá aquí.',
                )
              else ...[
                ..._construirEventosLocales(),
                ..._eventos.map((evento) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _TimelineEvent(
                      color: _colorEvento(evento),
                      title: _tituloEvento(evento),
                      time: _formatearHora(evento.fechaEvento),
                      date: _formatearFecha(evento.fechaEvento),
                      description: evento.descripcion?.isNotEmpty == true
                          ? evento.descripcion!
                          : 'Sin descripción disponible.',
                      status: _estadoEvento(evento.estadoAtencion),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _construirEventosLocales() {
    return _eventosLocales.map((evento) {
      final date = evento.fecha.toLocal();
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: _TimelineEvent(
          color: evento.tipo == 'DESCONEXION' ? Colors.orange : AppTheme.danger,
          title: evento.titulo,
          time: _formatearHora(date),
          date: _formatearFecha(date),
          description: evento.descripcion,
          status: 'Evento local de esta sesión',
        ),
      );
    }).toList();
  }

  Widget _estadoMensaje({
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
          Icon(icon, size: 38, color: AppTheme.secondaryText),

          const SizedBox(height: 14),

          Text(
            titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 8),

          Text(
            descripcion,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.secondaryText,
              fontSize: 12,
              height: 1.5,
            ),
          ),

          if (boton) ...[
            const SizedBox(height: 16),

            TextButton.icon(
              onPressed: _cargarHistorial,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ],
      ),
    );
  }
}

class _TimelineEvent extends StatelessWidget {
  const _TimelineEvent({
    required this.color,
    required this.title,
    required this.time,
    required this.date,
    required this.description,
    required this.status,
  });

  final Color color;
  final String title;
  final String time;
  final String date;
  final String description;
  final String status;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 30,
          child: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.25),
                    blurRadius: 5,
                  ),
                ],
              ),
            ),
          ),
        ),

        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            decoration: BoxDecoration(
              color: AppTheme.card,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    Text(
                      time,
                      style: const TextStyle(
                        color: AppTheme.secondaryText,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 5),

                Text(
                  date,
                  style: const TextStyle(
                    color: AppTheme.secondaryText,
                    fontSize: 10,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  description,
                  style: const TextStyle(
                    color: AppTheme.secondaryText,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),

                const SizedBox(height: 10),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
