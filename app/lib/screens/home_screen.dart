
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // CONTENIDO PRINCIPAL
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              // LOGOTIPO ALMA
              const Text(
                'ALMA',
                style: TextStyle(
                  color: Color(0xFFFF7185),
                  fontSize: 23,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const SizedBox(height: 25),

              // TARJETA DE PERFIL
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: AppTheme.border,
                  ),
                ),
                child: Column(
                  children: [

                    // INFORMACIÓN DEL ADULTO MAYOR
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

                        const Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Don Roberto',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                '82 años • En Casa',
                                style: TextStyle(
                                  color: AppTheme.secondaryText,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // ESTADO DE SEGURIDAD
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF064E45),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            '● Seguro',
                            style: TextStyle(
                              color: AppTheme.success,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    Divider(
                      color: AppTheme.border,
                    ),

                    const SizedBox(height: 10),

                    // ESTADO DE LA PULSERA
                    const Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          color: AppTheme.success,
                          size: 17,
                        ),

                        SizedBox(width: 9),

                        Expanded(
                          child: Text(
                            'Pulsera vinculada — Sin actividad inusual',
                            style: TextStyle(
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // TÍTULO ESTADO
              const Text(
                'ESTADO',
                style: TextStyle(
                  color: AppTheme.secondaryText,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 16),

              // TARJETAS DE BATERÍA Y UBICACIÓN
              Row(
                children: [

                  Expanded(
                    child: _statusCard(
                      title: 'Batería Pulsera',
                      icon: Icons.battery_charging_full,
                      iconColor: AppTheme.success,
                      value: '85%',
                      description: 'Dispositivo conectado',
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: _statusCard(
                      title: 'Ubicación',
                      icon: Icons.location_on_outlined,
                      iconColor: Colors.orange,
                      value: 'Calle Principal 240',
                      description: 'Último reporte hace 1m',
                      location: true,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // BOTÓN LLAMAR A LA PULSERA
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.call),
                  label: const Text(
                    'Llamar a la Pulsera',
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
        ),
      ),

      // BARRA INFERIOR DE NAVEGACIÓN
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppTheme.card,
          border: Border(
            top: BorderSide(
              color: AppTheme.border,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 9,
            ),
            child: Row(
              children: [
                _navItem(
                  Icons.home_outlined,
                  'Inicio',
                  true,
                ),

                _navItem(
                  Icons.access_time,
                  'Historial',
                  false,
                ),

                _navItem(
                  Icons.warning_amber_rounded,
                  'Alerta',
                  false,
                ),

                _navItem(
                  Icons.settings_outlined,
                  'Ajustes',
                  false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // COMPONENTE DE NAVEGACIÓN
  Widget _navItem(
    IconData icon,
    String label,
    bool selected,
  ) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 22,
            color: selected
                ? AppTheme.primary
                : AppTheme.secondaryText,
          ),

          const SizedBox(height: 4),

          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: selected
                  ? AppTheme.primary
                  : AppTheme.secondaryText,
            ),
          ),
        ],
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
        border: Border.all(
          color: AppTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // TÍTULO E ICONO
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

              Icon(
                icon,
                color: iconColor,
                size: 19,
              ),
            ],
          ),

          const Spacer(),

          // VALOR PRINCIPAL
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

          // DESCRIPCIÓN
          Text(
            description,
            style: const TextStyle(
              color: AppTheme.secondaryText,
              fontSize: 10,
            ),
          ),

          // OPCIÓN VER MAPA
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
