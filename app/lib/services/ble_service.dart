import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../models/sensor_data.dart';

class BleService extends ChangeNotifier {
  static const String deviceName = 'ALMA-Wearable';
  static const String serviceUuid = '4fae8f08-0001-42e9-a1b6-661714488330';
  static const String characteristicUuid = 'beb5483e-36e1-4688-b7f5-ea07361b26a8';

  BluetoothDevice? _device;
  StreamSubscription? _scanSub;
  StreamSubscription? _valueSub;
  StreamSubscription? _stateSub;

  bool isScanning = false;
  bool isConnected = false;
  SensorData currentData = SensorData.initial();

  final List<EventoRegistro> historial = [
    EventoRegistro(
      titulo: 'Sistema ALMA iniciado',
      descripcion: 'Listo para vincular con la pulsera inteligente',
      tipo: 'NORMAL',
    ),
  ];

  void Function(SensorData data)? onEmergencyDetected;
  DateTime? _ultimaAlertaRegistrada;

  Future<void> iniciarEscaneo() async {
    if (isScanning || isConnected) return;

    isScanning = true;
    notifyListeners();

    try {
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 15),
        withNames: [deviceName],
      );

      _scanSub?.cancel();
      _scanSub = FlutterBluePlus.scanResults.listen((results) async {
        for (final r in results) {
          if (r.device.platformName == deviceName ||
              r.advertisementData.advName == deviceName) {
            await FlutterBluePlus.stopScan();
            isScanning = false;
            notifyListeners();
            await _conectarDispositivo(r.device);
            break;
          }
        }
      });

      Future.delayed(const Duration(seconds: 15), () {
        if (isScanning) {
          isScanning = false;
          notifyListeners();
        }
      });
    } catch (e) {
      isScanning = false;
      notifyListeners();
    }
  }

  Future<void> _conectarDispositivo(BluetoothDevice device) async {
    try {
      _device = device;
      await device.connect(autoConnect: false);
      isConnected = true;

      historial.insert(
        0,
        EventoRegistro(
          titulo: 'Pulsera vinculada',
          descripcion: 'Conexión BLE establecida con ALMA-Wearable',
          tipo: 'NORMAL',
        ),
      );
      notifyListeners();

      _stateSub?.cancel();
      _stateSub = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          isConnected = false;
          currentData = SensorData.initial();
          historial.insert(
            0,
            EventoRegistro(
              titulo: 'Pulsera desconectada',
              descripcion: 'Se perdió la conexión Bluetooth con el dispositivo',
              tipo: 'PULSO_ANOMALO',
            ),
          );
          notifyListeners();
        }
      });

      final services = await device.discoverServices();
      for (final service in services) {
        if (service.uuid.toString().toLowerCase() == serviceUuid) {
          for (final char in service.characteristics) {
            if (char.uuid.toString().toLowerCase() == characteristicUuid) {
              await char.setNotifyValue(true);
              _valueSub?.cancel();
              _valueSub = char.lastValueStream.listen((bytes) {
                if (bytes.isEmpty) return;
                final raw = utf8.decode(bytes);
                _procesarTrama(raw);
              });
            }
          }
        }
      }
    } catch (e) {
      isConnected = false;
      notifyListeners();
    }
  }

  void _procesarTrama(String raw) {
    final parsed = SensorData.fromBlePayload(raw);
    currentData = parsed;

    if (parsed.esAlerta) {
      final ahora = DateTime.now();
      final debeRegistrar = _ultimaAlertaRegistrada == null ||
          ahora.difference(_ultimaAlertaRegistrada!).inSeconds >= 10;

      if (debeRegistrar) {
        _ultimaAlertaRegistrada = ahora;
        final esCaida = parsed.estado == 'ALERTA_CAIDA';
        historial.insert(
          0,
          EventoRegistro(
            titulo: esCaida ? '¡Posible caída detectada!' : 'Pulso cardíaco anómalo',
            descripcion: esCaida
                ? 'Impacto fuerte registrado en acelerómetro (${parsed.accZ.toStringAsFixed(1)} m/s²)'
                : 'Frecuencia cardíaca fuera de rango: ${parsed.bpm} BPM',
            tipo: parsed.estado,
          ),
        );
        onEmergencyDetected?.call(parsed);
      }
    }

    notifyListeners();
  }

  Future<void> desconectar() async {
    await _valueSub?.cancel();
    await _stateSub?.cancel();
    await _device?.disconnect();
    isConnected = false;
    currentData = SensorData.initial();
    notifyListeners();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    _valueSub?.cancel();
    _stateSub?.cancel();
    _device?.disconnect();
    super.dispose();
  }
}