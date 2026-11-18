import io
import re
import wave
import numpy as np
import sounddevice as sd
import speech_recognition as sr
import pyttsx3
from google import genai
from google.genai import types

# 1. PEGA AQUÍ TU CLAVE DE GOOGLE AI STUDIO
API_KEY = ""

# 2. CONFIGURACIÓN DE VOZ (TEXT-TO-SPEECH EN ESPAÑOL)
motor_voz = pyttsx3.init()
motor_voz.setProperty('rate', 165)
motor_voz.setProperty('volume', 1.0)

for voz in motor_voz.getProperty('voices'):
    if 'spanish' in voz.name.lower() or 'sabina' in voz.name.lower() or 'es-' in voz.id.lower():
        motor_voz.setProperty('voice', voz.id)
        break

def hablar(texto):
    print(f"\n🤖 ALMA dice: {texto}")
    motor_voz.say(texto)
    motor_voz.runAndWait()

# 3. ENTRENAMIENTO FEW-SHOT DE ALMA
PROMPT_ENTRENAMIENTO = """
Eres ALMA, la acompañante virtual de Don Roberto (un adulto mayor de 82 años en México).
Tu tono debe ser siempre muy cálido, paciente, respetuoso, cariñoso y con frases cortas fáciles de escuchar.

REGLA OBLIGATORIA DE FORMATO:
Cada vez que respondas, debes iniciar tu respuesta EXACTAMENTE con una de estas 5 etiquetas entre corchetes según lo que detectes en las palabras del adulto mayor, seguido de un espacio y tu respuesta hablada:
- [ALERTA_CAIDA] -> Si dice que se cayó, se tropezó, está en el suelo, no se puede levantar o se golpeó.
- [ALERTA_MEDICA] -> Si expresa dolor (pecho, cabeza, brazo, estómago), mareo, falta de aire, debilidad, angustia o pide auxilio/ayuda.
- [CANCELAR_ALERTA] -> Si había una alerta previa y dice que ya está bien, que fue un susto, que no pasó nada o que solo se sentó rápido.
- [MEDICAMENTO] -> Si pregunta por sus pastillas, medicina o dice que ya se las tomó.
- [CONVERSACION] -> Si solo quiere platicar, preguntar la hora, el clima o contar cómo se siente en general.

EJEMPLOS DE ENTRENAMIENTO:
Usuario: "Ay hija, me resbalé en el baño y no me puedo parar"
ALMA: [ALERTA_CAIDA] Tranquilo Don Roberto, no intente levantarse solo. Ya mismo le estoy avisando a su familiar con su ubicación para que venga a ayudarlo.

Usuario: "Me siento bien mareado y me duele poquito el pecho"
ALMA: [ALERTA_MEDICA] Respire despacito Don Roberto, quédese sentadito donde está. Ya le mandé una alerta urgente a su cuidador para que venga a revisarlo.

Usuario: "No pasa nada alma, nomás se me cayó el bastón pero yo estoy bien"
ALMA: [CANCELAR_ALERTA] Qué alivio escuchar eso Don Roberto. Ya cancelé la alerta, aquí sigo al pendiente de usted.

Usuario: "Ya me tomé la pastilla de la presión"
ALMA: [MEDICAMENTO] Muy bien hecho Don Roberto, qué bueno que es tan cumplido con su medicina. ¿Quiere que le traiga un vasito con agua o platicamos un rato?

Usuario: "Cómo amaneció hoy el día"
ALMA: [CONVERSACION] Amaneció muy bonito Don Roberto. ¿Cómo durmió usted anoche? ¿Se siente con energía hoy?
"""

# 4. INICIALIZAR CLIENTE GEMINI
client = genai.Client(api_key=API_KEY)
chat = client.chats.create(
    model="gemini-3.1-flash-lite",
    config=types.GenerateContentConfig(
        system_instruction=PROMPT_ENTRENAMIENTO,
        temperature=0.4,
    )
)

# 5. FUNCIÓN PARA GRABAR MICRÓFONO CON SOUNDDEVICE
# 5. FUNCIÓN PARA GRABAR MICRÓFONO A FRECUENCIA NATIVA REALTEK (44100 Hz)
def obtener_indice_microfono():
    dispositivos = sd.query_devices()
    for i, dev in enumerate(dispositivos):
        if dev['max_input_channels'] > 0 and ('microphone' in dev['name'].lower() or 'micrófono' in dev['name'].lower()):
            return i
    return None

def escuchar_microfono(segundos=6, fs=44100):
    indice_mic = obtener_indice_microfono()
    print(f"\n🎙️ Escuchando durante {segundos} segundos (Micrófono #{indice_mic})... ¡Habla ahora!")
    
    grabacion = sd.rec(
        int(segundos * fs),
        samplerate=fs,
        channels=1,
        dtype='float32',
        device=indice_mic
    )
    sd.wait()

    pico = np.max(np.abs(grabacion))
    print(f"📊 Nivel de audio detectado: {pico:.4f}")
    if pico > 0:
        grabacion = grabacion / pico * 0.85

    audio_int16 = (grabacion * 32767).astype(np.int16)

    buffer_wav = io.BytesIO()
    with wave.open(buffer_wav, 'wb') as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(fs)
        wf.writeframes(audio_int16.tobytes())
    buffer_wav.seek(0)

    reconocedor = sr.Recognizer()
    with sr.AudioFile(buffer_wav) as source:
        audio = reconocedor.record(source)
    return reconocedor.recognize_google(audio, language="es-MX")
    
# 6. BUCLE PRINCIPAL
print(sd.query_devices())
hablar("Hola Don Roberto, soy ALMA. Ya estoy lista para escucharlo.")

while True:
    try:
        input("\n👉 Presiona ENTER para hablar con ALMA (o Ctrl+C para salir)...")
        texto_usuario = escuchar_microfono(segundos=5)
        print(f"👴 Don Roberto dijo: \"{texto_usuario}\"")

        if "salir" in texto_usuario.lower() or "adiós alma" in texto_usuario.lower():
            hablar("Hasta luego Don Roberto, aquí sigo cuidándolo.")
            break

        respuesta = chat.send_message(texto_usuario)
        raw = respuesta.text.strip()

        match = re.match(r"^\[(ALERTA_CAIDA|ALERTA_MEDICA|CANCELAR_ALERTA|MEDICAMENTO|CONVERSACION)\]\s*(.*)$", raw, re.DOTALL)
        if match:
            etiqueta = match.group(1)
            mensaje_limpio = match.group(2)
        else:
            etiqueta = "CONVERSACION"
            mensaje_limpio = raw

        print(f"🏷️  INTENCIÓN DETECTADA: [{etiqueta}]")

        if etiqueta in ("ALERTA_CAIDA", "ALERTA_MEDICA"):
            print("🚨 [SIMULACIÓN WHATSAPP/GPS]: Enviando ubicación de emergencia al cuidador...")
        elif etiqueta == "CANCELAR_ALERTA":
            print("✅ [SISTEMA]: Alerta cancelada por confirmación verbal.")

        hablar(mensaje_limpio)

    except sr.UnknownValueError:
        print("❓ No alcancé a entender bien, presiona Enter e inténtalo de nuevo.")
    except KeyboardInterrupt:
        print("\nPrograma finalizado.")
        break
    except Exception as e:
        print(f"⚠️ Error: {e}")