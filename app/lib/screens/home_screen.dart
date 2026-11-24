import 'dart:async';

import 'package:flutter/material.dart';

import '../models/adulto_mayor.dart';
import '../services/alma_ai_service.dart';
import '../services/api_service.dart';
import '../services/ble_service.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.apiService,
    this.aiService,
    this.bleService,
    this.adultoMayor,
  });

  final ApiService? apiService;
  final AlmaAiService? aiService;
  final BleService? bleService;
  final AdultoMayor? adultoMayor;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final BleService _bleService;
  late final AlmaAiService _aiService;
  late final ApiService _apiService;
  late final bool _ownsBleService;
  late final bool _ownsAiService;

  AdultoMayor? _adultoActivo;
  bool _cargandoPerfil = true;
  String? _errorPerfil;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _apiService = widget.apiService ?? ApiService();
    _ownsBleService = widget.bleService == null;
    _bleService = widget.bleService ?? BleService();
    _ownsAiService = widget.aiService == null;
    _aiService = widget.aiService ?? AlmaAiService();

    _bleService.addListener(_onStateChanged);
    _aiService.addListener(_onStateChanged);
    _bleService.onEmergencyDetected = _aiService.manejarEmergenciaWearable;

    _adultoActivo = widget.adultoMayor;
    _cargandoPerfil = widget.adultoMayor == null;
    _aiService.actualizarNombreAdultoMayor(widget.adultoMayor?.nombreCompleto);
    if (widget.adultoMayor == null) {
      _cargarAdultoDesdeApi();
    }
    _aiService.inicializar();
    if (!_bleService.isConnected && !_bleService.isScanning) {
      _bleService.iniciarEscaneo();
    }
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.adultoMayor != widget.adultoMayor) {
      _adultoActivo = widget.adultoMayor;
      _cargandoPerfil = false;
      _errorPerfil = null;
      _aiService.actualizarNombreAdultoMayor(
        widget.adultoMayor?.nombreCompleto,
      );
    }
  }

  Future<void> _cargarAdultoDesdeApi() async {
    try {
      final adultos = await _apiService.obtenerAdultosMayores();
      if (!mounted) return;

      final activos = adultos.where((adulto) => adulto.activo).toList();
      final selected = activos.isEmpty ? null : activos.first;
      _aiService.actualizarNombreAdultoMayor(selected?.nombreCompleto);
      setState(() {
        _adultoActivo = selected;
        _cargandoPerfil = false;
        _errorPerfil = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _adultoActivo = null;
        _cargandoPerfil = false;
        _errorPerfil = error.toString();
      });
    }
  }

  int? _calcularEdad(String? fechaNacimiento) {
    if (fechaNacimiento == null || fechaNacimiento.isEmpty) return null;
    final fecha = DateTime.tryParse(fechaNacimiento);
    if (fecha == null) return null;
    final hoy = DateTime.now();
    var edad = hoy.year - fecha.year;
    if (hoy.month < fecha.month ||
        (hoy.month == fecha.month && hoy.day < fecha.day)) {
      edad--;
    }
    return edad >= 0 ? edad : null;
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_aiService.detenerEscucha());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bleService.removeListener(_onStateChanged);
    _aiService.removeListener(_onStateChanged);
    if (_ownsBleService) _bleService.dispose();
    if (_ownsAiService) _aiService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(child: _buildInicioTab());
  }

  Widget _buildInicioTab() {
    final data = _bleService.currentData;
    final tieneLectura = _bleService.hasFreshData;
    final enAlerta = (tieneLectura && data.esAlerta) || _aiService.alertaActiva;
    final nombreMostrar = _adultoActivo?.nombreCompleto ?? 'Adulto mayor';
    final edad = _calcularEdad(_adultoActivo?.fechaNacimiento);
    final estadoDispositivo = !_bleService.isConnected
        ? (_bleService.isScanning
              ? 'Buscando ALMA-Wearable por Bluetooth...'
              : 'Pulsera desconectada — toca Bluetooth para buscarla')
        : (_bleService.hasFreshData
              ? (enAlerta
                    ? 'Atención: posible actividad inusual detectada'
                    : 'Pulsera vinculada — sin actividad inusual')
              : _bleService.hasReceivedData
              ? 'Pulsera conectada — lecturas no recientes'
              : 'Pulsera conectada — esperando la primera lectura');
    final estadoSeguridad = enAlerta
        ? (_aiService.estadoAlerta.isNotEmpty
              ? _aiService.estadoAlerta
              : data.estado)
        : !_bleService.isConnected
        ? 'Sin conexión'
        : !_bleService.hasFreshData
        ? 'Sin lecturas'
        : 'Seguro';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Image.asset(
                    'assets/alma_logo.png',
                    width: 36,
                    height: 24,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'ALMA',
                    style: TextStyle(
                      color: Color(0xFFFF7185),
                      fontSize: 23,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              IconButton(
                onPressed: _bleService.isConnected
                    ? _bleService.desconectar
                    : _bleService.iniciarEscaneo,
                icon: Icon(
                  _bleService.isConnected
                      ? Icons.bluetooth_connected
                      : (_bleService.isScanning
                            ? Icons.bluetooth_searching
                            : Icons.bluetooth_disabled),
                  color: _bleService.isConnected
                      ? AppTheme.success
                      : AppTheme.primary,
                ),
                tooltip: _bleService.isConnected
                    ? 'Desconectar pulsera'
                    : 'Buscar ALMA-Wearable',
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: enAlerta ? AppTheme.danger : AppTheme.border,
                width: enAlerta ? 1.5 : 1,
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 22,
                      backgroundColor: AppTheme.secondaryText,
                      child: Icon(Icons.person, color: Colors.white, size: 27),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nombreMostrar,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _adultoActivo == null
                                ? (_cargandoPerfil
                                      ? 'Cargando perfil...'
                                      : 'Perfil no disponible')
                                : edad == null
                                ? 'Edad no disponible'
                                : '$edad años',
                            style: const TextStyle(
                              color: AppTheme.secondaryText,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: enAlerta
                            ? AppTheme.danger.withValues(alpha: 0.2)
                            : AppTheme.background,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        estadoSeguridad,
                        style: TextStyle(
                          color: enAlerta
                              ? AppTheme.danger
                              : AppTheme.secondaryText,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(color: AppTheme.border),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      _bleService.isConnected
                          ? Icons.verified_user_outlined
                          : Icons.bluetooth_searching,
                      color: _bleService.isConnected
                          ? AppTheme.success
                          : Colors.orange,
                      size: 17,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        estadoDispositivo,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                if (_bleService.estadoServicio != null) ...[
                  const SizedBox(height: 8),
                  _inlineStatus(_bleService.estadoServicio!),
                ],
                if (_errorPerfil != null) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _cargarAdultoDesdeApi,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar carga del perfil'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'ASISTENTE DE VOZ ALMA',
            style: TextStyle(
              color: AppTheme.secondaryText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _aiService.isListening
                    ? const Color(0xFFFF7185)
                    : AppTheme.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.record_voice_over,
                      color: Color(0xFFFF7185),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _aiService.isListening
                            ? 'Escuchando a $nombreMostrar...'
                            : (_aiService.isSpeaking
                                  ? 'ALMA está hablando...'
                                  : 'Acompañante Inteligente'),
                        style: const TextStyle(
                          color: Color(0xFFFF7185),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _aiService.mensajeAlma,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
                if (_aiService.ultimaTranscripcion.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Dijiste: "${_aiService.ultimaTranscripcion}"',
                    style: const TextStyle(
                      color: AppTheme.secondaryText,
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                if (_aiService.estadoServicio.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _inlineStatus(_aiService.estadoServicio),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: _aiService.alternarEscucha,
                    icon: Icon(_aiService.isListening ? Icons.stop : Icons.mic),
                    label: Text(
                      _aiService.isListening
                          ? 'Detener Micrófono'
                          : 'Hablar con ALMA',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _aiService.isListening
                          ? AppTheme.danger
                          : const Color(0xFFFF7185),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'ESTADO EN TIEMPO REAL',
            style: TextStyle(
              color: AppTheme.secondaryText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _statusCard(
                  title: 'Pulso cardíaco',
                  icon: Icons.favorite,
                  iconColor: const Color(0xFFFF7185),
                  value: tieneLectura ? '${data.bpm} BPM' : '-- BPM',
                  description: tieneLectura
                      ? 'Audio amb: ${data.audio} | Z: '
                            '${data.accZ.toStringAsFixed(1)} m/s²'
                      : 'Esperando una lectura real',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: _aiService.abrirMapa,
                  child: _statusCard(
                    title: 'Ubicación GPS',
                    icon: Icons.location_on_outlined,
                    iconColor: Colors.orange,
                    value: _aiService.ubicacionActualTexto,
                    description: 'Toca para obtener y abrir el mapa',
                    location: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () => _aiService.enviarAlertaWhatsApp(
                'Alerta manual desde ALMA'
                '${tieneLectura ? ' (Pulso: ${data.bpm} BPM)' : ''}',
              ),
              icon: const Icon(Icons.sos),
              label: const Text(
                'Enviar alerta al cuidador',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
          ),
          if (_aiService.estadoServicio.isNotEmpty) ...[
            const SizedBox(height: 10),
            _inlineStatus(_aiService.estadoServicio),
          ],
        ],
      ),
    );
  }

  Widget _inlineStatus(String message) {
    return Text(
      message,
      style: const TextStyle(
        color: AppTheme.secondaryText,
        fontSize: 11,
        height: 1.4,
      ),
    );
  }

  Widget _statusCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required String value,
    required String description,
    bool location = false,
  }) {
    return Container(
      height: 153,
      padding: const EdgeInsets.all(14),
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
                    color: AppTheme.secondaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(icon, color: iconColor, size: 19),
            ],
          ),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: location ? 14 : 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppTheme.secondaryText, fontSize: 10),
          ),
          if (location) ...[
            const Spacer(),
            const Text(
              'Ver mapa',
              style: TextStyle(color: AppTheme.primary, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}
