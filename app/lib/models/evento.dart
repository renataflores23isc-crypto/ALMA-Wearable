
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
    return Evento(
      idEvento: int.parse(json['id_evento'].toString()),
      tipoEvento: json['tipo_evento'] ?? 'OTRO',
      titulo: json['titulo'] ?? 'Evento',
      descripcion: json['descripcion']?.toString(),
      nivelPrioridad: json['nivel_prioridad'] ?? 'MEDIA',
      estadoAtencion: json['estado_atencion'] ?? 'PENDIENTE',
      fechaEvento: DateTime.parse(json['fecha_evento'].toString()),
      fechaAtencion: json['fecha_atencion'] == null
          ? null
          : DateTime.parse(json['fecha_atencion'].toString()),
    );
  }
}
