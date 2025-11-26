import 'dart:async';
import 'dart:convert';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PlantService {
  // Singleton
  static final PlantService _instance = PlantService._internal();
  factory PlantService() => _instance;
  PlantService._internal();

  // UUIDs for BLE Service and Characteristics
  // These must match the ESP32 code
  final String SERVICE_UUID = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
  final String CHAR_MOISTURE_UUID = "beb5483e-36e1-4688-b7f5-ea07361b26a8";
  final String CHAR_CONTROL_UUID = "826c0468-6874-4200-8153-29c85522d416";

  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _moistureChar;
  BluetoothCharacteristic? _controlChar;

  StreamController<int> _moistureController = StreamController<int>.broadcast();
  Stream<int> get moistureStream => _moistureController.stream;

  StreamController<BluetoothConnectionState> _stateController =
      StreamController<BluetoothConnectionState>.broadcast();
  Stream<BluetoothConnectionState> get stateStream => _stateController.stream;

  Future<void> init() async {
    // Check if bluetooth is supported/on
    if (await FlutterBluePlus.isSupported == false) {
      print("Bluetooth not supported");
      return;
    }
  }

  Future<void> startScan() async {
    // Listen to scan results
    await FlutterBluePlus.startScan(
      timeout: const Duration(seconds: 5),
      androidUsesFineLocation: true,
    );
  }

  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;

  Future<void> stopScan() async {
    await FlutterBluePlus.stopScan();
  }

  Future<void> connect(BluetoothDevice device) async {
    try {
      await device.connect(
        license: License.free,
        timeout: const Duration(seconds: 15),
      );
      _connectedDevice = device;

      // Discover services
      List<BluetoothService> services = await device.discoverServices();
      for (var service in services) {
        if (service.uuid.toString() == SERVICE_UUID) {
          for (var char in service.characteristics) {
            if (char.uuid.toString() == CHAR_MOISTURE_UUID) {
              _moistureChar = char;
              await _moistureChar!.setNotifyValue(true);
              _moistureChar!.lastValueStream.listen((value) {
                // Assuming value is sent as a single byte or string
                if (value.isNotEmpty) {
                  // If it's a string representation
                  try {
                    String s = utf8.decode(value);
                    _moistureController.add(int.parse(s));
                  } catch (e) {
                    // If it's raw bytes (uint8)
                    _moistureController.add(value[0]);
                  }
                }
              });
            } else if (char.uuid.toString() == CHAR_CONTROL_UUID) {
              _controlChar = char;
            }
          }
        }
      }

      // Listen to connection state
      device.connectionState.listen((state) {
        _stateController.add(state);
        if (state == BluetoothConnectionState.disconnected) {
          _connectedDevice = null;
          _moistureChar = null;
          _controlChar = null;
        }
      });
    } catch (e) {
      print("Connection Error: $e");
      rethrow;
    }
  }

  Future<void> disconnect() async {
    if (_connectedDevice != null) {
      await _connectedDevice!.disconnect();
    }
  }

  Future<void> sendSettings(bool pump, bool auto, int dry, int wet) async {
    if (_controlChar == null) return;

    // Format: "pump,auto,dry,wet" (e.g., "0,1,30,80")
    String data = "${pump ? 1 : 0},${auto ? 1 : 0},$dry,$wet";

    await _controlChar!.write(utf8.encode(data));
  }

  // Shared Preferences for local persistence
  Future<void> saveLocalSettings(bool auto, int dry, int wet) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_mode', auto);
    await prefs.setInt('dry_threshold', dry);
    await prefs.setInt('wet_threshold', wet);
  }

  Future<Map<String, dynamic>> getLocalSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'auto_mode': prefs.getBool('auto_mode') ?? false,
      'dry_threshold': prefs.getInt('dry_threshold') ?? 30,
      'wet_threshold': prefs.getInt('wet_threshold') ?? 80,
    };
  }
}
