import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../models/sensor_data.dart';
import '../models/adulto_mayor.dart';
import '../services/ble_service.dart';
import '../services/alma_ai_service.dart';
import '../services/api_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final BleService _bleService = BleService();
  final AlmaAiService _aiService = AlmaAiService();
  late final ApiService _apiService;

  AdultoMayor? _adultoActivo;
  int _selectedIndex = 0;

  late final TextEditingController _apiKeyController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? ApiService();

    _apiKeyController = TextEditingController(text: _aiService.geminiApiKey);
    _phoneController = TextEditingController(text: _aiService.telefonoCuidador);

    _bleService.addListener(_onStateChanged);
    _aiService.addListener(_onStateChanged);

    // Conectar detección automática de emergencia del wearable con la IA
    _bleService.onEmergencyDetected = (SensorData data) {
      _aiService.manejarEmergenciaWearable(data);
    };

    _cargarAdultoDesdeApi();
    _aiService.inicializar();
    _bleService.iniciarEscaneo();
  }

  Future<void> _cargarAdultoDesdeApi() async {
    try {
      final adultos = await _apiService.obtenerAdultosMayores();
      if (adultos.isNotEmpty && mounted) {
        final seleccionado = adultos.firstWhere(
          (elemento) => elemento.activo,
          orElse: () => adultos.first,
        );
        setState(() {
          _adultoActivo = seleccionado;
          _aiService.nombreAdultoMayor = seleccionado.nombreCompleto;
        });
      }
    } catch (_) {
      // Si el servidor MariaDB local está apagado durante pruebas de campo,
      // mantiene los datos predeterminados de Don Roberto sin bloquear la app.
    }
  }

  int _calcularEdad(String? fechaNacimiento) {
    if (fechaNacimiento == null || fechaNacimiento.isEmpty) return 82;
    try {
      final fecha = DateTime.parse(fechaNacimiento);
      final hoy = DateTime.now();
      int edad = hoy.year - fecha.year;
      if (hoy.month < fecha.month ||
          (hoy.month == fecha.month && hoy.day < fecha.day)) {
        edad--;
      }
      return edad;
    } catch (_) {
      return 82;
    }
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _bleService.removeListener(_onStateChanged);
    _aiService.removeListener(_onStateChanged);
    _bleService.dispose();
    _apiKeyController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _buildCurrentTab(),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppTheme.card,
          border: Border(
            top: BorderSide(color: AppTheme.border),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                _navItem(Icons.home_outlined, 'Inicio', 0),
                _navItem(Icons.access_time, 'Historial', 1),
                _navItem(Icons.warning_amber_rounded, 'Alerta', 2),
                _navItem(Icons.settings_outlined, 'Ajustes', 3),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentTab() {
    switch (_selectedIndex) {
      case 0:
        return _buildInicioTab();
      case 1:
        return _buildHistorialTab();
      case 2:
        return _buildAlertaTab();
      case 3:
        return _buildAjustesTab();
      default:
        return _buildInicioTab();
    }
  }

  // ===========================================================================
  // PESTAÑA 1: INICIO (UI + DATOS MARIADB + TELEMETRÍA BLE + VOZ GEMINI IA)
  // ===========================================================================
  Widget _buildInicioTab() {
    final data = _bleService.currentData;
    final bool enAlerta = data.esAlerta || _aiService.alertaActiva;

    final nombreMostrar = _adultoActivo?.nombreCompleto ?? 'Don Roberto';
    final edadMostrar = _adultoActivo != null
        ? _calcularEdad(_adultoActivo!.fechaNacimiento)
        : 82;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ENCABEZADO: LOGOTIPO ALMA + BOTÓN ESCANEO BLE
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Image.asset(
                    'assets/alma_logo.png',
                    width: 36,
                    height: 24,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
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

          // TARJETA DE PERFIL Y ESTADO DE SEGURIDAD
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
                      child: Icon(
                        Icons.person,
                        color: Colors.white,
                        size: 27,
                      ),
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
                            '$edadMostrar años • En Casa',
                            style: const TextStyle(
                              color: AppTheme.secondaryText,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // BADGE ESTADO DE SEGURIDAD DINÁMICO
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: enAlerta
                            ? AppTheme.danger.withValues(alpha: 0.2)
                            : const Color(0xFF064E45),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        enAlerta ? '● ${data.estado}' : '● Seguro',
                        style: TextStyle(
                          color: enAlerta ? AppTheme.danger : AppTheme.success,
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

                // ESTADO DE LA PULSERA EN TIEMPO REAL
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
                        _bleService.isConnected
                            ? (enAlerta
                                ? '¡Atención! Actividad inusual detectada'
                                : 'Pulsera vinculada — Sin actividad inusual')
                            : (_bleService.isScanning
                                ? 'Buscando ALMA-Wearable por Bluetooth...'
                                : 'Pulsera desconectada — Toca el ícono BT arriba'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ASISTENTE CONVERSACIONAL ALMA (VOZ + GEMINI IA)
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
                    Text(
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
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: _aiService.alternarEscucha,
                    icon: Icon(
                      _aiService.isListening ? Icons.stop : Icons.mic,
                    ),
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

          // TÍTULO ESTADO BIOMÉTRICO Y UBICACIÓN
          const Text(
            'ESTADO EN TIEMPO REAL',
            style: TextStyle(
              color: AppTheme.secondaryText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 14),

          // TARJETAS DE PULSO CARDÍACO (BPM) Y UBICACIÓN GPS
          Row(
            children: [
              Expanded(
                child: _statusCard(
                  title: 'Pulso Cardíaco',
                  icon: Icons.favorite,
                  iconColor: const Color(0xFFFF7185),
                  value: _bleService.isConnected ? '${data.bpm} BPM' : '-- BPM',
                  description: _bleService.isConnected
                      ? 'Audio amb: ${data.audio} | Z: ${data.accZ.toStringAsFixed(1)}'
                      : 'Esperando lectura',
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
                    description: 'Toca para abrir mapa',
                    location: true,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // BOTÓN LLAMAR / ALERTA AL CUIDADOR
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () => _aiService.enviarAlertaWhatsApp(
                'Alerta manual enviada desde la app ALMA (Pulso: ${data.bpm} BPM)',
              ),
              icon: const Icon(Icons.sos),
              label: const Text(
                'Enviar Alerta Urgente al Cuidador',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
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
        ],
      ),
    );
  }

  // ===========================================================================
  // PESTAÑA 2: HISTORIAL DE EVENTOS
  // ===========================================================================
  Widget _buildHistorialTab() {
    final eventos = _bleService.historial;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Historial de Monitoreo',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Registros recientes de la pulsera ALMA-Wearable',
            style: TextStyle(color: AppTheme.secondaryText, fontSize: 12),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: ListView.separated(
              itemCount: eventos.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final ev = eventos[index];
                final esCritico = ev.tipo != 'NORMAL';
                final hora =
                    '${ev.fecha.hour.toString().padLeft(2, '0')}:${ev.fecha.minute.toString().padLeft(2, '0')}';

                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: esCritico ? AppTheme.danger : AppTheme.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        esCritico
                            ? Icons.warning_amber_rounded
                            : Icons.check_circle_outline,
                        color: esCritico ? AppTheme.danger : AppTheme.success,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ev.titulo,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              ev.descripcion,
                              style: const TextStyle(
                                color: AppTheme.secondaryText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        hora,
                        style: const TextStyle(
                          color: AppTheme.secondaryText,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // PESTAÑA 3: CENTRO DE ALERTAS Y EMERGENCIA
  // ===========================================================================
  Widget _buildAlertaTab() {
    final data = _bleService.currentData;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Centro de Emergencias',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              children: [
                Icon(
                  data.esAlerta
                      ? Icons.notification_important
                      : Icons.shield_outlined,
                  size: 54,
                  color: data.esAlerta ? AppTheme.danger : AppTheme.success,
                ),
                const SizedBox(height: 12),
                Text(
                  data.esAlerta
                      ? '¡ALERTA ACTIVA: ${data.estado}!'
                      : 'Sin emergencias activas',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Aceleración actual: X:${data.accX}  Y:${data.accY}  Z:${data.accZ}\n'
                  'Pulso: ${data.bpm} BPM  |  Nivel Audio: ${data.audio}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.secondaryText,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () => _aiService.enviarAlertaWhatsApp(
                      'Botón de Pánico presionado por el usuario',
                    ),
                    icon: const Icon(Icons.message),
                    label: const Text('Enviar WhatsApp con GPS'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.danger,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _aiService.llamarCuidador,
                    icon: const Icon(Icons.phone),
                    label: const Text('Llamar por Teléfono al Cuidador'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: AppTheme.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // PESTAÑA 4: AJUSTES (API KEY GEMINI + TELÉFONO DEL CUIDADOR)
  // ===========================================================================
  Widget _buildAjustesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ajustes del Sistema',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Configura la inteligencia artificial y el contacto de emergencia',
            style: TextStyle(color: AppTheme.secondaryText, fontSize: 12),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Gemini API Key (Google AI Studio)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _apiKeyController,
                  decoration: InputDecoration(
                    hintText: 'AIzaSy...',
                    filled: true,
                    fillColor: AppTheme.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'WhatsApp del Cuidador (Código país + 10 dígitos)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: '528710000000',
                    filled: true,
                    fillColor: AppTheme.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      _aiService.actualizarConfiguracion(
                        nuevaApiKey: _apiKeyController.text,
                        nuevoTelefono: _phoneController.text,
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Configuración guardada correctamente'),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Guardar Cambios',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // COMPONENTE DE NAVEGACIÓN INFERIOR
  Widget _navItem(IconData icon, String label, int index) {
    final bool selected = _selectedIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _selectedIndex = index),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: selected ? AppTheme.primary : AppTheme.secondaryText,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: selected ? AppTheme.primary : AppTheme.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // COMPONENTE DE TARJETAS DE ESTADO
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
            style: const TextStyle(
              color: AppTheme.secondaryText,
              fontSize: 10,
            ),
          ),
          if (location) ...[
            const SizedBox(height: 8),
            const Text(
              'Ver Mapa',
              style: TextStyle(
                color: AppTheme.primary,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}