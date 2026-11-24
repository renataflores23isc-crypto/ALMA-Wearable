#include <Wire.h>
#include <driver/i2s.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <math.h>
#include "MAX30105.h"
#include "heartRate.h"

// ============================================================================
// 1. ASIGNACIÓN DE PINES (ESP32-C3-ZERO)
// ============================================================================
// Bus I2C Compartido (MPU6050 + MAX30102)
#define SDA_PIN 8
#define SCL_PIN 9

// Micrófono I2S (INMP441)
#define MIC_WS   5
#define MIC_SD   6
#define MIC_SCK  4

// Amplificador I2S (MAX98357A + Bocina)
#define SPK_LRC  1
#define SPK_BCLK 2
#define SPK_DIN  3

// Único puerto I2S disponible en ESP32-C3
#define I2S_PORT I2S_NUM_0

// Dirección I2C MPU6050
#define MPU6050_ADDR 0x68

// Servidor Bluetooth Low Energy (BLE)
#define SERVICE_UUID        "4fae8f08-0001-42e9-a1b6-661714488330"
#define CHARACTERISTIC_UUID "beb5483e-36e1-4688-b7f5-ea07361b26a8"

// ============================================================================
// 2. VARIABLES GLOBALES Y OBJETOS
// ============================================================================
BLEServer* pServer = NULL;
BLECharacteristic* pCharacteristic = NULL;
bool deviceConnected = false;

MAX30105 particleSensor;

// --- Frecuencia Cardíaca (MAX30102) ---
const byte RATE_SIZE = 4;
byte rates[RATE_SIZE];
byte rateSpot = 0;
long lastBeat = 0;
float beatsPerMinute = 0;
int beatAvg = 0;

// --- Audio Micrófono ---
const int UMBRAL_RUIDO_AUDIO = 6500;

// --- Audio Bocina ---
float faseTono = 0.0;
const int SAMPLE_RATE_SPK = 16000;

// --- Acelerómetro (MPU6050) ---
float ax = 0.0, ay = 0.0, az = 0.0;
float magnitudAcc = 0.0;

// --- Control de Tiempos y Alertas ---
unsigned long lastSendTime = 0;
const int sendInterval = 100;
String estadoSistema = "NORMAL";
String ultimoTipoAlerta = "NORMAL";
unsigned long tiempoUltimaAlerta = 0;
unsigned long tiempoUltimoTono = 0;
const unsigned long intervaloTonoAlerta = 1000;

class MyServerCallbacks: public BLEServerCallbacks {
    void onConnect(BLEServer* pServer) {
      deviceConnected = true;
      Serial.println("\n[BLE] >>> Dispositivo conectado.");
    };

    void onDisconnect(BLEServer* pServer) {
      deviceConnected = false;
      Serial.println("\n[BLE] >>> Dispositivo desconectado. Reiniciando publicidad...");
      BLEDevice::startAdvertising();
    }
};

// ============================================================================
// 3. FUNCIONES DE GESTIÓN DE AUDIO (COMPARTIENDO I2S_NUM_0)
// ============================================================================
void iniciarMicrofonoI2S() {
  i2s_config_t mic_config = {
    .mode = (i2s_mode_t)(I2S_MODE_MASTER | I2S_MODE_RX),
    .sample_rate = 16000,
    .bits_per_sample = I2S_BITS_PER_SAMPLE_32BIT,
    .channel_format = I2S_CHANNEL_FMT_ONLY_LEFT,
    .communication_format = i2s_comm_format_t(I2S_COMM_FORMAT_STAND_I2S),
    .intr_alloc_flags = 0,
    .dma_buf_count = 4,
    .dma_buf_len = 512,
    .use_apll = false
  };

  i2s_pin_config_t mic_pins = {
    .bck_io_num = MIC_SCK,
    .ws_io_num = MIC_WS,
    .data_out_num = I2S_PIN_NO_CHANGE,
    .data_in_num = MIC_SD
  };

  i2s_driver_install(I2S_PORT, &mic_config, 0, NULL);
  i2s_set_pin(I2S_PORT, &mic_pins);
  i2s_start(I2S_PORT);
}

void reproducirTonoAlerta(float frecuenciaHz, int duracionMs) {
  // 1. Pausar y desinstalar temporalmente el micrófono en I2S_NUM_0
  i2s_stop(I2S_PORT);
  i2s_driver_uninstall(I2S_PORT);

  // 2. Configurar I2S_NUM_0 en modo salida (TX) para el amplificador MAX98357A
  i2s_config_t spk_config = {
    .mode = (i2s_mode_t)(I2S_MODE_MASTER | I2S_MODE_TX),
    .sample_rate = SAMPLE_RATE_SPK,
    .bits_per_sample = I2S_BITS_PER_SAMPLE_16BIT,
    .channel_format = I2S_CHANNEL_FMT_ONLY_LEFT,
    .communication_format = i2s_comm_format_t(I2S_COMM_FORMAT_STAND_I2S),
    .intr_alloc_flags = 0,
    .dma_buf_count = 4,
    .dma_buf_len = 256,
    .use_apll = false
  };

  i2s_pin_config_t spk_pins = {
    .bck_io_num = SPK_BCLK,
    .ws_io_num = SPK_LRC,
    .data_out_num = SPK_DIN,
    .data_in_num = I2S_PIN_NO_CHANGE
  };

  i2s_driver_install(I2S_PORT, &spk_config, 0, NULL);
  i2s_set_pin(I2S_PORT, &spk_pins);
  i2s_start(I2S_PORT);

  // 3. Generar y enviar onda senoidal por la bocina
  int totalMuestras = (SAMPLE_RATE_SPK * duracionMs) / 1000;
  int16_t bufferAudio[128];
  int idx = 0;
  float incrementoFase = (2.0 * PI * frecuenciaHz) / SAMPLE_RATE_SPK;

  for (int i = 0; i < totalMuestras; i++) {
    bufferAudio[idx++] = (int16_t)(sin(faseTono) * 12000);
    faseTono += incrementoFase;
    if (faseTono >= 2.0 * PI) faseTono -= 2.0 * PI;

    if (idx == 128) {
      size_t bytesEscritos = 0;
      i2s_write(I2S_PORT, bufferAudio, sizeof(bufferAudio), &bytesEscritos, portMAX_DELAY);
      idx = 0;
    }
  }

  // 4. Liberar bocina y restaurar inmediatamente el micrófono
  i2s_stop(I2S_PORT);
  i2s_driver_uninstall(I2S_PORT);
  iniciarMicrofonoI2S();
}

// ============================================================================
// 4. CONFIGURACIÓN INICIAL (SETUP)
// ============================================================================
void setup() {
  Serial.begin(115200);
  delay(1000);

  Serial.println("\n========================================================");
  Serial.println("   ALMA-WEARABLE - SISTEMA COMPLETO (ESP32-C3)          ");
  Serial.println("========================================================");

  // --- A. Bus I2C ---
  Wire.begin(SDA_PIN, SCL_PIN);
  Wire.setClock(400000);

  // --- B. MPU6050 ---
  Wire.beginTransmission(MPU6050_ADDR);
  Wire.write(0x6B);
  Wire.write(0x00);
  if (Wire.endTransmission() == 0) {
    Serial.println("[MPU6050] Listo en 0x68.");
  } else {
    Serial.println("[MPU6050] ERROR de conexion.");
  }

  // --- C. MAX30102 ---
  if (particleSensor.begin(Wire, I2C_SPEED_FAST)) {
    Serial.println("[MAX30102] Listo.");
    particleSensor.setup(0x1F, 4, 2, 400, 411, 4096);
  } else {
    Serial.println("[MAX30102] ERROR de conexion.");
  }

  // --- D. Iniciar Micrófono I2S y probar Bocina ---
  iniciarMicrofonoI2S();
  Serial.println("[I2S] Microfono y Bocina listos en I2S_NUM_0.");

  // Pitido doble de confirmación al arrancar
  reproducirTonoAlerta(880.0, 120);
  delay(80);
  reproducirTonoAlerta(1174.6, 150);

  // --- E. Servidor BLE ---
  BLEDevice::init("ALMA-Wearable");
  pServer = BLEDevice::createServer();
  pServer->setCallbacks(new MyServerCallbacks());

  BLEService *pService = pServer->createService(SERVICE_UUID);
  pCharacteristic = pService->createCharacteristic(
                      CHARACTERISTIC_UUID,
                      BLECharacteristic::PROPERTY_READ   |
                      BLECharacteristic::PROPERTY_NOTIFY |
                      BLECharacteristic::PROPERTY_INDICATE
                    );

  pCharacteristic->addDescriptor(new BLE2902());
  pService->start();

  BLEAdvertising *pAdvertising = BLEDevice::getAdvertising();
  pAdvertising->addServiceUUID(SERVICE_UUID);
  pAdvertising->setScanResponse(true);
  pAdvertising->setMinPreferred(0x0);
  BLEDevice::startAdvertising();

  Serial.println("[BLE] Activo como 'ALMA-Wearable'.");
  Serial.println("========================================================\n");
}

// ============================================================================
// 5. BUCLE PRINCIPAL (LOOP)
// ============================================================================
void loop() {
  // 1. Lectura continua del pulso cardiaco
  long irValue = particleSensor.getIR();

  if (checkForBeat(irValue) == true) {
    long delta = millis() - lastBeat;
    lastBeat = millis();
    beatsPerMinute = 60 / (delta / 1000.0);

    if (beatsPerMinute < 220 && beatsPerMinute > 20) {
      rates[rateSpot++] = (byte)beatsPerMinute;
      rateSpot %= RATE_SIZE;
      beatAvg = 0;
      for (byte x = 0; x < RATE_SIZE; x++) beatAvg += rates[x];
      beatAvg /= RATE_SIZE;
    }
  }

  if (irValue < 50000) {
    beatAvg = 0;
  }

  // 2. Procesamiento, Alertas Sonoras y Envío BLE cada 100ms
  if (millis() - lastSendTime >= sendInterval) {
    lastSendTime = millis();

    // A. Lectura Micrófono
    int32_t maxVal = -32768;
    int32_t minVal = 32767;
    for (int i = 0; i < 64; i++) {
      int32_t sample = 0;
      size_t bytes_read = 0;
      i2s_read(I2S_PORT, &sample, sizeof(sample), &bytes_read, 0);
      if (bytes_read > 0) {
        int16_t audioVal = sample >> 14;
        if (audioVal > maxVal) maxVal = audioVal;
        if (audioVal < minVal) minVal = audioVal;
      }
    }

    int32_t amplitudAudio = maxVal - minVal;
    if (amplitudAudio < UMBRAL_RUIDO_AUDIO) {
      amplitudAudio = 0;
    } else {
      amplitudAudio = amplitudAudio - UMBRAL_RUIDO_AUDIO;
    }

    // B. Lectura Acelerómetro
    Wire.beginTransmission(MPU6050_ADDR);
    Wire.write(0x3B);
    Wire.endTransmission(false);
    Wire.requestFrom(MPU6050_ADDR, 6, true);

    if (Wire.available() == 6) {
      int16_t rawX = Wire.read() << 8 | Wire.read();
      int16_t rawY = Wire.read() << 8 | Wire.read();
      int16_t rawZ = Wire.read() << 8 | Wire.read();

      ax = (float)rawX / 16384.0 * 9.81;
      ay = (float)rawY / 16384.0 * 9.81;
      az = (float)rawZ / 16384.0 * 9.81;
      magnitudAcc = sqrt(ax * ax + ay * ay + az * az);
    }

    // C. Evaluación de Alertas (conserva el tipo real de alerta durante los 3s)
    estadoSistema = "NORMAL";

    if (magnitudAcc > 22.0) {
      ultimoTipoAlerta = "ALERTA_CAIDA";
      tiempoUltimaAlerta = millis();
    } else if (irValue > 50000 && beatAvg > 0) {
      if (beatAvg < 45 || beatAvg > 130) {
        ultimoTipoAlerta = "PULSO_ANOMALO";
        tiempoUltimaAlerta = millis();
      }
    }

    if (millis() - tiempoUltimaAlerta < 3000 && tiempoUltimaAlerta > 0) {
      estadoSistema = ultimoTipoAlerta;
      if (millis() - tiempoUltimoTono >= intervaloTonoAlerta) {
        reproducirTonoAlerta(1400.0, 60);
        tiempoUltimoTono = millis();
      }
    }

    // D. Armar y enviar trama BLE
    String payload = "BPM:" + String(beatAvg) + 
                     "|ACC_X:" + String(ax, 1) + 
                     "|ACC_Y:" + String(ay, 1) + 
                     "|ACC_Z:" + String(az, 1) + 
                     "|AUDIO:" + String(amplitudAudio) + 
                     "|ESTADO:" + estadoSistema;

    if (deviceConnected) {
      pCharacteristic->setValue(payload.c_str());
      pCharacteristic->notify();
    }

    Serial.println(payload);
  }
}