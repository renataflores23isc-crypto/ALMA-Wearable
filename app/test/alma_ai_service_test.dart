import 'package:app/services/alma_ai_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'personalized greetings and local responses use the active profile name',
    () {
      final service = AlmaAiService();

      service.actualizarNombreAdultoMayor('María Flores');
      expect(
        service.mensajeAlma,
        '¡Hola, María! Soy ALMA. ¿Cómo te encuentras hoy?',
      );
      expect(
        service.respuestaLocalPara('Me caí y no puedo levantarme'),
        contains('María'),
      );
      expect(
        service.respuestaLocalPara('Necesito ayuda, me falta el aire'),
        contains('María'),
      );
      expect(
        service.respuestaLocalPara('Ya me tomé las pastillas'),
        contains('María'),
      );

      service.actualizarNombreAdultoMayor(null);
      expect(service.mensajeAlma, 'Hola, soy ALMA. ¿Cómo puedo ayudarte hoy?');
      expect(
        service.respuestaLocalPara('Me caí'),
        isNot(contains('Don Roberto')),
      );
    },
  );

  test(
    'classifies fall, medical, cancellation, medication and conversation',
    () {
      expect(
        classifyAlmaIntent('Me caí y no puedo levantarme'),
        AlmaIntent.fallAlert,
      );
      expect(
        classifyAlmaIntent('Me falta el aire, necesito ayuda'),
        AlmaIntent.medicalAlert,
      );
      expect(
        classifyAlmaIntent('Ya estoy bien, fue un susto'),
        AlmaIntent.cancelAlert,
      );
      expect(
        classifyAlmaIntent('Ya me tomé las pastillas'),
        AlmaIntent.medication,
      );
      expect(classifyAlmaIntent('¿Qué hora es?'), AlmaIntent.conversation);
    },
  );
}
