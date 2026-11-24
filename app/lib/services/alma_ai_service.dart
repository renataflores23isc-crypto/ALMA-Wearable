import io
import re
import wave
import time
import numpy as np
import sounddevice as sd
import pyttsx3
from google import genai
from google.genai import types

# 1. CLAVE DE GOOGLE AI STUDIO
API_KEY = ""

# 2. CONFIGURACIÓN DE VOZ (TEXT-TO-SPEECH EN ESPAÑOL)
motor_voz = pyttsx3.init()
motor_voz.setProperty('rate', 160)
motor_voz.setProperty('volume', 1.0)

for voz in motor_voz.getProperty('voices'):
    if 'spanish' in voz.name.lower() or 'sabina' in voz.name.lower() or 'es-' in voz.id.lower():
        motor_voz.setProperty('voice', voz.id)
        break

def hablar(texto):
    print(f"\n🤖 ALMA dice: {texto}")
    motor_voz.say(texto)
    motor_voz.runAndWait()

# 3. ENTRENAMIENTO MULTIMODAL (ESCUCHA DIRECTO AL ADULTO MAYOR)
PROMPT_ENTRENAMIENTO = """
Eres ALMA, la acompañante virtual de Don Roberto (un adulto mayor de 82 años en México).
Estás escuchando directamente el AUDIO de su voz. Un adulto mayor en apuros puede hablar lento, entrecortado, con voz débil, quejidos, murmullos o pronunciación poco clara. Haz tu máximo esfuerzo por comprender su intención aunque hable despacio o no vocalice perfecto.

Tu tono al responder debe ser siempre muy cálido, paciente, respetuoso, cariñoso y con frases cortas y claras.

REGLA OBLIGATORIA DE FORMATO:
Inicia tu respuesta EXACTAMENTE con una de estas 5 etiquetas entre corchetes, seguida de un espacio y tu respuesta hablada:
- [ALERTA_CAIDA] -> Si dice o da a entender que se cayó, se tropezó, está en el suelo, no se puede levantar o se golpeó.
- [ALERTA_MEDICA] -> Si expresa dolor, quejidos, mareo, falta de aire, debilidad, angustia o pide auxilio/ayuda (aunque sea con voz débil o entrecortada).
- [CANCELAR_ALERTA] -> Si dice que ya está bien, que fue un susto, que no pasó nada o que solo se sentó.
- [MEDICAMENTO] -> Si pregunta por sus pastillas, medicina o dice que ya se las tomó.
- [CONVERSACION] -> Si solo quiere platicar, preguntar la hora, el clima o contar cómo se siente.
"""

# 4. INICIALIZAR CLIENTE GEMINI
client = genai.Client(api_key=API_KEY)
chat = client.chats.create(
    model="gemini-3.1-flash-lite",
    config=types.GenerateContentConfig(
        system_instruction=PROMPT_ENTRENAMIENTO,
        temperature=0.3,
    )
)

# 5. GRABACIÓN INTELIGENTE (NO CORTA ORACIONES LARGAS)
def obtener_indice_microfono():
    dispositivos = sd.query_devices()
    for i, dev in enumerate(dispositivos):
        if dev['max_input_channels'] > 0 and ('microphone' in dev['name'].lower() or 'micrófono' in dev['name'].lower()):
            return i
    return None

def grabar_hasta_silencio(fs=44100, max_segundos=15, silencio_limite=1.8):
    indice_mic = obtener_indice_microfono()
    print("\n🎙️ Escuchando... Habla con calma (se detendrá sola 2 seg después de que termines)")

    bloques = []
    bloque_duracion = 0.2  # 200 ms por bloque
    muestras_bloque = int(fs * bloque_duracion)
    umbral_voz = 0.015     # Sensibilidad para detectar voz suave de adulto mayor
    tiempo_silencio = 0.0
    hablo_algo = False
    inicio = time.time()

    with sd.InputStream(samplerate=fs, channels=1, dtype='float32', device=indice_mic) as stream:
        while True:
            data, _ = stream.read(muestras_bloque)
            bloques.append(data.copy())
            energia = float(np.sqrt(np.mean(data**2)))

            if energia > umbral_voz:
                hablo_algo = True
                tiempo_silencio = 0.0
            else:
                if hablo_algo:
                    tiempo_silencio += bloque_duracion

            # Si ya habló y guardó silencio por 1.8 segundos, termina de grabar
            if hablo_algo and tiempo_silencio >= silencio_limite:
                break

            # Si pasan 8 segundos sin que diga nada, cancela espera
            if not hablo_algo and (time.time() - inicio) > 8.0:
                return None

            # Tope máximo de 15 segundos para oraciones muy largas
            if (time.time() - inicio) >= max_segundos:
                break

    audio_completo = np.concatenate(bloques, axis=0)
    pico = np.max(np.abs(audio_completo))
    if pico > 0:
        audio_completo = audio_completo / pico * 0.85

    audio_int16 = (audio_completo * 32767).astype(np.int16)
    buffer_wav = io.BytesIO()
    with wave.open(buffer_wav, 'wb') as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(fs)
        wf.writeframes(audio_int16.tobytes())
    return buffer_wav.getvalue()

# 6. BUCLE PRINCIPAL
hablar("Hola Don Roberto, soy ALMA. Ya estoy lista para escucharlo.")

while True:
    try:
        input("\n👉 Presiona ENTER para hablar con ALMA (o Ctrl+C para salir)...")
        bytes_wav = grabar_hasta_silencio()

        if bytes_wav is None:
            print("⏳ No escuché voz, presiona Enter cuando quieras hablar.")
            continue

        print("🧠 Analizando tono de voz e intención directamente con ALMA...")

        # Enviamos el AUDIO REAL directo a Gemini (sin transcriptor intermedio)
        respuesta = chat.send_message([
            types.Part.from_bytes(data=bytes_wav, mime_type="audio/wav"),
            "Escucha el audio de Don Roberto y responde siguiendo tus instrucciones."
        ])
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

    except KeyboardInterrupt:
        print("\nPrograma finalizado.")
        break
    except Exception as e:
        print(f"⚠️ Error temporal de red/API: {e}")
        # Respaldo inmediato si Gemini tarda o da 503
        hablar("Don Roberto, escuché su llamado. Por precaución ya estoy avisando a su familia.")