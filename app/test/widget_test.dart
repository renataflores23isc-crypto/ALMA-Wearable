import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app/main.dart';

void main() {
  testWidgets('navega por las cuatro pantallas de ALMA', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AlmaApp());

    expect(find.text('Don Roberto'), findsOneWidget);

    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(find.text('Historial de Eventos'), findsOneWidget);

    await tester.tap(find.text('Alerta'));
    await tester.pumpAndSettle();
    expect(find.text('ALMA: Posible caída\ndetectada'), findsOneWidget);
    expect(find.text('Inicio'), findsNothing);
    await tester.tap(find.byTooltip('Regresar'));
    await tester.pumpAndSettle();
    expect(find.text('Historial de Eventos'), findsOneWidget);

    await tester.tap(find.text('Alerta'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Historial de Eventos'), findsOneWidget);

    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    expect(find.text('Sensibilidad de caída'), findsOneWidget);
    expect(find.text('Bluetooth: Pulsera ALMA linked'), findsOneWidget);
  });
}
