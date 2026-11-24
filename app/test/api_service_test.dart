import 'dart:convert';

import 'package:app/models/adulto_mayor.dart';
import 'package:app/services/api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'parses valid adult records from the existing PHP response envelope',
    () async {
      final service = ApiService(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id_adulto': 7,
                  'nombre_completo': 'Roberto Vázquez',
                  'activo': 1,
                },
              ],
            }),
            200,
          );
        }),
      );

      final adults = await service.obtenerAdultosMayores();

      expect(adults, hasLength(1));
      expect(adults.single, isA<AdultoMayor>());
      expect(adults.single.idAdulto, 7);
      expect(adults.single.activo, isTrue);
    },
  );

  test(
    'reports invalid server envelopes instead of returning empty data',
    () async {
      final service = ApiService(
        client: MockClient((_) async => http.Response('not-json', 200)),
      );

      expect(service.obtenerAdultosMayores(), throwsA(isA<ApiException>()));
    },
  );
}
