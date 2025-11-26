import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../services/plant_service.dart';

class PlantProvider with ChangeNotifier {
  final PlantService _service = PlantService();

  int _moisture = 0;
  bool _pumpState = false;
  bool _autoMode = false;
  int _dryThreshold = 30;
  int _wetThreshold = 80;

  bool _isScanning = false;
  BluetoothConnectionState _connectionState =
      BluetoothConnectionState.disconnected;

  int get moisture => _moisture;
  bool get pumpState => _pumpState;
  bool get autoMode => _autoMode;
  int get dryThreshold => _dryThreshold;
  int get wetThreshold => _wetThreshold;
  bool get isScanning => _isScanning;
  bool get isConnected =>
      _connectionState == BluetoothConnectionState.connected;

  PlantProvider() {
    _loadLocalSettings();
    _service.moistureStream.listen((val) {
      _moisture = val;
      notifyListeners();
    });

    _service.stateStream.listen((state) {
      _connectionState = state;
      notifyListeners();
    });

    // Listen to scan results to update UI if needed (not strictly needed if we just stream results in UI)
  }

  Future<void> _loadLocalSettings() async {
    final settings = await _service.getLocalSettings();
    _autoMode = settings['auto_mode'];
    _dryThreshold = settings['dry_threshold'];
    _wetThreshold = settings['wet_threshold'];
    notifyListeners();
  }

  void startScan() {
    _isScanning = true;
    _service.startScan();
    notifyListeners();

    // Stop scanning after 5 seconds automatically
    Future.delayed(const Duration(seconds: 5), () {
      _isScanning = false;
      notifyListeners();
    });
  }

  Future<void> connect(BluetoothDevice device) async {
    await _service.connect(device);
    // After connection, sync settings to device
    _syncSettings();
  }

  Future<void> disconnect() async {
    await _service.disconnect();
  }

  void setAutoMode(bool value) {
    _autoMode = value;
    _saveAndSync();
    notifyListeners();
  }

  void togglePump() {
    if (_autoMode) return;
    _pumpState = !_pumpState;
    _saveAndSync();
    notifyListeners();
  }

  void setDryThreshold(int value) {
    _dryThreshold = value;
    _saveAndSync();
    notifyListeners();
  }

  void setWetThreshold(int value) {
    _wetThreshold = value;
    _saveAndSync();
    notifyListeners();
  }

  void _saveAndSync() {
    _service.saveLocalSettings(_autoMode, _dryThreshold, _wetThreshold);
    if (isConnected) {
      _syncSettings();
    }
  }

  void _syncSettings() {
    _service.sendSettings(_pumpState, _autoMode, _dryThreshold, _wetThreshold);
  }
}
