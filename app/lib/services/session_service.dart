import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/perfil_cuidador.dart';
import 'api_service.dart';

abstract interface class SessionTokenStore {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> deleteToken();
}

class SecureSessionTokenStore implements SessionTokenStore {
  static const String _tokenKey = 'alma_session_token';
  final FlutterSecureStorage _storage;

  SecureSessionTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<String?> readToken() => _storage.read(key: _tokenKey);

  @override
  Future<void> writeToken(String token) =>
      _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> deleteToken() => _storage.delete(key: _tokenKey);
}

class SessionService extends ChangeNotifier {
  final ApiService apiService;
  final SessionTokenStore tokenStore;

  SessionService({ApiService? apiService, SessionTokenStore? tokenStore})
    : apiService = apiService ?? ApiService(),
      tokenStore = tokenStore ?? SecureSessionTokenStore();

  PerfilCuidador? perfil;
  bool isLoading = true;
  bool hasSavedSession = false;
  String? error;

  Future<void> restore() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final token = await tokenStore.readToken();
      hasSavedSession = token != null && token.isNotEmpty;
      if (token == null || token.isEmpty) {
        apiService.setAuthToken(null);
        perfil = null;
        return;
      }

      apiService.setAuthToken(token);
      perfil = await apiService.obtenerMiPerfil();
    } on ApiException catch (exception) {
      if (exception.statusCode == 401) {
        await tokenStore.deleteToken();
        apiService.setAuthToken(null);
        perfil = null;
        hasSavedSession = false;
      } else {
        error = exception.message;
      }
    } catch (exception) {
      hasSavedSession = true;
      error =
          'No se pudo recuperar el perfil. Revisa tu conexión e inténtalo '
          'de nuevo.';
      debugPrint('ALMA session restore failed (${exception.runtimeType}).');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> registrar({
    required String nombreCuidador,
    required String telefonoCuidador,
    required String correo,
    required String password,
    required String nombreAdulto,
    String? fechaNacimiento,
    String? telefonoAdulto,
  }) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final auth = await apiService.registrarCuidadorYAdulto(
        nombreCuidador: nombreCuidador,
        telefonoCuidador: telefonoCuidador,
        correo: correo,
        password: password,
        nombreAdulto: nombreAdulto,
        fechaNacimiento: fechaNacimiento,
        telefonoAdulto: telefonoAdulto,
      );
      await _saveAuthentication(auth);
    } catch (exception) {
      _recordFailure(exception);
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> iniciarSesion({
    required String correo,
    required String password,
  }) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final auth = await apiService.iniciarSesion(
        correo: correo,
        password: password,
      );
      await _saveAuthentication(auth);
    } catch (exception) {
      _recordFailure(exception);
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> actualizarPerfil(PerfilCuidador updatedProfile) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      perfil = await apiService.actualizarPerfil(updatedProfile);
    } catch (exception) {
      _recordFailure(exception);
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> cerrarSesion() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      try {
        await apiService.cerrarSesion();
      } catch (exception) {
        debugPrint(
          'ALMA server session close failed (${exception.runtimeType}).',
        );
      }
      await tokenStore.deleteToken();
      apiService.setAuthToken(null);
      perfil = null;
      hasSavedSession = false;
    } catch (exception) {
      error = 'No se pudo cerrar la sesión de forma segura.';
      debugPrint('ALMA session cleanup failed (${exception.runtimeType}).');
      rethrow;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _saveAuthentication(ResultadoAutenticacion auth) async {
    await tokenStore.writeToken(auth.token);
    apiService.setAuthToken(auth.token);
    perfil = auth.perfil;
    hasSavedSession = true;
    error = null;
  }

  void _recordFailure(Object exception) {
    if (exception is ApiException) {
      error = exception.message;
    } else if (exception is FormatException) {
      error = 'El servidor devolvió datos que no se pudieron validar.';
    } else {
      error = 'No se pudo completar la operación. Revisa tu conexión.';
      debugPrint('ALMA account operation failed (${exception.runtimeType}).');
    }
  }
}
