import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/adulto_mayor.dart';

class ApiService {
  // Dirección para el emulador Android.
  static const String baseUrl = 'http://localhost/ALMA-Wearable/backend/api';

  Future<List<AdultoMayor>> obtenerAdultosMayores() async {
    final url = Uri.parse('$baseUrl/adultos_mayores.php');

    final response = await http.get(url);

    if (response.statusCode != 200) {
      throw Exception('Error HTTP: ${response.statusCode}');
    }

    final Map<String, dynamic> resultado = jsonDecode(response.body);

    if (resultado['success'] != true) {
      throw Exception('No fue posible obtener los adultos mayores.');
    }

    final List datos = resultado['data'];

    return datos.map((elemento) => AdultoMayor.fromJson(elemento)).toList();
  }
}
