class SensorData {
  final int bpm;
  final double accX;
  final double accY;
  final double accZ;
  final int audio;
  final String estado;
  final DateTime timestamp;

  SensorData({
    required this.bpm,
    required this.accX,
    required this.accY,
    required this.accZ,
    required this.audio,
    required this.estado,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  factory SensorData.initial() {
    return SensorData(
      bpm: 0,
      accX: 0.0,
      accY: 0.0,
      accZ: 9.8,
      audio: 0,
      estado: 'DESCONECTADO',
    );
  }

  /// Parsea la trama: BPM:72|ACC_X:0.2|ACC_Y:0.5|ACC_Z:9.8|AUDIO:1200|ESTADO:NORMAL
  factory SensorData.fromBlePayload(String raw) {
    final Map<String, String> map = {};
    for (final part in raw.split('|')) {
      final kv = part.split(':');
      if (kv.length == 2) {
        map[kv[0].trim()] = kv[1].trim();
      }
    }

    return SensorData(
      bpm: int.tryParse(map['BPM'] ?? '0') ?? 0,
      accX: double.tryParse(map['ACC_X'] ?? '0.0') ?? 0.0,
      accY: double.tryParse(map['ACC_Y'] ?? '0.0') ?? 0.0,
      accZ: double.tryParse(map['ACC_Z'] ?? '9.8') ?? 9.8,
      audio: int.tryParse(map['AUDIO'] ?? '0') ?? 0,
      estado: map['ESTADO'] ?? 'NORMAL',
    );
  }

  bool get esAlerta => estado == 'ALERTA_CAIDA' || estado == 'PULSO_ANOMALO';
}

class EventoRegistro {
  final String titulo;
  final String descripcion;
  final String tipo; // 'NORMAL', 'ALERTA_CAIDA', 'PULSO_ANOMALO', 'IA'
  final DateTime fecha;

  EventoRegistro({
    required this.titulo,
    required this.descripcion,
    required this.tipo,
    DateTime? fecha,
  }) : fecha = fecha ?? DateTime.now();
}