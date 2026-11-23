import '../models/evento.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/adulto_mayor.dart';

class ApiService {
  // Dirección para ejecutar Flutter Web en la misma computadora que XAMPP.
  static const String baseUrl = 'http://localhost/ALMA-Wearable/backend/api';

  // CONSULTAR TODOS LOS ADULTOS MAYORES
  Future<List<AdultoMayor>> obtenerAdultosMayores() async {
    final url = Uri.parse('$baseUrl/adultos_mayores.php');

    final response = await http.get(url);

    final resultado = _procesarRespuesta(response);

    final List datos = resultado['data'];

    return datos.map((elemento) => AdultoMayor.fromJson(elemento)).toList();
  }

  Future<List<Evento>> obtenerEventos(int idAdulto) async {
    final url = Uri.parse('$baseUrl/eventos.php?id_adulto=$idAdulto');

    final response = await http.get(url);

    final resultado = _procesarRespuesta(response);

    final List datos = resultado['data'];

    return datos.map((elemento) => Evento.fromJson(elemento)).toList();
  }

  // REGISTRAR ADULTO MAYOR
  Future<void> registrarAdultoMayor({
    required String nombreCompleto,
    String? fechaNacimiento,
    String? telefono,
    String? direccion,
    String? contactoEmergencia,
    String? telefonoEmergencia,
    String? observaciones,
  }) async {
    final url = Uri.parse('$baseUrl/adultos_mayores.php');

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'nombre_completo': nombreCompleto,
        'fecha_nacimiento': fechaNacimiento,
        'telefono': telefono,
        'direccion': direccion,
        'contacto_emergencia': contactoEmergencia,
        'telefono_emergencia': telefonoEmergencia,
        'observaciones': observaciones,
      }),
    );

    _procesarRespuesta(response);
  }

  // ACTUALIZAR ADULTO MAYOR
  Future<void> actualizarAdultoMayor({
    required int idAdulto,
    required String nombreCompleto,
    String? fechaNacimiento,
    String? telefono,
    String? direccion,
    String? contactoEmergencia,
    String? telefonoEmergencia,
    String? observaciones,
  }) async {
    final url = Uri.parse('$baseUrl/adultos_mayores.php');

    final response = await http.put(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'id_adulto': idAdulto,
        'nombre_completo': nombreCompleto,
        'fecha_nacimiento': fechaNacimiento,
        'telefono': telefono,
        'direccion': direccion,
        'contacto_emergencia': contactoEmergencia,
        'telefono_emergencia': telefonoEmergencia,
        'observaciones': observaciones,
      }),
    );

    _procesarRespuesta(response);
  }

  // DESACTIVAR ADULTO MAYOR
  Future<void> desactivarAdultoMayor(int idAdulto) async {
    final url = Uri.parse('$baseUrl/adultos_mayores.php');

    final response = await http.patch(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'id_adulto': idAdulto}),
    );

    _procesarRespuesta(response);
  }

  // PROCESAR RESPUESTAS DE PHP
  Map<String, dynamic> _procesarRespuesta(http.Response response) {
    final Map<String, dynamic> resultado = jsonDecode(response.body);

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        resultado['success'] != true) {
      throw Exception(
        resultado['message'] ?? 'Error al comunicarse con el servidor.',
      );
    }

    return resultado;
  }
}
