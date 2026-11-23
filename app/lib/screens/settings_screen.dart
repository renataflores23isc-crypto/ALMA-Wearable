import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double _sensitivity = 0.8;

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
              child: const Column(
                children: [
                  _ConnectionRow(
                    icon: Icons.wifi,
                    label: 'Wi-Fi',
                    status: 'Estado no disponible',
                  ),

                  Divider(height: 1, color: AppTheme.border),

                  _ConnectionRow(
                    icon: Icons.bluetooth,
                    label: 'Pulsera ALMA',
                    status: 'Pendiente de vinculación',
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
  });

  final IconData icon;
  final String label;
  final String status;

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

          const Icon(
            Icons.circle_outlined,
            color: AppTheme.secondaryText,
            size: 12,
          ),
        ],
      ),
    );
  }
}
