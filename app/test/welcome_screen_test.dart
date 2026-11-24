import 'package:app/screens/welcome_screen.dart';
import 'package:app/services/api_service.dart';
import 'package:app/services/session_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

class _MemoryTokenStore implements SessionTokenStore {
  @override
  Future<String?> readToken() async => null;

  @override
  Future<void> writeToken(String token) async {}

  @override
  Future<void> deleteToken() async {}
}

void main() {
  testWidgets(
    'registration form validates required caregiver and adult fields',
    (tester) async {
      final service = SessionService(
        apiService: ApiService(
          client: MockClient((_) async => fail('No request expected')),
        ),
        tokenStore: _MemoryTokenStore(),
      );
      await tester.pumpWidget(
        MaterialApp(home: WelcomeScreen(sessionService: service)),
      );

      final submit = find.text('Crear cuenta');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.text('Escribe el nombre del cuidador.'), findsOneWidget);
      expect(find.text('Escribe el teléfono del cuidador.'), findsOneWidget);
      expect(
        find.text('El correo es obligatorio para la cuenta.'),
        findsOneWidget,
      );
      expect(find.text('Escribe el nombre del adulto mayor.'), findsOneWidget);
    },
  );

  testWidgets('registration form rejects an invalid caregiver phone locally', (
    tester,
  ) async {
    final service = SessionService(
      apiService: ApiService(
        client: MockClient((_) async => fail('No request expected')),
      ),
      tokenStore: _MemoryTokenStore(),
    );
    await tester.pumpWidget(
      MaterialApp(home: WelcomeScreen(sessionService: service)),
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'Ana Cuidadora');
    await tester.enterText(find.byType(TextFormField).at(1), '123');
    await tester.enterText(find.byType(TextFormField).at(2), 'ana@example.com');
    await tester.enterText(
      find.byType(TextFormField).at(3),
      'clave-segura-123',
    );
    await tester.enterText(find.byType(TextFormField).at(4), 'María Flores');

    final submit = find.text('Crear cuenta');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(
      find.text('Escribe un teléfono válido con código de país.'),
      findsOneWidget,
    );
  });
}
