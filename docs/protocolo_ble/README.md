# Protocolo BLE de ALMA-Wearable

La app Flutter y el firmware `firmware/esp32_c3/alma_wearable_esp32.ino` deben
mantener estos identificadores:

| Propiedad | Valor |
|---|---|
| Nombre anunciado | `ALMA-Wearable` |
| Servicio | `4fae8f08-0001-42e9-a1b6-661714488330` |
| Característica | `beb5483e-36e1-4688-b7f5-ea07361b26a8` |
| Propiedades | READ, NOTIFY, INDICATE |

El firmware anuncia el nombre en scan response junto al UUID de 128 bits. La
app busca el nombre, descubre el servicio y se suscribe a la característica.
Cada notificación contiene una trama UTF-8:

```text
BPM:72|ACC_X:0.2|ACC_Y:0.5|ACC_Z:9.8|AUDIO:1200|ESTADO:NORMAL
```

Campos requeridos, sensibles a mayúsculas y presentes exactamente una vez:

- `BPM`: entero de 0 a 220; `0` significa que el firmware no tiene una lectura
  válida de pulso.
- `ACC_X`, `ACC_Y`, `ACC_Z`: aceleración en m/s², un decimal en el firmware.
- `AUDIO`: amplitud entera no negativa de la señal del micrófono.
- `ESTADO`: `NORMAL`, `ALERTA_CAIDA` o `PULSO_ANOMALO`.

El firmware envía cada 100 ms mientras hay un cliente conectado. La app rechaza
campos ausentes o repetidos, números no finitos, valores fuera de rango y
estados desconocidos; una trama inválida no sustituye la última lectura válida.
Actualmente no hay delimitador entre notificaciones, checksum, versión de
protocolo ni identificador de dispositivo persistente.

La caída y el pulso fuera de rango se determinan localmente en el ESP32; Gemini
no participa en esas reglas. La app vuelve a comprobar la estructura de datos,
presenta las alertas recibidas y registra eventos BLE en memoria durante la
sesión. No existe aún un endpoint para persistirlos en MariaDB.

## Prueba física

1. Carga el firmware en el ESP32-C3-Zero con las bibliotecas de sensores
   indicadas por el sketch.
2. Verifica en el monitor serie que sensores y publicidad BLE hayan iniciado.
3. En iPhone, concede Bluetooth y abre Inicio para buscar `ALMA-Wearable`.
4. Comprueba conexión, lecturas reales y desconexión apagando la pulsera.
5. Valida impactos y pulso solo con un protocolo de ensayo seguro; no provoques
   caídas ni interpretes estas mediciones como diagnóstico.

Las pruebas unitarias de formato usan una trama conocida y no simulan una
conexión Bluetooth ni sensores físicos.
