import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app/screens/app_shell.dart';
import 'package:app/models/adulto_mayor.dart';
import 'package:app/models/evento.dart';
import 'package:app/services/api_service.dart';

class FakeApiService extends ApiService {
  @override
  Future<List<AdultoMayor>> obtenerAdultosMayores() async {
    return [
      AdultoMayor(
        idAdulto: 1,
        nombreCompleto: 'Roberto Vázquez Fernández',
        activo: true,
      ),
    ];
  }

  @override
  Future<List<Evento>> obtenerEventos(int idAdulto) async {
    return [];
  }
}

void main() {
  testWidgets('navega por las cuatro pantallas de ALMA', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: AppShell(apiService: FakeApiService())),
    );

    await tester.pumpAndSettle();

    // Pantalla principal
    expect(find.textContaining('Roberto'), findsWidgets);

    // Historial
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();

    expect(find.text('Historial de Eventos'), findsOneWidget);
    expect(find.text('Sin eventos registrados'), findsOneWidget);

    // Pantalla de alerta
    await tester.tap(find.text('Alerta'));
    await tester.pumpAndSettle();

    expect(find.text('Sin alertas activas'), findsOneWidget);

    // Regresar mediante el botón
    await tester.tap(find.byTooltip('Regresar'));
    await tester.pumpAndSettle();

    expect(find.text('Historial de Eventos'), findsOneWidget);

    // Volver a abrir alerta y regresar con el sistema
    await tester.tap(find.text('Alerta'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Historial de Eventos'), findsOneWidget);

    // Ajustes
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();

    expect(find.text('Sensibilidad de caída'), findsOneWidget);

    expect(find.text('Pulsera ALMA'), findsOneWidget);
    expect(find.text('Pendiente de vinculación'), findsOneWidget);
  });
}
