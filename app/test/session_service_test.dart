import 'dart:convert';

import 'package:app/services/api_service.dart';
import 'package:app/services/session_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemoryTokenStore implements SessionTokenStore {
  MemoryTokenStore([this.token]);

  String? token;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> writeToken(String value) async {
    token = value;
  }

  @override
  Future<void> deleteToken() async {
    token = null;
  }
}

Map<String, Object?> profileJson() => {
  'cuidador': {
    'id_cuidador': 17,
    'nombre_completo': 'Ana Cuidadora',
    'correo': 'ana@example.com',
    'telefono': '+525512345678',
  },
  'adulto_mayor': {
    'id_adulto': 23,
    'nombre_completo': 'María Flores',
    'fecha_nacimiento': '1946-02-11',
    'telefono': null,
    'activo': true,
  },
};

Map<String, Object?> authResponse() => {
  'success': true,
  'message': 'Perfil disponible.',
  'data': {
    'session_token': 'test-session-token-0123456789',
    'perfil': profileJson(),
  },
};

void main() {
  test(
    'registration stores its token and returns both linked profiles',
    () async {
      http.Request? capturedRequest;
      final service = SessionService(
        apiService: ApiService(
          client: MockClient((request) async {
            capturedRequest = request;
            return http.Response(jsonEncode(authResponse()), 201);
          }),
        ),
        tokenStore: MemoryTokenStore(),
      );
      final store = service.tokenStore as MemoryTokenStore;

      await service.registrar(
        nombreCuidador: 'Ana Cuidadora',
        telefonoCuidador: '+525512345678',
        correo: 'ana@example.com',
        password: 'clave-segura-123',
        nombreAdulto: 'María Flores',
        fechaNacimiento: '1946-02-11',
      );

      final body = jsonDecode(capturedRequest!.body) as Map<String, dynamic>;
      expect(capturedRequest!.url.queryParameters['action'], 'register');
      expect(capturedRequest!.headers['authorization'], isNull);
      expect(body['cuidador']['password'], 'clave-segura-123');
      expect(body['adulto_mayor']['nombre_completo'], 'María Flores');
      expect(store.token, 'test-session-token-0123456789');
      expect(service.perfil?.cuidador.idCuidador, 17);
      expect(service.perfil?.adultoMayor.idAdulto, 23);
    },
  );

  test(
    'login uses the same profile response and persists its session',
    () async {
      final store = MemoryTokenStore();
      final service = SessionService(
        apiService: ApiService(
          client: MockClient((request) async {
            expect(request.url.queryParameters['action'], 'login');
            return http.Response(jsonEncode(authResponse()), 200);
          }),
        ),
        tokenStore: store,
      );

      await service.iniciarSesion(
        correo: 'ana@example.com',
        password: 'clave-segura-123',
      );

      expect(store.token, 'test-session-token-0123456789');
      expect(service.perfil?.adultoMayor.nombreCompleto, 'María Flores');
    },
  );

  test(
    'restore fetches the authoritative profile using the saved token',
    () async {
      final store = MemoryTokenStore('saved-session-token-0123456789');
      final service = SessionService(
        apiService: ApiService(
          client: MockClient((request) async {
            expect(
              request.headers['authorization'],
              'Bearer saved-session-token-0123456789',
            );
            expect(request.url.queryParameters['action'], 'me');
            return http.Response(
              jsonEncode({
                'success': true,
                'message': 'Perfil consultado.',
                'data': profileJson(),
              }),
              200,
            );
          }),
        ),
        tokenStore: store,
      );

      await service.restore();

      expect(service.perfil?.adultoMayor.idAdulto, 23);
      expect(service.hasSavedSession, isTrue);
      expect(service.error, isNull);
    },
  );

  test(
    'connection failure is reported without fabricating a profile',
    () async {
      final service = SessionService(
        apiService: ApiService(
          client: MockClient((_) async {
            throw http.ClientException('offline');
          }),
        ),
        tokenStore: MemoryTokenStore(),
      );

      await expectLater(
        service.registrar(
          nombreCuidador: 'Ana Cuidadora',
          telefonoCuidador: '+525512345678',
          correo: 'ana@example.com',
          password: 'clave-segura-123',
          nombreAdulto: 'María Flores',
        ),
        throwsA(isA<ApiException>()),
      );

      expect(service.perfil, isNull);
      expect(service.error, contains('No se pudo conectar'));
    },
  );

  test(
    'invalid server response is rejected and leaves the session empty',
    () async {
      final store = MemoryTokenStore();
      final service = SessionService(
        apiService: ApiService(
          client: MockClient((_) async => http.Response('not-json', 201)),
        ),
        tokenStore: store,
      );

      await expectLater(
        service.registrar(
          nombreCuidador: 'Ana Cuidadora',
          telefonoCuidador: '+525512345678',
          correo: 'ana@example.com',
          password: 'clave-segura-123',
          nombreAdulto: 'María Flores',
        ),
        throwsA(isA<ApiException>()),
      );

      expect(service.perfil, isNull);
      expect(store.token, isNull);
    },
  );
}
