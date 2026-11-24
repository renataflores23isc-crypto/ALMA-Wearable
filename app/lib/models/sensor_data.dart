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
      final separator = part.indexOf(':');
      if (separator <= 0 || separator != part.lastIndexOf(':')) {
        throw const FormatException('Formato de trama BLE inválido.');
      }

      final key = part.substring(0, separator).trim();
      final value = part.substring(separator + 1).trim();
      if (key.isEmpty || value.isEmpty || map.containsKey(key)) {
        throw const FormatException('Campo BLE vacío o duplicado.');
      }
      map[key] = value;
    }

    const requiredFields = {
      'BPM',
      'ACC_X',
      'ACC_Y',
      'ACC_Z',
      'AUDIO',
      'ESTADO',
    };
    if (map.length != requiredFields.length ||
        !map.keys.toSet().containsAll(requiredFields)) {
      throw const FormatException('La trama BLE no contiene todos los campos.');
    }

    final bpm = int.tryParse(map['BPM']!);
    final accX = double.tryParse(map['ACC_X']!);
    final accY = double.tryParse(map['ACC_Y']!);
    final accZ = double.tryParse(map['ACC_Z']!);
    final audio = int.tryParse(map['AUDIO']!);
    final estado = map['ESTADO']!;
    if (bpm == null ||
        bpm < 0 ||
        bpm > 220 ||
        accX == null ||
        !accX.isFinite ||
        accX.abs() > 40 ||
        accY == null ||
        !accY.isFinite ||
        accY.abs() > 40 ||
        accZ == null ||
        !accZ.isFinite ||
        accZ.abs() > 40 ||
        audio == null ||
        audio < 0 ||
        audio > 65535 ||
        !const {'NORMAL', 'ALERTA_CAIDA', 'PULSO_ANOMALO'}.contains(estado)) {
      throw const FormatException('La trama BLE contiene valores inválidos.');
    }

    return SensorData(
      bpm: bpm,
      accX: accX,
      accY: accY,
      accZ: accZ,
      audio: audio,
      estado: estado,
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
