import 'adulto_mayor.dart';

class Cuidador {
  final int idCuidador;
  final String nombreCompleto;
  final String correo;
  final String telefono;

  const Cuidador({
    required this.idCuidador,
    required this.nombreCompleto,
    required this.correo,
    required this.telefono,
  });

  factory Cuidador.fromJson(Map<String, dynamic> json) {
    final id = int.tryParse(json['id_cuidador']?.toString() ?? '');
    final nombre = json['nombre_completo'];
    final correo = json['correo'];
    if (id == null ||
        nombre is! String ||
        nombre.trim().isEmpty ||
        correo is! String ||
        correo.trim().isEmpty) {
      throw const FormatException('El perfil del cuidador no es válido.');
    }

    return Cuidador(
      idCuidador: id,
      nombreCompleto: nombre.trim(),
      correo: correo.trim(),
      telefono: json['telefono']?.toString() ?? '',
    );
  }
}

class PerfilCuidador {
  final Cuidador cuidador;
  final AdultoMayor adultoMayor;

  const PerfilCuidador({required this.cuidador, required this.adultoMayor});

  factory PerfilCuidador.fromJson(Map<String, dynamic> json) {
    final caregiverJson = json['cuidador'];
    final adultJson = json['adulto_mayor'];
    if (caregiverJson is! Map || adultJson is! Map) {
      throw const FormatException('La respuesta de perfil no es válida.');
    }

    return PerfilCuidador(
      cuidador: Cuidador.fromJson(Map<String, dynamic>.from(caregiverJson)),
      adultoMayor: AdultoMayor.fromJson(Map<String, dynamic>.from(adultJson)),
    );
  }
}

class ResultadoAutenticacion {
  final String token;
  final PerfilCuidador perfil;

  const ResultadoAutenticacion({required this.token, required this.perfil});

  factory ResultadoAutenticacion.fromJson(Map<String, dynamic> json) {
    final token = json['session_token'];
    final profileJson = json['perfil'];
    if (token is! String || token.isEmpty || profileJson is! Map) {
      throw const FormatException(
        'La respuesta de autenticación no contiene una sesión válida.',
      );
    }

    return ResultadoAutenticacion(
      token: token,
      perfil: PerfilCuidador.fromJson(Map<String, dynamic>.from(profileJson)),
    );
  }
}
