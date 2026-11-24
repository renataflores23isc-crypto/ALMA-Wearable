import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/adulto_mayor.dart';
import '../models/evento.dart';
import '../models/perfil_cuidador.dart';

class ApiService {
  static const String baseUrl = String.fromEnvironment(
    'ALMA_API_BASE_URL',
    defaultValue: 'http://localhost/ALMA-Wearable/backend/api',
  );
  static const Duration _requestTimeout = Duration(seconds: 10);

  final http.Client _client;
  String? _authToken;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  void setAuthToken(String? token) {
    _authToken = token;
  }

  Future<PerfilCuidador> obtenerMiPerfil() async {
    final response = await _get(
      Uri.parse('$baseUrl/adultos_mayores.php?action=me'),
    );
    final result = _decodeResponse(response);
    final profile = result['data'];
    if (profile is! Map) {
      throw const ApiException('El servidor devolvió un perfil inválido.');
    }
    return PerfilCuidador.fromJson(Map<String, dynamic>.from(profile));
  }

  Future<ResultadoAutenticacion> registrarCuidadorYAdulto({
    required String nombreCuidador,
    required String telefonoCuidador,
    required String correo,
    required String password,
    required String nombreAdulto,
    String? fechaNacimiento,
    String? telefonoAdulto,
  }) async {
    final response = await _sendJson(
      'POST',
      Uri.parse('$baseUrl/adultos_mayores.php?action=register'),
      {
        'cuidador': {
          'nombre_completo': nombreCuidador,
          'telefono': telefonoCuidador,
          'correo': correo,
          'password': password,
        },
        'adulto_mayor': {
          'nombre_completo': nombreAdulto,
          'fecha_nacimiento': fechaNacimiento,
          'telefono': telefonoAdulto,
        },
      },
      authenticated: false,
    );
    return _authResult(response);
  }

  Future<ResultadoAutenticacion> iniciarSesion({
    required String correo,
    required String password,
  }) async {
    final response = await _sendJson(
      'POST',
      Uri.parse('$baseUrl/adultos_mayores.php?action=login'),
      {'correo': correo, 'password': password},
      authenticated: false,
    );
    return _authResult(response);
  }

  Future<PerfilCuidador> actualizarPerfil(PerfilCuidador profile) async {
    final response = await _sendJson(
      'PUT',
      Uri.parse('$baseUrl/adultos_mayores.php'),
      {
        'cuidador': {
          'nombre_completo': profile.cuidador.nombreCompleto,
          'correo': profile.cuidador.correo,
          'telefono': profile.cuidador.telefono,
        },
        'adulto_mayor': {
          'id_adulto': profile.adultoMayor.idAdulto,
          'nombre_completo': profile.adultoMayor.nombreCompleto,
          'fecha_nacimiento': profile.adultoMayor.fechaNacimiento,
          'telefono': profile.adultoMayor.telefono,
        },
      },
    );
    final result = _decodeResponse(response);
    final updatedProfile = result['data'];
    if (updatedProfile is! Map) {
      throw const ApiException('El servidor devolvió un perfil inválido.');
    }
    return PerfilCuidador.fromJson(Map<String, dynamic>.from(updatedProfile));
  }

  Future<void> cerrarSesion() async {
    final response = await _sendJson(
      'POST',
      Uri.parse('$baseUrl/adultos_mayores.php?action=logout'),
      const {},
    );
    _decodeResponse(response);
  }

  Future<List<AdultoMayor>> obtenerAdultosMayores() async {
    final response = await _get(Uri.parse('$baseUrl/adultos_mayores.php'));
    final data = _arrayData(response);
    return data.map((item) => AdultoMayor.fromJson(_objectData(item))).toList();
  }

  Future<List<Evento>> obtenerEventos(int idAdulto) async {
    if (idAdulto <= 0) {
      throw const FormatException('El ID del adulto mayor no es válido.');
    }

    final response = await _get(
      Uri.parse('$baseUrl/eventos.php')
          .replace(queryParameters: {'id_adulto': idAdulto.toString()}),
    );
    final data = _arrayData(response);
    return data.map((item) => Evento.fromJson(_objectData(item))).toList();
  }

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
    final response = await _sendJson(
      'PUT',
      Uri.parse('$baseUrl/adultos_mayores.php'),
      {
        'id_adulto': idAdulto,
        'nombre_completo': nombreCompleto,
        'fecha_nacimiento': fechaNacimiento,
        'telefono': telefono,
        'direccion': direccion,
        'contacto_emergencia': contactoEmergencia,
        'telefono_emergencia': telefonoEmergencia,
        'observaciones': observaciones,
      },
    );
    _decodeResponse(response);
  }

  Future<void> desactivarAdultoMayor(int idAdulto) async {
    final response = await _sendJson(
      'PATCH',
      Uri.parse('$baseUrl/adultos_mayores.php'),
      {'id_adulto': idAdulto},
    );
    _decodeResponse(response);
  }

  Future<http.Response> _get(Uri url) async {
    try {
      final response = await _client
          .get(url, headers: _headers(authenticated: true))
          .timeout(_requestTimeout);
      _decodeResponse(response);
      return response;
    } on TimeoutException {
      throw const ApiException('El servidor tardó demasiado en responder.');
    } on http.ClientException catch (error) {
      debugPrint('ALMA API request failed (${error.runtimeType}).');
      throw const ApiException(
        'No se pudo conectar con el servidor. Verifica la red y la dirección API.',
      );
    }
  }

  Future<http.Response> _sendJson(
    String method,
    Uri url,
    Map<String, Object?> body, {
    bool authenticated = true,
  }) async {
    try {
      final encodedBody = jsonEncode(body);
      final response = switch (method) {
        'POST' =>
          await _client
              .post(
                url,
                headers: _headers(authenticated: authenticated),
                body: encodedBody,
              )
              .timeout(_requestTimeout),
        'PUT' =>
          await _client
              .put(
                url,
                headers: _headers(authenticated: authenticated),
                body: encodedBody,
              )
              .timeout(_requestTimeout),
        'PATCH' =>
          await _client
              .patch(
                url,
                headers: _headers(authenticated: authenticated),
                body: encodedBody,
              )
              .timeout(_requestTimeout),
        _ => throw ArgumentError.value(method, 'method'),
      };
      _decodeResponse(response);
      return response;
    } on TimeoutException {
      throw const ApiException('El servidor tardó demasiado en responder.');
    } on http.ClientException catch (error) {
      debugPrint('ALMA API request failed (${error.runtimeType}).');
      throw const ApiException(
        'No se pudo conectar con el servidor. Verifica la red y la dirección API.',
      );
    }
  }

  List<dynamic> _arrayData(http.Response response) {
    final result = _decodeResponse(response);
    final data = result['data'];
    if (data is! List) {
      throw const ApiException(
        'El servidor devolvió datos con formato inválido.',
      );
    }
    return data;
  }

  Map<String, dynamic> _objectData(Object? value) {
    if (value is! Map) {
      throw const ApiException('El servidor devolvió un registro inválido.');
    }
    return Map<String, dynamic>.from(value);
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const ApiException('El servidor devolvió una respuesta inválida.');
    }

    if (decoded is! Map) {
      throw const ApiException('El servidor devolvió una respuesta inválida.');
    }
    final result = Map<String, dynamic>.from(decoded);
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        result['success'] != true) {
      final message = result['message'];
      throw ApiException(
        message is String && message.isNotEmpty
            ? message
            : 'Error HTTP ${response.statusCode} al comunicarse con el servidor.',
        statusCode: response.statusCode,
      );
    }
    return result;
  }

  Map<String, String> _headers({required bool authenticated}) {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authenticated && _authToken != null) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    return headers;
  }

  ResultadoAutenticacion _authResult(http.Response response) {
    final result = _decodeResponse(response);
    final data = result['data'];
    if (data is! Map) {
      throw const ApiException(
        'El servidor devolvió una respuesta de registro inválida.',
      );
    }
    return ResultadoAutenticacion.fromJson(Map<String, dynamic>.from(data));
  }
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}
