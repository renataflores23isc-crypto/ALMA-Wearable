# Aplicación ALMA-Wearable

## Verificación local

Desde PowerShell, en `C:\xampp\htdocs\ALMA-Wearable\app`:

```powershell
flutter analyze
flutter test
flutter devices
```

`flutter pub get` solo es necesario si cambian las dependencias o si Flutter
indica que falta resolver paquetes.

## Ejecución para pruebas

La clave se recibe únicamente al iniciar Flutter; no la escribas en archivos
Dart ni en la pantalla de Ajustes. En PowerShell:

```powershell
$env:GEMINI_API_KEY = Read-Host "Clave Gemini para pruebas"
$env:ALMA_CAREGIVER_PHONE = Read-Host "Teléfono del cuidador con código de país"
$apiHost = Read-Host "IP IPv4 del equipo con XAMPP"
$apiBase = "http://${apiHost}/ALMA-Wearable/backend/api"
flutter run -d <ID-del-dispositivo> `
  "--dart-define=GEMINI_API_KEY=$env:GEMINI_API_KEY" `
  "--dart-define=ALMA_CAREGIVER_PHONE=$env:ALMA_CAREGIVER_PHONE" `
  "--dart-define=ALMA_API_BASE_URL=$apiBase"
```

Sustituye `<ID-del-dispositivo>` por un identificador mostrado por
`flutter devices`. El iPhone y el equipo XAMPP deben poder comunicarse en la
misma red; permite el acceso al puerto HTTP del equipo en el firewall. En un
simulador que comparta el host se puede omitir `ALMA_API_BASE_URL` y se usa
`http://localhost/ALMA-Wearable/backend/api`.

La app muestra un estado claro si `GEMINI_API_KEY` no está definida. La
clasificación local de frases de emergencia y sus respuestas breves siguen
disponibles sin Gemini; las respuestas de conversación quedan limitadas al
respaldo local. Gemini recibe el texto reconocido por el sistema operativo, no
una transmisión de audio.

`--dart-define` sirve solo para pruebas: la clave queda incluida en el binario
de la app y no es almacenamiento seguro. Una versión distribuida debe invocar
Gemini desde un backend propio y nunca exponer la clave de servidor en Flutter.

## Registro de cuidador y adulto mayor

El esquema revisado de `db_alma_wearable` ya contiene `cuidadores`,
`adultos_mayores` y `cuidadores_adultos`; esta implementación no modifica ni
duplica tablas. Importa el SQL existente solo si la base de datos aún no está
creada. Configura MariaDB en `backend/config/database.php` para que coincidan
los parámetros del XAMPP instalado (el archivo actual apunta al puerto `3307`).

En Inicio de ALMA:

1. Registra nombre, teléfono, correo y contraseña del cuidador, y nombre del
   adulto mayor. La fecha de nacimiento y el teléfono del adulto mayor son
   opcionales.
2. El correo único evita registrar dos veces la misma cuenta. Si ya existe,
   usa **Iniciar sesión**.
3. La app almacena el token de sesión en almacenamiento seguro del dispositivo,
   vuelve a consultar el perfil al abrirse y muestra un botón para reintentar si
   el backend no está disponible. No presenta el formulario de registro ante un
   error de red como si no existiera una cuenta.
4. Perfil permite revisar y actualizar los datos permitidos del cuidador y del
   adulto mayor.

El endpoint existente `adultos_mayores.php` procesa `POST?action=register`
(alta transaccional de cuidador, adulto y relación), `POST?action=login`,
`GET?action=me` y las actualizaciones autenticadas. `eventos.php` y las
consultas de adultos requieren `Authorization: Bearer <sesión>` y verifican
la relación del cuidador antes de devolver datos. Las contraseñas se guardan
con `password_hash()` y se validan con `password_verify()`. Las sesiones PHP
expiran a los 30 días; no se almacena la contraseña en el teléfono.

ALMA recibe el nombre del perfil al iniciar la pantalla principal. Gemini
recibe únicamente el nombre de pila para tratamiento y el texto reconocido
necesario para responder; sin perfil, el saludo es neutral. La clasificación
local y las categorías de emergencia no dependen de Gemini.

Esta autenticación protege el acceso por cuenta, pero el XAMPP de desarrollo
debe exponerse solo en una red de pruebas confiable: HTTP no cifra el token.
Antes de producción se requiere HTTPS, un usuario MariaDB de privilegios
mínimos (el `root` local de `database.php` no es adecuado), limitación de
intentos de inicio de sesión, manejo de revocación/rotación de sesiones y
revisión de permisos/autorización. No hay migración SQL para aplicar.

## Voz, privacidad y alertas

- La escucha se inicia al tocar **Hablar con ALMA** y se detiene por el tiempo
  límite del sistema o por el usuario. No existe escucha permanente ni
  procesamiento de voz en segundo plano en iOS.
- iOS solicita permisos de micrófono, reconocimiento de voz, Bluetooth y
  ubicación cuando se usan esas funciones.
- Las frases reconocidas se clasifican localmente para detectar caídas,
  solicitudes de ayuda, cancelación verbal, medicamentos y conversación. La
  detección física de caída/pulso permanece en el firmware.
- La app no envía automáticamente un mensaje, llamada ni notificación. Abre
  WhatsApp o la aplicación telefónica y requiere que el cuidador confirme la
  acción. Si no hay GPS, el texto lo indica y no inventa coordenadas.
- El historial combina eventos consultados al backend con eventos BLE locales
  de la sesión actual; el backend no ofrece una API móvil para persistirlos.

## BLE del prototipo

La app y firmware usan el nombre `ALMA-Wearable`, servicio
`4fae8f08-0001-42e9-a1b6-661714488330` y característica de notificación
`beb5483e-36e1-4688-b7f5-ea07361b26a8`. El formato de trama y campos están
documentados en [docs/protocolo_ble/README.md](../docs/protocolo_ble/README.md).

La validación de Dart y las pruebas automatizadas no sustituyen una prueba
física con iPhone, pulsera, sensores, permisos concedidos, GPS y backend
accesible. Para compilar o ejecutar iOS se requiere macOS con Xcode; este
proyecto no contiene un módulo Android completo.
