#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>

// Pin Definitions
const int MOISTURE_PIN = 34; // Analog pin for Soil Moisture Sensor
const int PUMP_PIN = 26;     // Digital pin for Relay/Pump

// UUIDs (Must match Flutter App)
#define SERVICE_UUID        "4fafc201-1fb5-459e-8fcc-c5c9c331914b"
#define CHAR_MOISTURE_UUID  "beb5483e-36e1-4688-b7f5-ea07361b26a8"
#define CHAR_CONTROL_UUID   "826c0468-6874-4200-8153-29c85522d416"

BLEServer* pServer = NULL;
BLECharacteristic* pMoistureChar = NULL;
BLECharacteristic* pControlChar = NULL;
bool deviceConnected = false;
bool oldDeviceConnected = false;

// Variables
int moistureLevel = 0;
bool pumpState = false;
bool autoMode = false;
int dryThreshold = 30;
int wetThreshold = 80;

// Calibration values
const int AIR_VALUE = 4095;
const int WATER_VALUE = 0;

class MyServerCallbacks: public BLEServerCallbacks {
    void onConnect(BLEServer* pServer) {
      deviceConnected = true;
      Serial.println("Device Connected");
    };

    void onDisconnect(BLEServer* pServer) {
      deviceConnected = false;
      Serial.println("Device Disconnected");
    }
};

class MyCallbacks: public BLECharacteristicCallbacks {
    void onWrite(BLECharacteristic *pCharacteristic) {
      std::string value = pCharacteristic->getValue();

      if (value.length() > 0) {
        // Expecting format: "pump,auto,dry,wet" (e.g., "0,1,30,80")
        String data = String(value.c_str());
        Serial.print("Received: ");
        Serial.println(data);
        
        int firstComma = data.indexOf(',');
        int secondComma = data.indexOf(',', firstComma + 1);
        int thirdComma = data.indexOf(',', secondComma + 1);
        
        if (firstComma > 0 && secondComma > 0 && thirdComma > 0) {
          String pumpStr = data.substring(0, firstComma);
          String autoStr = data.substring(firstComma + 1, secondComma);
          String dryStr = data.substring(secondComma + 1, thirdComma);
          String wetStr = data.substring(thirdComma + 1);
          
          pumpState = (pumpStr.toInt() == 1);
          autoMode = (autoStr.toInt() == 1);
          dryThreshold = dryStr.toInt();
          wetThreshold = wetStr.toInt();
          
          Serial.println("Settings Updated:");
          Serial.print("Pump: "); Serial.println(pumpState);
          Serial.print("Auto: "); Serial.println(autoMode);
          Serial.print("Dry: "); Serial.println(dryThreshold);
          Serial.print("Wet: "); Serial.println(wetThreshold);
        }
      }
    }
};

void setup() {
  Serial.begin(115200);

  pinMode(MOISTURE_PIN, INPUT);
  pinMode(PUMP_PIN, OUTPUT);
  digitalWrite(PUMP_PIN, LOW);

  // Create the BLE Device
  BLEDevice::init("Plant Monitor");

  // Create the BLE Server
  pServer = BLEDevice::createServer();
  pServer->setCallbacks(new MyServerCallbacks());

  // Create the BLE Service
  BLEService *pService = pServer->createService(SERVICE_UUID);

  // Create a BLE Characteristic for Moisture (Read/Notify)
  pMoistureChar = pService->createCharacteristic(
                      CHAR_MOISTURE_UUID,
                      BLECharacteristic::PROPERTY_READ   |
                      BLECharacteristic::PROPERTY_NOTIFY
                    );
  pMoistureChar->addDescriptor(new BLE2902());

  // Create a BLE Characteristic for Control (Write)
  pControlChar = pService->createCharacteristic(
                      CHAR_CONTROL_UUID,
                      BLECharacteristic::PROPERTY_WRITE
                    );
  pControlChar->setCallbacks(new MyCallbacks());

  // Start the service
  pService->start();

  // Start advertising
  BLEAdvertising *pAdvertising = BLEDevice::getAdvertising();
  pAdvertising->addServiceUUID(SERVICE_UUID);
  pAdvertising->setScanResponse(false);
  pAdvertising->setMinPreferred(0x0);
  BLEDevice::startAdvertising();
  Serial.println("Waiting a client connection to notify...");
}

void loop() {
  // Read Sensor
  int rawValue = analogRead(MOISTURE_PIN);
  moistureLevel = map(rawValue, AIR_VALUE, WATER_VALUE, 0, 100);
  moistureLevel = constrain(moistureLevel, 0, 100);

  // Auto Logic
  if (autoMode) {
    if (moistureLevel < dryThreshold && !pumpState) {
      pumpState = true;
      Serial.println("Auto: Pump ON");
    } else if (moistureLevel > wetThreshold && pumpState) {
      pumpState = false;
      Serial.println("Auto: Pump OFF");
    }
  }

  // Apply Pump State
  digitalWrite(PUMP_PIN, pumpState ? HIGH : LOW);

  // Notify Moisture Level
  if (deviceConnected) {
    String moistureStr = String(moistureLevel);
    pMoistureChar->setValue(moistureStr.c_str());
    pMoistureChar->notify();
  }

  // Disconnection handling
  if (!deviceConnected && oldDeviceConnected) {
      delay(500); 
      pServer->startAdvertising(); 
      Serial.println("start advertising");
      oldDeviceConnected = deviceConnected;
  }
  if (deviceConnected && !oldDeviceConnected) {
      oldDeviceConnected = deviceConnected;
  }
  
  delay(1000); // Loop delay
}
