import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/status_card.dart';
import '../models/adulto_mayor.dart';
import '../services/api_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.apiService});

  final ApiService? apiService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ApiService _apiService;
  late Future<List<AdultoMayor>> _adultosFuture;

  @override
  void initState() {
    super.initState();

    _apiService = widget.apiService ?? ApiService();

    _cargarAdultos();
  }

  void _cargarAdultos() {
    _adultosFuture = _apiService.obtenerAdultosMayores();
  }

  void _reintentar() {
    setState(() {
      _cargarAdultos();
    });
  }

  int _calcularEdad(String? fechaNacimiento) {
    if (fechaNacimiento == null || fechaNacimiento.isEmpty) {
      return 0;
    }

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
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<AdultoMayor>>(
      future: _adultosFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SafeArea(
            child: Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            ),
          );
        }

        if (snapshot.hasError) {
          return _construirMensaje(
            icono: Icons.cloud_off_outlined,
            titulo: 'No se pudo conectar con ALMA',
            mensaje: 'Verifica tu conexión y vuelve a intentarlo.',
            boton: true,
          );
        }

        final adultos = snapshot.data ?? [];

        if (adultos.isEmpty) {
          return _construirMensaje(
            icono: Icons.person_search_outlined,
            titulo: 'No hay adultos mayores registrados',
            mensaje: 'Registra un adulto mayor para visualizar su información.',
            boton: false,
          );
        }

        // Seleccionamos el primer adulto activo.
        // Si ninguno está activo, mostramos el primero registrado.
        final adulto = adultos.firstWhere(
          (elemento) => elemento.activo,
          orElse: () => adultos.first,
        );

        return _construirInicio(adulto);
      },
    );
  }

  Widget _construirMensaje({
    required IconData icono,
    required String titulo,
    required String mensaje,
    required bool boton,
  }) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icono, size: 55, color: AppTheme.secondaryText),
              const SizedBox(height: 18),
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                mensaje,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.secondaryText,
                  fontSize: 13,
                ),
              ),
              if (boton) ...[
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  onPressed: _reintentar,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirInicio(AdultoMayor adulto) {
    final edad = _calcularEdad(adulto.fechaNacimiento);

    final direccion = adulto.direccion?.isNotEmpty == true
        ? adulto.direccion!
        : 'Sin dirección registrada';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 34, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 46,
              height: 22,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 2,
                    top: 0,
                    child: Image.asset(
                      'assets/alma_logo.png',
                      width: 44,
                      height: 28,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Información del adulto mayor desde MariaDB.
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppTheme.border),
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
                              adulto.nombreCompleto,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              edad > 0
                                  ? '$edad años • En Casa'
                                  : 'Edad no disponible • En Casa',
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
                  Divider(color: AppTheme.border),
                  const SizedBox(height: 10),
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
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            const Text(
              'ESTADO',
              style: TextStyle(
                color: AppTheme.secondaryText,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 16),

            Row(
              children: [
                const Expanded(
                  child: StatusCard(
                    title: 'Batería Pulsera',
                    icon: Icons.battery_charging_full,
                    iconColor: AppTheme.success,
                    value: '85%',
                    description: 'Dispositivo conectado',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StatusCard(
                    title: 'Ubicación',
                    icon: Icons.location_on_outlined,
                    iconColor: Colors.orange,
                    value: direccion,
                    description: 'Dirección registrada',
                    showMapLink: true,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.call),
                label: const Text(
                  'Llamar a la Pulsera',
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
          ],
        ),
      ),
    );
  }
}
