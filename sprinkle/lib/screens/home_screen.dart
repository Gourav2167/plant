import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../providers/plant_provider.dart';
import '../services/plant_service.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final plant = Provider.of<PlantProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Text(
          'Plant Monitor (BLE)',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(
              plant.isConnected
                  ? Icons.bluetooth_connected
                  : Icons.bluetooth_disabled,
              color: plant.isConnected ? Colors.blueAccent : Colors.grey,
            ),
            onPressed: () {
              _showScanDialog(context, plant);
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (!plant.isConnected)
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.redAccent),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning, color: Colors.redAccent),
                      const SizedBox(width: 10),
                      Text(
                        "Not Connected to Plant",
                        style: GoogleFonts.outfit(color: Colors.white),
                      ),
                    ],
                  ),
                ),

              // Moisture Gauge
              CircularPercentIndicator(
                radius: 120.0,
                lineWidth: 20.0,
                percent: plant.moisture / 100,
                center: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "${plant.moisture}%",
                      style: GoogleFonts.outfit(
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      "Moisture",
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
                progressColor: _getMoistureColor(plant.moisture),
                backgroundColor: Colors.grey[800]!,
                circularStrokeCap: CircularStrokeCap.round,
                animation: true,
                animationDuration: 1000,
              ),
              const SizedBox(height: 40),

              // Status Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatusItem(
                      "Pump",
                      plant.pumpState ? "ON" : "OFF",
                      plant.pumpState ? Colors.greenAccent : Colors.redAccent,
                      Icons.water_drop,
                    ),
                    Container(width: 1, height: 40, color: Colors.grey[700]),
                    _buildStatusItem(
                      "Mode",
                      plant.autoMode ? "AUTO" : "MANUAL",
                      Colors.blueAccent,
                      Icons.settings_suggest,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              // Controls
              Text(
                "Controls",
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),

              // Auto Mode Switch
              SwitchListTile(
                title: Text(
                  "Auto Mode",
                  style: GoogleFonts.outfit(color: Colors.white),
                ),
                subtitle: Text(
                  "Automatically control pump based on thresholds",
                  style: GoogleFonts.outfit(color: Colors.grey, fontSize: 12),
                ),
                value: plant.autoMode,
                onChanged: (val) => plant.setAutoMode(val),
                activeColor: Colors.greenAccent,
                contentPadding: EdgeInsets.zero,
              ),

              // Manual Pump Control
              AnimatedOpacity(
                opacity: plant.autoMode ? 0.5 : 1.0,
                duration: const Duration(milliseconds: 300),
                child: IgnorePointer(
                  ignoring: plant.autoMode,
                  child: Container(
                    width: double.infinity,
                    height: 60,
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    child: ElevatedButton.icon(
                      onPressed: () => plant.togglePump(),
                      icon: Icon(
                        plant.pumpState ? Icons.stop : Icons.play_arrow,
                        color: Colors.black,
                      ),
                      label: Text(
                        plant.pumpState ? "STOP PUMP" : "START PUMP",
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: plant.pumpState
                            ? Colors.redAccent
                            : Colors.greenAccent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Threshold Sliders
              if (plant.autoMode) ...[
                _buildThresholdSlider(
                  "Dry Threshold (Auto Start)",
                  plant.dryThreshold,
                  (val) => plant.setDryThreshold(val),
                  Colors.orangeAccent,
                ),
                const SizedBox(height: 10),
                _buildThresholdSlider(
                  "Wet Threshold (Auto Stop)",
                  plant.wetThreshold,
                  (val) => plant.setWetThreshold(val),
                  Colors.blueAccent,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showScanDialog(BuildContext context, PlantProvider plant) {
    plant.startScan();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(
          "Scan for Devices",
          style: GoogleFonts.outfit(color: Colors.white),
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: StreamBuilder<List<ScanResult>>(
            stream: PlantService().scanResults,
            builder: (context, snapshot) {
              if (!snapshot.hasData)
                return const Center(child: CircularProgressIndicator());
              final results = snapshot.data!;
              return ListView.builder(
                itemCount: results.length,
                itemBuilder: (context, index) {
                  final result = results[index];
                  return ListTile(
                    title: Text(
                      result.device.platformName.isNotEmpty
                          ? result.device.platformName
                          : "Unknown Device",
                      style: GoogleFonts.outfit(color: Colors.white),
                    ),
                    subtitle: Text(
                      result.device.remoteId.toString(),
                      style: GoogleFonts.outfit(color: Colors.grey),
                    ),
                    trailing: ElevatedButton(
                      onPressed: () {
                        plant.connect(result.device);
                        Navigator.pop(context);
                      },
                      child: const Text("Connect"),
                    ),
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusItem(
    String label,
    String value,
    Color color,
    IconData icon,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 5),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.outfit(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildThresholdSlider(
    String label,
    int value,
    Function(int) onChanged,
    Color color,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: GoogleFonts.outfit(color: Colors.white)),
            Text(
              "$value%",
              style: GoogleFonts.outfit(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: color,
            inactiveTrackColor: color.withOpacity(0.2),
            thumbColor: color,
            overlayColor: color.withOpacity(0.2),
          ),
          child: Slider(
            value: value.toDouble(),
            min: 0,
            max: 100,
            divisions: 100,
            onChanged: (val) => onChanged(val.toInt()),
          ),
        ),
      ],
    );
  }

  Color _getMoistureColor(int moisture) {
    if (moisture < 30) return Colors.redAccent;
    if (moisture < 60) return Colors.orangeAccent;
    return Colors.greenAccent;
  }
}
