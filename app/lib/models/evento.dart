class Evento {
  final int idEvento;
  final String tipoEvento;
  final String titulo;
  final String? descripcion;
  final String nivelPrioridad;
  final String estadoAtencion;
  final DateTime fechaEvento;
  final DateTime? fechaAtencion;

  Evento({
    required this.idEvento,
    required this.tipoEvento,
    required this.titulo,
    this.descripcion,
    required this.nivelPrioridad,
    required this.estadoAtencion,
    required this.fechaEvento,
    this.fechaAtencion,
  });

  factory Evento.fromJson(Map<String, dynamic> json) {
    final id = int.tryParse(json['id_evento']?.toString() ?? '');
    final tipo = json['tipo_evento'];
    final fecha = DateTime.tryParse(json['fecha_evento']?.toString() ?? '');
    if (id == null || tipo is! String || tipo.isEmpty || fecha == null) {
      throw const FormatException('El evento recibido no es válido.');
    }

    final fechaAtencionJson = json['fecha_atencion'];
    final fechaAtencion = fechaAtencionJson == null
        ? null
        : DateTime.tryParse(fechaAtencionJson.toString());
    if (fechaAtencionJson != null && fechaAtencion == null) {
      throw const FormatException(
        'La fecha de atención del evento es inválida.',
      );
    }

    return Evento(
      idEvento: id,
      tipoEvento: tipo,
      titulo: json['titulo'] is String && (json['titulo'] as String).isNotEmpty
          ? json['titulo'] as String
          : 'Evento',
      descripcion: json['descripcion']?.toString(),
      nivelPrioridad: json['nivel_prioridad']?.toString() ?? 'MEDIA',
      estadoAtencion: json['estado_atencion']?.toString() ?? 'PENDIENTE',
      fechaEvento: fecha,
      fechaAtencion: fechaAtencion,
    );
  }
}
