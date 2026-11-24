import 'package:flutter/material.dart';

import '../models/adulto_mayor.dart';
import '../models/perfil_cuidador.dart';
import '../services/alma_ai_service.dart';
import '../services/ble_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.aiService,
    this.bleService,
    this.profile,
    this.onUpdateProfile,
    this.onSignOut,
  });

  final AlmaAiService? aiService;
  final BleService? bleService;
  final PerfilCuidador? profile;
  final Future<void> Function(PerfilCuidador profile)? onUpdateProfile;
  final Future<void> Function()? onSignOut;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double _sensitivity = 0.8;
  late final AlmaAiService _aiService;
  late final BleService? _bleService;
  late final bool _ownsAiService;
  late final TextEditingController _phoneController;
  late final TextEditingController _caregiverNameController;
  late final TextEditingController _emailController;
  late final TextEditingController _adultNameController;
  late final TextEditingController _adultPhoneController;
  late final TextEditingController _birthDateController;
  bool _savingProfile = false;

  @override
  void initState() {
    super.initState();
    _ownsAiService = widget.aiService == null;
    _aiService = widget.aiService ?? AlmaAiService();
    _bleService = widget.bleService;
    _phoneController = TextEditingController(
      text: widget.profile?.cuidador.telefono ?? _aiService.telefonoCuidador,
    );
    _caregiverNameController = TextEditingController(
      text: widget.profile?.cuidador.nombreCompleto ?? '',
    );
    _emailController = TextEditingController(
      text: widget.profile?.cuidador.correo ?? '',
    );
    _adultNameController = TextEditingController(
      text: widget.profile?.adultoMayor.nombreCompleto ?? '',
    );
    _adultPhoneController = TextEditingController(
      text: widget.profile?.adultoMayor.telefono ?? '',
    );
    _birthDateController = TextEditingController(
      text: widget.profile?.adultoMayor.fechaNacimiento ?? '',
    );
    _aiService.addListener(_onStateChanged);
    _bleService?.addListener(_onStateChanged);
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile && !_savingProfile) {
      _loadProfileFields();
    }
  }

  void _loadProfileFields() {
    final profile = widget.profile;
    if (profile == null) return;
    _caregiverNameController.text = profile.cuidador.nombreCompleto;
    _emailController.text = profile.cuidador.correo;
    _phoneController.text = profile.cuidador.telefono;
    _adultNameController.text = profile.adultoMayor.nombreCompleto;
    _adultPhoneController.text = profile.adultoMayor.telefono ?? '';
    _birthDateController.text = profile.adultoMayor.fechaNacimiento ?? '';
  }

  Future<void> _guardarPerfil() async {
    final current = widget.profile;
    final update = widget.onUpdateProfile;
    if (current == null || update == null) return;
    if (_caregiverNameController.text.trim().isEmpty ||
        _adultNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'El nombre del cuidador y del adulto mayor es obligatorio.',
          ),
        ),
      );
      return;
    }
    final date = _birthDateController.text.trim();
    if (date.isNotEmpty && !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Usa el formato de fecha AAAA-MM-DD.')),
      );
      return;
    }

    setState(() {
      _savingProfile = true;
    });
    try {
      await update(
        PerfilCuidador(
          cuidador: Cuidador(
            idCuidador: current.cuidador.idCuidador,
            nombreCompleto: _caregiverNameController.text.trim(),
            correo: _emailController.text.trim(),
            telefono: _phoneController.text.trim(),
          ),
          adultoMayor: AdultoMayor(
            idAdulto: current.adultoMayor.idAdulto,
            nombreCompleto: _adultNameController.text.trim(),
            fechaNacimiento: date.isEmpty ? null : date,
            telefono: _adultPhoneController.text.trim().isEmpty
                ? null
                : _adultPhoneController.text.trim(),
            activo: current.adultoMayor.activo,
          ),
        ),
      );
      _aiService.actualizarConfiguracion(nuevoTelefono: _phoneController.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perfil actualizado correctamente.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException ? error.message : 'No se pudo actualizar el perfil. Revisa la conexión y los datos.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _savingProfile = false;
        });
      }
    }
  }

  Future<void> _cerrarSesion() async {
    final signOut = widget.onSignOut;
    if (signOut == null) return;
    try {
      await signOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo cerrar la sesión.')),
        );
      }
    }
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _aiService.removeListener(_onStateChanged);
    _bleService?.removeListener(_onStateChanged);
    _phoneController.dispose();
    _caregiverNameController.dispose();
    _emailController.dispose();
    _adultNameController.dispose();
    _adultPhoneController.dispose();
    _birthDateController.dispose();
    if (_ownsAiService) _aiService.dispose();
    super.dispose();
  }

  String get _sensitivityLabel {
    if (_sensitivity >= 0.67) return 'Alta';
    if (_sensitivity >= 0.34) return 'Media';
    return 'Baja';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(
              child: Icon(
                Icons.shield_outlined,
                color: Color(0xFFFF7185),
                size: 19,
              ),
            ),

            const SizedBox(height: 24),

            const Text(
              'Ajustes',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 4),

            const Text(
              'Dispositivo y configuraciones del sistema',
              style: TextStyle(color: AppTheme.secondaryText, fontSize: 13),
            ),

            if (widget.profile != null) ...[
              const SizedBox(height: 18),
              const _SectionLabel('PERFIL REGISTRADO'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.card,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _profileField(
                      controller: _caregiverNameController,
                      label: 'Nombre del cuidador',
                      capitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 12),
                    _profileField(
                      controller: _emailController,
                      label: 'Correo electrónico',
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 12),
                    _profileField(
                      controller: _phoneController,
                      label: 'Teléfono del cuidador',
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 16),
                    const Divider(color: AppTheme.border),
                    const SizedBox(height: 12),
                    _profileField(
                      controller: _adultNameController,
                      label: 'Nombre del adulto mayor',
                      capitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 12),
                    _profileField(
                      controller: _birthDateController,
                      label: 'Fecha de nacimiento (AAAA-MM-DD)',
                      hint: 'Opcional',
                    ),
                    const SizedBox(height: 12),
                    _profileField(
                      controller: _adultPhoneController,
                      label: 'Teléfono de contacto',
                      hint: 'Opcional',
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _savingProfile ? null : _guardarPerfil,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: _savingProfile
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Guardar cambios del perfil'),
                      ),
                    ),
                    if (widget.onSignOut != null) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _cerrarSesion,
                        icon: const Icon(Icons.logout),
                        label: const Text('Cerrar sesión'),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            const SizedBox(height: 18),

            const _SectionLabel('ASISTENTE Y CONTACTO DE EMERGENCIA'),

            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.card,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Estado de Gemini',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _aiService.estadoGemini,
                    style: const TextStyle(
                      color: AppTheme.secondaryText,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Teléfono del cuidador (código de país)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      hintText: '+521234567890',
                      filled: true,
                      fillColor: AppTheme.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        try {
                          _aiService.actualizarConfiguracion(
                            nuevoTelefono: _phoneController.text,
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Teléfono guardado mientras la app esté abierta.',
                              ),
                            ),
                          );
                        } on FormatException catch (error) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(error.message)),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Guardar teléfono'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'La clave de Gemini se recibe al ejecutar la app y no se '
                    'guarda en este dispositivo.',
                    style: TextStyle(
                      color: AppTheme.secondaryText,
                      fontSize: 10,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            const _SectionLabel('SENSIBILIDAD DE DETECCIÓN'),

            const SizedBox(height: 8),

            Container(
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
                      const Expanded(
                        child: Text(
                          'Sensibilidad de caída',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),

                      Text(
                        _sensitivityLabel,
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),

                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 6,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 8,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 14,
                      ),
                      activeTrackColor: AppTheme.primary,
                      inactiveTrackColor: AppTheme.border,
                      thumbColor: Colors.white,
                      overlayColor: AppTheme.primary.withValues(alpha: 0.15),
                    ),
                    child: Slider(
                      value: _sensitivity,
                      onChanged: (value) {
                        setState(() {
                          _sensitivity = value;
                        });
                      },
                    ),
                  ),

                  const Text(
                    'La configuración se aplicará al dispositivo '
                    'cuando se complete la integración con la pulsera.',
                    style: TextStyle(
                      color: AppTheme.secondaryText,
                      fontSize: 10,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            const _SectionLabel('CONEXIÓN DEL DISPOSITIVO'),

            const SizedBox(height: 8),

            Container(
              decoration: BoxDecoration(
                color: AppTheme.card,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: AppTheme.border),
              ),
              child: Column(
                children: [
                  const _ConnectionRow(
                    icon: Icons.wifi,
                    label: 'Wi-Fi',
                    status: 'Estado no disponible',
                  ),

                  const Divider(height: 1, color: AppTheme.border),

                  _ConnectionRow(
                    icon: Icons.bluetooth,
                    label: 'Pulsera ALMA',
                    status: _bleService == null
                        ? 'Estado no disponible'
                        : _bleService.isConnected
                        ? (_bleService.hasReceivedData
                              ? (_bleService.hasFreshData
                                    ? 'Conectada y recibiendo datos'
                                    : 'Lecturas interrumpidas')
                              : 'Conectada, esperando datos')
                        : _bleService.isScanning
                        ? 'Buscando dispositivo'
                        : 'Desconectada',
                    connected: _bleService?.isConnected ?? false,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _profileField({
  required TextEditingController controller,
  required String label,
  String? hint,
  TextInputType? keyboardType,
  TextCapitalization capitalization = TextCapitalization.none,
}) {
  return TextField(
    controller: controller,
    keyboardType: keyboardType,
    textCapitalization: capitalization,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: AppTheme.background,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: AppTheme.secondaryText,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _ConnectionRow extends StatelessWidget {
  const _ConnectionRow({
    required this.icon,
    required this.label,
    required this.status,
    this.connected = false,
  });

  final IconData icon;
  final String label;
  final String status;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.secondaryText, size: 18),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  status,
                  style: const TextStyle(
                    color: AppTheme.secondaryText,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),

          Icon(
            connected ? Icons.check_circle : Icons.circle_outlined,
            color: connected ? AppTheme.success : AppTheme.secondaryText,
            size: 12,
          ),
        ],
      ),
    );
  }
}
