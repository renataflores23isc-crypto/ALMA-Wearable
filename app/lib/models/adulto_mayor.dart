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
    return AdultoMayor(
      idAdulto: int.parse(json['id_adulto'].toString()),
      nombreCompleto: json['nombre_completo'] ?? '',
      fechaNacimiento: json['fecha_nacimiento']?.toString(),
      telefono: json['telefono']?.toString(),
      direccion: json['direccion']?.toString(),
      contactoEmergencia: json['contacto_emergencia']?.toString(),
      telefonoEmergencia: json['telefono_emergencia']?.toString(),
      observaciones: json['observaciones']?.toString(),
      activo: json['activo'].toString() == '1',
    );
  }
}
