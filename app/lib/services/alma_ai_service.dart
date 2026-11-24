import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/sensor_data.dart';

enum AlmaIntent {
  fallAlert,
  medicalAlert,
  cancelAlert,
  medication,
  conversation,
}

AlmaIntent classifyAlmaIntent(String text) {
  final normalized = text
      .toLowerCase()
      .replaceAll(RegExp(r'[áàä]'), 'a')
      .replaceAll(RegExp(r'[éèë]'), 'e')
      .replaceAll(RegExp(r'[íìï]'), 'i')
      .replaceAll(RegExp(r'[óòö]'), 'o')
      .replaceAll(RegExp(r'[úùü]'), 'u');

  if (RegExp(
    r'\b(ya estoy bien|estoy bien|fue un susto|fue solo un susto|'
    r'no paso nada|no necesito ayuda|solo me sente|solo estaba sentado[ao]|'
    r'cancela la alerta|cancelar alerta)\b',
  ).hasMatch(normalized)) {
    return AlmaIntent.cancelAlert;
  }
  if (RegExp(
    r'\b(me cai|me he caido|me golpee|me pegue|me di un golpe|me tropece|'
    r'me fui al suelo|estoy en el suelo|estoy en el piso|'
    r'no puedo levantarme|no me puedo levantar|caida)\b',
  ).hasMatch(normalized)) {
    return AlmaIntent.fallAlert;
  }
  if (RegExp(
    r'\b(duele|dolor|maread[oa]|mareo|debil(?:idad)?|'
    r'falta el aire|falta de aire|me falta el aire|'
    r'dificultad para respirar|dificultad respiratoria|'
    r'no puedo respirar|me cuesta respirar|angustia|angustiad[oa]|'
    r'auxilio|ayuda|me siento mal)\b',
  ).hasMatch(normalized)) {
    return AlmaIntent.medicalAlert;
  }
  if (RegExp(
    r'\b(medicamentos?|medicina|pastillas?|'
    r'ya me la tome|ya me lo tome)\b',
  ).hasMatch(normalized)) {
    return AlmaIntent.medication;
  }
  return AlmaIntent.conversation;
}

class AlmaAiService extends ChangeNotifier {
  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const String _initialCaregiverPhone = String.fromEnvironment(
    'ALMA_CAREGIVER_PHONE',
  );
  static const String _modelName = 'gemini-3.1-flash-lite';
  static const Duration _requestTimeout = Duration(seconds: 20);

  static const String _systemInstruction = '''
Eres ALMA, una acompañante para personas adultas mayores. Habla en español claro,
cálido, paciente, respetuoso y con frases breves. La clasificación local de la
aplicación tiene prioridad sobre tu respuesta. Nunca afirmes que una alerta,
llamada o mensaje fue enviado; la aplicación solo puede abrir la opción para que
el cuidador confirme el envío. No des diagnósticos ni sustituyas atención médica.
''';

  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  GenerativeModel? _model;
  bool _speechReady = false;
  bool _initialized = false;
  bool isListening = false;
  bool isSpeaking = false;
  bool alertaActiva = false;
  String estadoAlerta = '';
  String mensajeAlma = 'Hola, soy ALMA. ¿Cómo puedo ayudarte hoy?';
  String ultimaTranscripcion = '';
  String ubicacionActualTexto = 'Ubicación no consultada';
  String estadoServicio = '';
  String? nombreAdultoMayor;
  String telefonoCuidador = _initialCaregiverPhone;

  bool get geminiConfigurado => _apiKey.trim().isNotEmpty;
  String? get _nombreDePila {
    final name = nombreAdultoMayor?.trim();
    if (name == null || name.isEmpty) return null;
    return name.split(RegExp(r'\s+')).first;
  }

  void actualizarNombreAdultoMayor(String? nombre) {
    final cleanName = nombre?.trim();
    nombreAdultoMayor = cleanName == null || cleanName.isEmpty
        ? null
        : cleanName;
    final firstName = _nombreDePila;
    mensajeAlma = firstName == null
        ? 'Hola, soy ALMA. ¿Cómo puedo ayudarte hoy?'
        : '¡Hola, $firstName! Soy ALMA. ¿Cómo te encuentras hoy?';
    notifyListeners();
  }

  String get estadoGemini => geminiConfigurado
      ? 'Gemini configurado para esta ejecución'
      : 'Gemini sin configurar; se usa clasificación local y respuestas de respaldo';

  Future<void> inicializar() async {
    if (_initialized && _speechReady) return;
    _initialized = true;

    try {
      _speechReady = await _speech.initialize(
        onError: (error) {
          isListening = false;
          estadoServicio = _mensajeErrorVoz(error.errorMsg);
          notifyListeners();
        },
        onStatus: (status) {
          isListening = status == 'listening';
          notifyListeners();
        },
        debugLogging: false,
      );
      if (!_speechReady) {
        estadoServicio = 'El reconocimiento de voz no está disponible.';
      }
    } catch (error) {
      estadoServicio = 'No se pudo iniciar el reconocimiento de voz.';
      debugPrint('ALMA speech initialization failed (${error.runtimeType}).');
    }

    try {
      await _tts.setLanguage('es-MX');
      await _tts.setSpeechRate(0.42);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
      _tts.setStartHandler(() {
        isSpeaking = true;
        notifyListeners();
      });
      _tts.setCompletionHandler(() {
        isSpeaking = false;
        notifyListeners();
      });
      _tts.setErrorHandler((_) {
        isSpeaking = false;
        estadoServicio =
            'La voz de ALMA no está disponible en este dispositivo.';
        notifyListeners();
      });
    } catch (error) {
      estadoServicio = 'La voz de ALMA no está disponible en este dispositivo.';
      debugPrint(
        'ALMA text-to-speech initialization failed (${error.runtimeType}).',
      );
    }

    if (geminiConfigurado) {
      _model = GenerativeModel(
        model: _modelName,
        apiKey: _apiKey,
        systemInstruction: Content.system(_systemInstruction),
        generationConfig: GenerationConfig(temperature: 0.3),
      );
    }
    notifyListeners();
  }

  Future<void> alternarEscucha() async {
    if (isListening) {
      await detenerEscucha();
      return;
    }

    await inicializar();
    if (!_speechReady) {
      estadoServicio =
          'Activa el reconocimiento de voz en este dispositivo '
          'y revisa el permiso de micrófono.';
      notifyListeners();
      return;
    }

    try {
      isListening = true;
      estadoServicio = '';
      notifyListeners();
      await _speech.listen(
        onResult: (result) {
          if (result.recognizedWords.trim().isEmpty) return;
          ultimaTranscripcion = result.recognizedWords.trim();
          notifyListeners();
          if (result.finalResult) {
            unawaited(_procesarTranscripcion(ultimaTranscripcion));
          }
        },
        listenOptions: SpeechListenOptions(
          localeId: 'es_MX',
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 4),
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
      );
    } catch (error) {
      isListening = false;
      estadoServicio =
          'No se pudo iniciar la escucha. Revisa el permiso '
          'de micrófono y reconocimiento de voz.';
      debugPrint('ALMA speech start failed (${error.runtimeType}).');
      notifyListeners();
    }
  }

  Future<void> detenerEscucha() async {
    if (!isListening) return;
    try {
      await _speech.stop();
    } catch (error) {
      estadoServicio = 'No se pudo detener el reconocimiento de voz.';
      debugPrint('ALMA speech stop failed (${error.runtimeType}).');
    } finally {
      isListening = false;
      notifyListeners();
    }
  }

  Future<void> _procesarTranscripcion(String text) async {
    final intent = classifyAlmaIntent(text);
    if (intent == AlmaIntent.fallAlert || intent == AlmaIntent.medicalAlert) {
      alertaActiva = true;
      estadoAlerta = _intentLabel(intent);
      mensajeAlma = _respuestaLocal(intent);
      notifyListeners();
      await _hablar(mensajeAlma);
      return;
    }

    if (intent == AlmaIntent.cancelAlert) {
      alertaActiva = false;
      estadoAlerta = '';
    }

    var response = _respuestaLocal(intent);
    final model = _model;
    if (model == null) {
      estadoServicio = geminiConfigurado
          ? 'Gemini aún no está listo. Se usó una respuesta local.'
          : 'Gemini no está configurado. Se usó una respuesta local.';
    } else {
      try {
        final result = await model
            .generateContent([
              Content.text(
                '${_nombreDePila == null ? '' : 'La persona se llama $_nombreDePila. Dirígete a ella por su nombre cuando sea natural. '}'
                'Clasificación local: ${_intentLabel(intent)}. '
                'La persona dijo: "$text". '
                'Responde en una o dos frases breves.',
              ),
            ])
            .timeout(_requestTimeout);
        final generated = result.text?.trim();
        if (generated != null && generated.isNotEmpty) {
          response = generated.replaceFirst(
            RegExp(
              r'^\[(ALERTA_CAIDA|ALERTA_MEDICA|CANCELAR_ALERTA|MEDICAMENTO|CONVERSACION)\]\s*',
              caseSensitive: false,
            ),
            '',
          );
        }
        estadoServicio = '';
      } on TimeoutException {
        estadoServicio = 'Gemini tardó demasiado. Se usó una respuesta local.';
      } on InvalidApiKey {
        estadoServicio =
            'La clave de Gemini no es válida. Revisa la '
            'configuración de ejecución.';
      } on GenerativeAIException catch (error) {
        estadoServicio = _mensajeErrorGemini(error.message);
      } catch (error) {
        estadoServicio =
            'Gemini no está disponible. Se usó una respuesta local.';
        debugPrint('ALMA Gemini request failed (${error.runtimeType}).');
      }
    }

    mensajeAlma = response;
    notifyListeners();
    await _hablar(response);
  }

  String _mensajeErrorGemini(String message) {
    final normalized = message.toLowerCase();
    if (normalized.contains('api key') ||
        normalized.contains('unauthorized') ||
        normalized.contains('401') ||
        normalized.contains('403')) {
      return 'Gemini rechazó la clave. Verifica la configuración local.';
    }
    if (normalized.contains('429') || normalized.contains('quota')) {
      return 'Gemini alcanzó el límite de uso. Se usó una respuesta local.';
    }
    if (normalized.contains('503') ||
        normalized.contains('overloaded') ||
        normalized.contains('unavailable')) {
      return 'Gemini está temporalmente ocupado. Se usó una respuesta local.';
    }
    return 'No se pudo consultar Gemini. Se usó una respuesta local.';
  }

  String _mensajeErrorVoz(String message) {
    final normalized = message.toLowerCase();
    if (normalized.contains('permission') || normalized.contains('denied')) {
      return 'Permite el acceso al micrófono y al reconocimiento de voz.';
    }
    return 'El reconocimiento de voz se detuvo. Puedes volver a intentarlo.';
  }

  String _respuestaLocal(AlmaIntent intent) {
    final firstName = _nombreDePila;
    final address = firstName == null ? '' : '$firstName, ';
    return switch (intent) {
      AlmaIntent.fallAlert =>
        '${address}te escucho. Si estás en peligro, '
            'contacta al cuidador ahora desde la sección de alertas.',
      AlmaIntent.medicalAlert =>
        '${address}te escucho. Si el malestar continúa o te cuesta respirar, '
            'contacta al cuidador o a emergencias ahora.',
      AlmaIntent.cancelAlert =>
        '${address}gracias por avisarme. La alerta de voz quedó cancelada. '
            'La pulsera puede mantener activa una alerta de sensor.',
      AlmaIntent.medication =>
        '${address}entiendo. No puedo confirmar horarios ni dosis. Consulta las '
            'indicaciones de tu cuidador o profesional de salud.',
      AlmaIntent.conversation =>
        '${address}te escucho con atención. ¿En qué puedo ayudarte?',
    };
  }

  String respuestaLocalPara(String texto) {
    return _respuestaLocal(classifyAlmaIntent(texto));
  }

  String _intentLabel(AlmaIntent intent) {
    return switch (intent) {
      AlmaIntent.fallAlert => 'ALERTA_CAIDA',
      AlmaIntent.medicalAlert => 'ALERTA_MEDICA',
      AlmaIntent.cancelAlert => 'CANCELAR_ALERTA',
      AlmaIntent.medication => 'MEDICAMENTO',
      AlmaIntent.conversation => 'CONVERSACION',
    };
  }

  Future<void> _hablar(String text) async {
    try {
      await _tts.speak(text);
    } catch (error) {
      isSpeaking = false;
      estadoServicio = 'ALMA no pudo reproducir la respuesta en voz.';
      debugPrint('ALMA speech output failed (${error.runtimeType}).');
      notifyListeners();
    }
  }

  void manejarEmergenciaWearable(SensorData data) {
    if (!data.esAlerta) return;
    alertaActiva = true;
    estadoAlerta = data.estado;
    mensajeAlma = data.estado == 'ALERTA_CAIDA'
        ? 'La pulsera detectó un posible impacto. Revisa la alerta y '
              'contacta al cuidador.'
        : 'La pulsera detectó un pulso fuera de rango. Revisa la alerta y '
              'contacta al cuidador.';
    notifyListeners();
  }

  void actualizarConfiguracion({required String nuevoTelefono}) {
    final normalized = nuevoTelefono.replaceAll(RegExp(r'[\s()-]'), '');
    if (normalized.isNotEmpty &&
        !RegExp(r'^\+?\d{8,15}$').hasMatch(normalized)) {
      throw const FormatException(
        'Ingresa un teléfono con código de país y entre 8 y 15 dígitos.',
      );
    }
    telefonoCuidador = normalized;
    notifyListeners();
  }

  Future<Position?> _obtenerUbicacion() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        ubicacionActualTexto = 'Ubicación desactivada';
        estadoServicio = 'Activa los servicios de ubicación para obtener GPS.';
        notifyListeners();
        return null;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        ubicacionActualTexto = 'Permiso de ubicación no disponible';
        estadoServicio = 'Permite el acceso a la ubicación para compartir GPS.';
        notifyListeners();
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      ubicacionActualTexto =
          '${position.latitude.toStringAsFixed(5)}, '
          '${position.longitude.toStringAsFixed(5)}';
      estadoServicio = '';
      notifyListeners();
      return position;
    } on TimeoutException {
      ubicacionActualTexto = 'Ubicación no disponible';
      estadoServicio = 'No se obtuvo una ubicación a tiempo.';
      notifyListeners();
      return null;
    } catch (error) {
      ubicacionActualTexto = 'Ubicación no disponible';
      estadoServicio = 'No se pudo obtener la ubicación del dispositivo.';
      debugPrint('ALMA location request failed (${error.runtimeType}).');
      notifyListeners();
      return null;
    }
  }

  Future<void> abrirMapa() async {
    final position = await _obtenerUbicacion();
    if (position == null) return;
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${position.latitude},${position.longitude}',
    });
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        estadoServicio = 'No se pudo abrir el mapa en este dispositivo.';
        notifyListeners();
      }
    } catch (error) {
      estadoServicio = 'No se pudo abrir el mapa en este dispositivo.';
      debugPrint('ALMA map launch failed (${error.runtimeType}).');
      notifyListeners();
    }
  }

  Future<void> enviarAlertaWhatsApp(String detalle) async {
    final phone = telefonoCuidador.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^\d{8,15}$').hasMatch(phone)) {
      estadoServicio = 'Configura un teléfono de cuidador válido en Ajustes.';
      notifyListeners();
      return;
    }

    final position = await _obtenerUbicacion();
    final location = position == null
        ? 'Ubicación actual no disponible.'
        : 'Ubicación: https://maps.google.com/?q='
              '${position.latitude},${position.longitude}';
    final uri = Uri.https('wa.me', '/$phone', {
      'text': 'ALMA: $detalle\n$location',
    });
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        estadoServicio =
            'Se abrió WhatsApp. Revisa y confirma el envío del mensaje.';
      } else {
        estadoServicio =
            'No se pudo abrir WhatsApp. El mensaje no fue enviado.';
      }
    } catch (error) {
      estadoServicio = 'No se pudo abrir WhatsApp. El mensaje no fue enviado.';
      debugPrint('ALMA WhatsApp launch failed (${error.runtimeType}).');
    }
    notifyListeners();
  }

  Future<void> llamarCuidador() async {
    final phone = telefonoCuidador.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^\d{8,15}$').hasMatch(phone)) {
      estadoServicio = 'Configura un teléfono de cuidador válido en Ajustes.';
      notifyListeners();
      return;
    }

    try {
      final started = await launchUrl(Uri(scheme: 'tel', path: phone));
      estadoServicio = started
          ? 'Se abrió la aplicación de llamadas; confirma antes de llamar.'
          : 'No se pudo abrir la aplicación de llamadas.';
    } catch (error) {
      estadoServicio = 'No se pudo abrir la aplicación de llamadas.';
      debugPrint('ALMA phone launch failed (${error.runtimeType}).');
    }
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(
      _speech.cancel().catchError((Object error) {
        debugPrint('ALMA speech cleanup failed (${error.runtimeType}).');
      }),
    );
    unawaited(
      _tts.stop().then<void>((_) {}).catchError((Object error) {
        debugPrint('ALMA voice cleanup failed (${error.runtimeType}).');
      }),
    );
    super.dispose();
  }
}
