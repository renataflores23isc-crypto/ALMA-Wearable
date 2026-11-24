# ALMA-Wearable
### Sistema inteligente de monitoreo y asistencia para personas adultas mayores

## 📌 Descripción del proyecto

ALMA-Wearable es un proyecto tecnológico que propone desarrollar un sistema inteligente de monitoreo y asistencia para personas adultas mayores mediante una pulsera sensorizada y una aplicación móvil dirigida a sus cuidadores.

El sistema busca contribuir a la seguridad y el bienestar de las personas adultas mayores mediante la recopilación de información de sensores, la identificación de posibles situaciones anormales y el envío de alertas al cuidador.

La propuesta contempla comunicación inalámbrica entre la pulsera y la aplicación móvil, así como mecanismos de interacción mediante voz.

## 🎯 Objetivo general

Desarrollar un sistema de monitoreo y asistencia que permita supervisar determinadas condiciones de una persona adulta mayor mediante una pulsera sensorizada y una aplicación móvil, facilitando la detección de posibles emergencias y la comunicación con sus cuidadores.

## ⚙️ Tecnologías y herramientas

| Tecnología | Uso |
|---|---|
| Flutter | Desarrollo de la aplicación móvil |
| Dart | Lenguaje de programación de la aplicación |
| ESP32-C3-Zero | Microcontrolador de la pulsera |
| Arduino IDE | Desarrollo del firmware |
| MySQL | Gestión de la base de datos propuesta |
| Bluetooth Low Energy (BLE) | Comunicación entre pulsera y aplicación |
| Figma | Diseño de interfaces |
| Git y GitHub | Control de versiones y colaboración |

## 🔩 Componentes de hardware

Los componentes contemplados para el prototipo son:

- ESP32-C3-Zero: microcontrolador principal.
- MAX30102: sensor de frecuencia cardíaca y estimación de saturación de oxígeno.
- MPU6050: acelerómetro y giroscopio para detectar movimientos e impactos.
- INMP441: micrófono digital.
- MAX98357A: amplificador de audio.
- Altavoz de 8 Ω y 1 W.
- Batería LiPo de 3.7 V y 650 mAh.
- Módulo TP4056: módulo de carga de batería.

*Los componentes y su integración física se encuentran sujetos a pruebas y validación durante el desarrollo del prototipo.*

## 📱 Aplicación móvil

La aplicación se desarrolla utilizando Flutter y contempla las siguientes secciones:

1. **Inicio:** consulta el perfil al backend, muestra el estado BLE/lecturas y ofrece voz, GPS y acceso al contacto de emergencia. Los datos no disponibles se indican como tales.
2. **Historial:** combina eventos del backend con eventos BLE de la sesión actual.
3. **Alertas:** consulta alertas pendientes y permite abrir la aplicación externa de llamadas o WhatsApp.
4. **Ajustes:** permite configurar temporalmente el teléfono del cuidador y consultar el estado de Gemini y BLE.

La interfaz gráfica fue diseñada previamente en Figma. Se busca conservar el diseño establecido durante su implementación.

La primera etapa de desarrollo está orientada a iOS.

El inicio solicita registrar o iniciar sesión como cuidador. El backend usa las
tablas existentes `cuidadores`, `adultos_mayores` y `cuidadores_adultos`, y
requiere autenticación para consultar perfiles e historial. No se modificó el
esquema MariaDB. El token de sesión se conserva en almacenamiento seguro del
dispositivo; revisa [app/README.md](app/README.md) para configurar XAMPP, probar
el registro y conocer las medidas de seguridad pendientes para producción.

La escucha de voz inicia solo cuando el usuario toca el control de micrófono; no
hay escucha permanente ni escucha en segundo plano. La clasificación local de
frases y las alertas de sensores no dependen de Gemini. Una llamada o mensaje no
se considera enviado hasta que la persona confirma la acción en la app externa.
Consulta [app/README.md](app/README.md) para los comandos de prueba, parámetros
`--dart-define` y limitaciones.

## 📡 Comunicación Bluetooth LE

La app Flutter y el firmware implementan comunicación Bluetooth Low Energy
(BLE), pendiente de validación física con la pulsera.

**Nombre de dispositivo:**
`ALMA-Wearable`

**UUID del servicio:**
`4fae8f08-0001-42e9-a1b6-661714488330`

**UUID de la característica:**
`beb5483e-36e1-4688-b7f5-ea07361b26a8`

**Propiedades de la característica:**
- READ
- NOTIFY
- INDICATE

**Ejemplo de estructura de datos:**

```text
BPM:72|ACC_X:0.2|ACC_Y:0.5|ACC_Z:9.8|AUDIO:1200|ESTADO:NORMAL
```

Los datos contemplados son:

| Campo | Descripción |
|---|---|
| BPM | Frecuencia cardíaca |
| ACC_X | Aceleración en eje X |
| ACC_Y | Aceleración en eje Y |
| ACC_Z | Aceleración en eje Z |
| AUDIO | Nivel de amplitud de audio |
| ESTADO | Estado general detectado |

Estados contemplados:
- NORMAL
- ALERTA_CAIDA
- PULSO_ANOMALO

*La estructura y los parámetros de detección corresponden a una implementación preliminar y deberán validarse mediante pruebas.*

El sketch anuncia el nombre del wearable en scan response. Los campos BLE se
validan en Flutter; las tramas incompletas o fuera de rango se descartan.
Consulta [docs/protocolo_ble/README.md](docs/protocolo_ble/README.md) para el
detalle del protocolo.

## 📂 Estructura del repositorio

```text
ALMA-Wearable/
│
├── app/
│   ├── android/
│   ├── ios/
│   ├── lib/
│   │   ├── models/
│   │   ├── screens/
│   │   ├── services/
│   │   ├── theme/
│   │   └── widgets/
│   ├── test/
│   └── pubspec.yaml
│
├── database/
│
├── designs/
│
├── docs/
│   ├── arquitectura/
│   ├── componentes/
│   └── protocolo_ble/
│
├── firmware/
│   └── esp32_c3/
│
└── README.md
```

## 🚀 Configuración del entorno de desarrollo

### Requisitos

- Git.
- Flutter SDK.
- Dart SDK (incluido con Flutter).
- Visual Studio Code.
- Extensiones de Flutter y Dart para VS Code.
- Xcode para compilar y ejecutar la aplicación de forma nativa en iOS.
- Android Studio y Android SDK si se desea desarrollar o probar en Android.

### 1. Clonar el repositorio

```bash
git clone https://github.com/renataflores23isc-crypto/ALMA-Wearable.git
```

### 2. Entrar al directorio de la aplicación

```bash
cd ALMA-Wearable/app
```

### 3. Instalar dependencias

```bash
flutter pub get
```

### 4. Ejecutar la aplicación

Para ejecutarla en Google Chrome:

```bash
flutter run -d chrome
```

Para consultar los dispositivos disponibles:

```bash
flutter devices
```

Para verificar el proyecto:

```bash
flutter analyze
```

**Nota:** Para compilar y ejecutar la versión nativa de iOS es necesario utilizar macOS con Xcode.

## 🌿 Colaboración y control de versiones

El proyecto utiliza Git y GitHub para facilitar el trabajo colaborativo.

Se recomienda trabajar mediante ramas independientes para evitar modificar directamente el código principal.

### Ramas sugeridas

- `main`: versión principal y estable del proyecto.
- `develop`: integración de avances.
- `feature/app`: nuevas funcionalidades de la aplicación.
- `feature/firmware`: desarrollo del firmware.
- `feature/database`: desarrollo de la base de datos.
- `feature/ble`: integración de comunicación Bluetooth.

### Flujo de trabajo recomendado

1. Actualizar la rama de trabajo.
2. Crear una rama para la funcionalidad.
3. Realizar los cambios correspondientes.
4. Comprobar que el código funcione.
5. Guardar los cambios mediante un commit.
6. Subir la rama al repositorio.
7. Integrar los cambios mediante un Pull Request.

Ejemplo:

```bash
git checkout develop
git pull origin develop

git checkout -b feature/nueva-funcionalidad

git add .
git commit -m "feat: descripción del cambio"

git push -u origin feature/nueva-funcionalidad
```

## 📊 Estado actual del proyecto

| Área | Estado |
|---|---|
| Diseño de interfaces en Figma | Completado |
| Creación del proyecto Flutter | Completado |
| Configuración inicial de la aplicación | Implementada; validar en dispositivos |
| Interfaces y navegación | Implementadas; con pruebas automatizadas |
| Integración BLE app/firmware | Implementada; pendiente de validar físicamente |
| Detección local en firmware | Implementada de forma preliminar; requiere calibración |
| Backend PHP/MariaDB | Endpoints de perfil e historial existentes; requiere servidor disponible |
| Voz, GPS y contacto | Flujo en primer plano implementado; requiere permisos y pruebas en iPhone |
| Pruebas físicas del prototipo | Pendientes con pulsera, sensores y iPhone |

## 🔮 Desarrollo futuro

Pendientes para preparar una versión de campo:

- Probar en iPhone el ciclo BLE, reconexión manual, notificaciones y permisos.
- Calibrar detección de caídas/pulso y verificar los sensores con procedimientos
  seguros; el firmware todavía no calcula SpO₂.
- Añadir una API autenticada para persistir alertas BLE y controlar su atención.
- Validar despliegue TLS, autenticación y controles de acceso del backend.
- Proteger la clave Gemini tras un backend antes de distribuir la app.

## ⚠️ Consideraciones

ALMA-Wearable es un prototipo académico en desarrollo. Sus funciones de monitoreo y detección no constituyen un diagnóstico médico ni sustituyen la atención profesional, la supervisión humana o los servicios de emergencia.

Los datos y alertas deberán someterse a pruebas y validaciones antes de considerar su utilización en situaciones reales.

## 👩‍💻 Equipo de desarrollo

Proyecto desarrollado como parte de la carrera de Ingeniería en Sistemas Computacionales.

**Repositorio:**  
https://github.com/renataflores23isc-crypto/ALMA-Wearable

---

*ALMA-Wearable — Tecnología para el cuidado y acompañamiento de las personas adultas mayores.*
