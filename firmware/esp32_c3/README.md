# Firmware ESP32-C3-Zero

Sketch: `alma_wearable_esp32.ino`.

El sketch anuncia el dispositivo BLE `ALMA-Wearable` y publica el protocolo
documentado en [docs/protocolo_ble/README.md](../../docs/protocolo_ble/README.md).
Se habilitó el scan response para que el nombre y el UUID del servicio puedan
ser descubiertos por la app.

## Alcance implementado

- MPU6050: aceleración en m/s² y aviso local por magnitud superior a 22 m/s².
- MAX30102: promedio de pulso y aviso local fuera de 45–130 BPM con señal
  infrarroja detectada.
- INMP441: nivel de amplitud; no se transmite ni transcribe audio.
- MAX98357A: tonos de inicio y alerta.
- BLE: notificación de los campos BPM, aceleración, audio y estado cada 100 ms
  mientras la app está conectada.

El firmware actual no calcula ni transmite SpO₂, no procesa voz ni se conecta a
Gemini. La ausencia de señal del sensor de pulso produce `BPM:0`. Las reglas,
umbrales, pines y lecturas requieren validación con la placa y sensores reales;
no son un sistema médico validado.

## Pruebas pendientes con hardware

Instala en Arduino IDE las bibliotecas MAX30105 y heartRate compatibles con el
sketch, selecciona el perfil ESP32-C3-Zero y revisa el monitor serie. Confirma
las asignaciones de pines del archivo antes de energizar el circuito. Después
prueba escaneo, servicio, característica y notificaciones con un iPhone; la
compilación Dart y los tests Flutter no verifican el firmware ni la electrónica.
