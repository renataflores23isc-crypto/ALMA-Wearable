import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../models/sensor_data.dart';

class BleService extends ChangeNotifier {
  static const String deviceName = 'ALMA-Wearable';
  static const String serviceUuid = '4fae8f08-0001-42e9-a1b6-661714488330';
  static const String characteristicUuid =
      'beb5483e-36e1-4688-b7f5-ea07361b26a8';
  static const Duration _scanDuration = Duration(seconds: 15);

  BluetoothDevice? _device;
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<List<int>>? _valueSub;
  StreamSubscription<BluetoothConnectionState>? _stateSub;
  Timer? _scanTimer;
  Timer? _staleTimer;
  DateTime? _ultimaAlertaRegistrada;
  bool _disposed = false;

  bool isScanning = false;
  bool isConnected = false;
  bool hasReceivedData = false;
  String? estadoServicio;
  SensorData currentData = SensorData.initial();

  final List<EventoRegistro> historial = [
    EventoRegistro(
      titulo: 'Sistema ALMA iniciado',
      descripcion: 'Listo para vincular con la pulsera inteligente',
      tipo: 'NORMAL',
    ),
  ];

  void Function(SensorData data)? onEmergencyDetected;

  bool get hasFreshData =>
      isConnected &&
      hasReceivedData &&
      DateTime.now().difference(currentData.timestamp) <=
          const Duration(seconds: 3);

  Future<void> iniciarEscaneo() async {
    if (_disposed || isScanning || isConnected) return;

    isScanning = true;
    estadoServicio = null;
    notifyListeners();

    try {
      final adapterState = await FlutterBluePlus.adapterState.first.timeout(
        const Duration(seconds: 5),
      );
      if (adapterState != BluetoothAdapterState.on) {
        isScanning = false;
        estadoServicio = 'Activa Bluetooth para buscar la pulsera.';
        notifyListeners();
        return;
      }

      await _scanSub?.cancel();
      _scanSub = FlutterBluePlus.onScanResults.listen(
        (results) {
          for (final result in results) {
            if (result.device.platformName == deviceName ||
                result.advertisementData.advName == deviceName) {
              unawaited(_seleccionarDispositivo(result.device));
              break;
            }
          }
        },
        onError: (Object error) {
          if (_disposed) return;
          isScanning = false;
          _scanSub?.cancel();
          _scanSub = null;
          estadoServicio = 'No se pudo escanear dispositivos Bluetooth.';
          debugPrint('ALMA BLE scan stream failed (${error.runtimeType}).');
          notifyListeners();
        },
      );

      await FlutterBluePlus.startScan(
        timeout: _scanDuration,
        withNames: [deviceName],
      );
      _scanTimer?.cancel();
      _scanTimer = Timer(_scanDuration, () {
        if (!_disposed && isScanning) {
          isScanning = false;
          _scanSub?.cancel();
          _scanSub = null;
          estadoServicio = 'No se encontró la pulsera ALMA-Wearable.';
          notifyListeners();
        }
      });
    } catch (error) {
      isScanning = false;
      await _scanSub?.cancel();
      _scanSub = null;
      estadoServicio =
          'No se pudo iniciar Bluetooth. Revisa permisos y estado.';
      debugPrint('ALMA BLE scan failed (${error.runtimeType}).');
      notifyListeners();
    }
  }

  Future<void> _seleccionarDispositivo(BluetoothDevice device) async {
    if (_disposed || !isScanning) return;
    _scanTimer?.cancel();
    isScanning = false;
    await _scanSub?.cancel();
    _scanSub = null;
    try {
      await FlutterBluePlus.stopScan();
    } catch (error) {
      debugPrint('ALMA BLE scan stop failed (${error.runtimeType}).');
    }
    notifyListeners();
    await _conectarDispositivo(device);
  }

  Future<void> _conectarDispositivo(BluetoothDevice device) async {
    try {
      _device = device;
      _stateSub?.cancel();
      _stateSub = device.connectionState.listen(
        (state) {
          if (_disposed || state != BluetoothConnectionState.disconnected) {
            return;
          }

          final wasConnected = isConnected;
          isConnected = false;
          hasReceivedData = false;
          _staleTimer?.cancel();
          currentData = SensorData.initial();
          if (wasConnected) {
            _agregarEvento(
              EventoRegistro(
                titulo: 'Pulsera desconectada',
                descripcion:
                    'Se perdió la conexión Bluetooth con el dispositivo',
                tipo: 'DESCONEXION',
              ),
            );
            estadoServicio =
                'Pulsera desconectada. Toca Bluetooth para buscarla.';
          }
          notifyListeners();
        },
        onError: (Object error) {
          if (_disposed) return;
          isConnected = false;
          estadoServicio = 'Se perdió la conexión Bluetooth.';
          debugPrint(
            'ALMA BLE connection stream failed (${error.runtimeType}).',
          );
          notifyListeners();
        },
      );

      await device.connect(
        autoConnect: false,
        timeout: const Duration(seconds: 15),
      );
      isConnected = true;

      final services = await device.discoverServices();
      BluetoothCharacteristic? dataCharacteristic;
      for (final service in services) {
        if (service.uuid.toString().toLowerCase() != serviceUuid) continue;
        for (final characteristic in service.characteristics) {
          if (characteristic.uuid.toString().toLowerCase() ==
              characteristicUuid) {
            dataCharacteristic = characteristic;
            break;
          }
        }
      }
      if (dataCharacteristic == null) {
        throw StateError('La pulsera no ofrece la característica de datos.');
      }

      await dataCharacteristic.setNotifyValue(true);
      await _valueSub?.cancel();
      _valueSub = dataCharacteristic.lastValueStream.listen(
        _procesarBytes,
        onError: (Object error) {
          if (_disposed) return;
          estadoServicio = 'No se pudieron recibir datos de la pulsera.';
          debugPrint('ALMA BLE data stream failed (${error.runtimeType}).');
          notifyListeners();
        },
      );

      _agregarEvento(
        EventoRegistro(
          titulo: 'Pulsera vinculada',
          descripcion: 'Conexión BLE establecida con ALMA-Wearable',
          tipo: 'NORMAL',
        ),
      );
      estadoServicio = 'Pulsera conectada; esperando la primera lectura.';
      notifyListeners();
    } catch (error) {
      isConnected = false;
      hasReceivedData = false;
      currentData = SensorData.initial();
      estadoServicio = error is StateError
          ? error.message
          : 'No se pudo conectar con la pulsera. Intenta buscarla de nuevo.';
      debugPrint('ALMA BLE connection failed (${error.runtimeType}).');
      try {
        await device.disconnect();
      } catch (disconnectError) {
        debugPrint('ALMA BLE cleanup failed (${disconnectError.runtimeType}).');
      }
      notifyListeners();
    }
  }

  void _procesarBytes(List<int> bytes) {
    if (_disposed || bytes.isEmpty) return;
    try {
      final raw = utf8.decode(bytes);
      final parsed = SensorData.fromBlePayload(raw);
      currentData = parsed;
      hasReceivedData = true;
      estadoServicio = null;
      _staleTimer?.cancel();
      _staleTimer = Timer(const Duration(seconds: 3), () {
        if (_disposed || !isConnected || !hasReceivedData) return;
        estadoServicio =
            'No llegan lecturas recientes; los valores no se '
            'consideran actuales.';
        notifyListeners();
      });

      if (parsed.esAlerta) {
        final now = DateTime.now();
        final shouldRegister =
            _ultimaAlertaRegistrada == null ||
            now.difference(_ultimaAlertaRegistrada!).inSeconds >= 10;

        if (shouldRegister) {
          _ultimaAlertaRegistrada = now;
          final isFall = parsed.estado == 'ALERTA_CAIDA';
          _agregarEvento(
            EventoRegistro(
              titulo: isFall
                  ? '¡Posible caída detectada!'
                  : 'Pulso cardíaco anómalo',
              descripcion: isFall
                  ? 'Impacto fuerte registrado en acelerómetro '
                        '(${parsed.accZ.toStringAsFixed(1)} m/s²)'
                  : 'Frecuencia cardíaca fuera de rango: ${parsed.bpm} BPM',
              tipo: parsed.estado,
            ),
          );
          onEmergencyDetected?.call(parsed);
        }
      }
    } on FormatException catch (error) {
      estadoServicio = 'Se recibió una lectura inválida de la pulsera.';
      debugPrint('ALMA BLE payload rejected (${error.runtimeType}).');
    } catch (error) {
      estadoServicio = 'No se pudo interpretar la lectura de la pulsera.';
      debugPrint('ALMA BLE payload processing failed (${error.runtimeType}).');
    }
    notifyListeners();
  }

  void _agregarEvento(EventoRegistro evento) {
    historial.insert(0, evento);
    if (historial.length > 100) {
      historial.removeRange(100, historial.length);
    }
  }

  Future<void> desconectar() async {
    _scanTimer?.cancel();
    _staleTimer?.cancel();
    if (isScanning) {
      try {
        await FlutterBluePlus.stopScan();
      } catch (error) {
        debugPrint('ALMA BLE scan stop failed (${error.runtimeType}).');
      }
    }
    await _scanSub?.cancel();
    await _valueSub?.cancel();
    await _stateSub?.cancel();
    _scanSub = null;
    _valueSub = null;
    _stateSub = null;
    try {
      await _device?.disconnect();
    } catch (error) {
      debugPrint('ALMA BLE disconnect failed (${error.runtimeType}).');
      estadoServicio = 'No se pudo cerrar correctamente la conexión Bluetooth.';
    }
    isScanning = false;
    isConnected = false;
    hasReceivedData = false;
    currentData = SensorData.initial();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _scanTimer?.cancel();
    _staleTimer?.cancel();
    _scanSub?.cancel();
    _valueSub?.cancel();
    _stateSub?.cancel();
    if (isScanning) {
      unawaited(
        FlutterBluePlus.stopScan().catchError((Object error) {
          debugPrint(
            'ALMA BLE dispose scan cleanup failed (${error.runtimeType}).',
          );
        }),
      );
    }
    unawaited(
      _device?.disconnect().catchError((Object error) {
            debugPrint(
              'ALMA BLE dispose cleanup failed (${error.runtimeType}).',
            );
          }) ??
          Future<void>.value(),
    );
    super.dispose();
  }
}
