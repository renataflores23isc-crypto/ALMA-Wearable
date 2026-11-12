import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/sensor_data.dart';

class AlmaAiService extends ChangeNotifier {
  // Valores configurables desde la pestaña Ajustes
  String geminiApiKey = 'TU_API_KEY_DE_GEMINI';
  String telefonoCuidador = '528710000000'; // Código país + número (ej. 52 + 10 dígitos)
  String nombreAdultoMayor = 'Don Roberto';

  GenerativeModel? _model;
  ChatSession? _chat;
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool isListening = false;
  bool isSpeaking = false;
  bool alertaActiva = false;
  String mensajeAlma = 'Hola Don Roberto, soy ALMA. Presiona el botón para platicar conmigo.';
  String ultimaTranscripcion = '';
  String ubicacionActualTexto = 'Obteniendo ubicación...';
  Position? ultimaPosicion;

  Timer? _timerEmergencia;

  Future<void> inicializar() async {
    // Configuración obligatoria para que iOS reproduzca voz por el altavoz
    await _tts.setSharedInstance(true);
    await _tts.setIosAudioCategory(
      IosTextToSpeechAudioCategory.playback,
      [
        IosTextToSpeechAudioCategoryOptions.allowBluetooth,
        IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
        IosTextToSpeechAudioCategoryOptions.mixWithOthers,
        IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
      ],
      IosTextToSpeechAudioMode.spokenAudio,
    );

    await _tts.setLanguage('es-MX');
    await _tts.setSpeechRate(0.45);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);

    _tts.setStartHandler(() {
      isSpeaking = true;
      notifyListeners();
    });
    _tts.setCompletionHandler(() {
      isSpeaking = false;
      notifyListeners();
    });

    _configurarModeloGemini();
    await actualizarUbicacion();
  }

  void _configurarModeloGemini() {
    if (geminiApiKey.isEmpty || geminiApiKey == 'TU_API_KEY_DE_GEMINI') return;
    _model = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: geminiApiKey,
      systemInstruction: Content.system(
        'Eres ALMA, un acompañante virtual cálido, paciente y respetuoso que cuida a $nombreAdultoMayor, '
        'un adulto mayor de 82 años. Responde siempre con frases cortas, claras, cariñosas y fáciles de escuchar. '
        'Si menciona que se siente mal, le duele algo o sufrió una caída, tranquilízalo de inmediato e indícale '
        'que ya estás avisando a su familiar cuidador.',
      ),
    );
    _chat = _model!.startChat();
  }

  void actualizarConfiguracion({
    required String nuevaApiKey,
    required String nuevoTelefono,
  }) {
    geminiApiKey = nuevaApiKey.trim();
    telefonoCuidador = nuevoTelefono.trim();
    _configurarModeloGemini();
    notifyListeners();
  }

  Future<void> hablar(String texto) async {
    mensajeAlma = texto;
    notifyListeners();
    await _tts.stop();
    await _tts.speak(texto);
  }

  Future<void> alternarEscucha() async {
    if (isListening) {
      await _speech.stop();
      isListening = false;
      notifyListeners();
      return;
    }

    final disponible = await _speech.initialize();
    if (!disponible) {
      await hablar('No pude activar el micrófono. Revisa los permisos en Ajustes.');
      return;
    }

    await _tts.stop();
    isListening = true;
    notifyListeners();

    await _speech.listen(
      localeId: 'es_MX',
      listenFor: const Duration(seconds: 15),
      onResult: (result) async {
        ultimaTranscripcion = result.recognizedWords;
        notifyListeners();

        if (result.finalResult) {
          isListening = false;
          notifyListeners();
          await _procesarVozUsuario(result.recognizedWords);
        }
      },
    );
  }

  Future<void> _procesarVozUsuario(String texto) async {
    if (texto.trim().isEmpty) return;

    final lower = texto.toLowerCase();

    // Palabras clave de emergencia directa
    if (lower.contains('ayuda') ||
        lower.contains('auxilio') ||
        lower.contains('caí') ||
        lower.contains('dolor') ||
        lower.contains('mal')) {
      _timerEmergencia?.cancel();
      alertaActiva = false;
      await enviarAlertaWhatsApp('Solicitud de ayuda por voz: "$texto"');
      await hablar('Tranquilo $nombreAdultoMayor, ya le mandé un mensaje urgente con tu ubicación a tu familiar.');
      return;
    }

    // Confirmación de que está bien tras alerta automática
    if (alertaActiva &&
        (lower.contains('bien') || lower.contains('nada') || lower.contains('falsa'))) {
      _timerEmergencia?.cancel();
      alertaActiva = false;
      notifyListeners();
      await hablar('Qué alivio escuchar eso, $nombreAdultoMayor. Cancelé la alerta y sigo pendiente de ti.');
      return;
    }

    // Conversación normal con Gemini
    if (_chat == null) {
      await hablar('Por favor configura tu clave de Gemini en la pestaña de Ajustes para conversar conmigo.');
      return;
    }

    try {
      final response = await _chat!.sendMessage(Content.text(texto));
      final respuesta = response.text ?? 'Aquí estoy contigo, ¿en qué te puedo ayudar?';
      await hablar(respuesta);
    } catch (e) {
      await hablar('Tuve un problema de conexión, pero sigo monitoreando tu pulsera.');
    }
  }

  /// Se dispara automáticamente cuando el ESP32 envía ALERTA_CAIDA o PULSO_ANOMALO
  Future<void> manejarEmergenciaWearable(SensorData data) async {
    if (alertaActiva) return;
    alertaActiva = true;
    notifyListeners();

    final esCaida = data.estado == 'ALERTA_CAIDA';
    final pregunta = esCaida
        ? '$nombreAdultoMayor, detecté una posible caída en tu pulsera. ¿Te encuentras bien? Dime si necesitas ayuda.'
        : '$nombreAdultoMayor, noté que tu pulso está en ${data.bpm} latidos por minuto. ¿Cómo te sientes?';

    await hablar(pregunta);

    // Si en 15 segundos no dice que está bien, manda alerta automática al cuidador
    _timerEmergencia?.cancel();
    _timerEmergencia = Timer(const Duration(seconds: 15), () async {
      if (alertaActiva) {
        alertaActiva = false;
        notifyListeners();
        await enviarAlertaWhatsApp(
          'ALERTA AUTOMÁTICA (${data.estado}) - Pulso: ${data.bpm} BPM. Sin respuesta verbal.',
        );
      }
    });
  }

  Future<void> actualizarUbicacion() async {
    try {
      LocationPermission permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      if (permiso == LocationPermission.denied ||
          permiso == LocationPermission.deniedForever) {
        ubicacionActualTexto = 'Permiso GPS pendiente';
        notifyListeners();
        return;
      }

      ultimaPosicion = await Geolocator.getCurrentPosition();
      ubicacionActualTexto =
          '${ultimaPosicion!.latitude.toStringAsFixed(4)}, ${ultimaPosicion!.longitude.toStringAsFixed(4)}';
      notifyListeners();
    } catch (_) {
      ubicacionActualTexto = 'En Casa (GPS standby)';
      notifyListeners();
    }
  }

  Future<void> abrirMapa() async {
    final query = ultimaPosicion != null
        ? '${ultimaPosicion!.latitude},${ultimaPosicion!.longitude}'
        : 'Torreon,Coahuila';
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> enviarAlertaWhatsApp(String motivo) async {
    await actualizarUbicacion();
    final linkMapa = ultimaPosicion != null
        ? 'https://maps.google.com/?q=${ultimaPosicion!.latitude},${ultimaPosicion!.longitude}'
        : 'Ubicación GPS no disponible';

    final mensaje = Uri.encodeComponent(
      '🚨 *EMERGENCIA ALMA-WEARABLE* 🚨\n'
      'Paciente: $nombreAdultoMayor\n'
      'Motivo: $motivo\n'
      'Ubicación en tiempo real: $linkMapa',
    );

    final uri = Uri.parse('https://wa.me/$telefonoCuidador?text=$mensaje');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> llamarCuidador() async {
    final uri = Uri.parse('tel:+$telefonoCuidador');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }
}