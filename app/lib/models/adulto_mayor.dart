class AdultoMayor {
  final int idAdulto;
  final String nombreCompleto;
  final String? fechaNacimiento;
  final String? telefono;
  final String? direccion;
  final String? contactoEmergencia;
  final String? telefonoEmergencia;
  final String? observaciones;
  final bool activo;

  AdultoMayor({
    required this.idAdulto,
    required this.nombreCompleto,
    this.fechaNacimiento,
    this.telefono,
    this.direccion,
    this.contactoEmergencia,
    this.telefonoEmergencia,
    this.observaciones,
    required this.activo,
  });

  factory AdultoMayor.fromJson(Map<String, dynamic> json) {
    final id = int.tryParse(json['id_adulto']?.toString() ?? '');
    final nombre = json['nombre_completo'];
    if (id == null || nombre is! String || nombre.trim().isEmpty) {
      throw const FormatException('El perfil del adulto mayor es inválido.');
    }

    final activoValue = json['activo'];
    final activo =
        activoValue == true ||
        activoValue == 1 ||
        activoValue?.toString() == '1' ||
        activoValue?.toString().toLowerCase() == 'true';

    return AdultoMayor(
      idAdulto: id,
      nombreCompleto: nombre.trim(),
      fechaNacimiento: json['fecha_nacimiento']?.toString(),
      telefono: json['telefono']?.toString(),
      direccion: json['direccion']?.toString(),
      contactoEmergencia: json['contacto_emergencia']?.toString(),
      telefonoEmergencia: json['telefono_emergencia']?.toString(),
      observaciones: json['observaciones']?.toString(),
      activo: activo,
    );
  }
}
