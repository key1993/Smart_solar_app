import 'package:flutter/material.dart';
import '../models/solar_system_config.dart';
import '../service/home_assistant_service.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class SolarConfigTestPage extends StatefulWidget {
  @override
  _SolarConfigTestPageState createState() => _SolarConfigTestPageState();
}

class _SolarConfigTestPageState extends State<SolarConfigTestPage> {
  String _logOutput = "";
  bool _isSending = false;

  void _log(String message) {
    print(message); // Print to console
    setState(() {
      _logOutput += "$message\n"; // Also display in UI
    });
  }

  Future<void> _testSendConfig() async {
    setState(() {
      _isSending = true;
      _logOutput = ""; // Clear previous logs
    });

    _log("Starting solar config test...");
    _log("HA URL: ${HomeAssistantService.baseUrl}");
    _log("Has Token: ${HomeAssistantService.accessToken.isNotEmpty ? 'Yes' : 'No'}");

    try {
      // Create test configuration
      final config = SolarSystemConfig(
        systemType: "On-Grid",
        panelBrand: "Philadelphia Solar",
        panelModel: "Philadelphia Solar 550W (550W)",
        panelCount: 26,
        inverterBrand: "Sungrow",
        inverterModel: "SG10KTL-M (10kW)",
        tiltAngle: 17.0,
        azimuth: 175.0,
        location: {
          'latitude': 35.0,
          'longitude': -110.0,
        },
      );

      _log("Created test config object");

      // CHANGE #1: Create the JSON string once and store it
      final configJson = jsonEncode(config.toJson());
      _log("Config JSON: $configJson");

      // Try direct HTTP request to update input_text entity
      _log("Sending direct HTTP request to update input_text...");

      final url = Uri.parse('${HomeAssistantService.baseUrl}/api/services/input_text/set_value');
      final headers = HomeAssistantService.authHeaders;

      // CHANGE #2: Use the configJson string directly here (not wrapped in another jsonEncode)
      final body = jsonEncode({
        'entity_id': 'input_text.solar_system_config',
        'value': configJson  // Don't jsonEncode again!
      });

      _log("URL: $url");
      _log("Headers: ${headers.toString()}");
      _log("Request body length: ${body.length} chars");

      try {
        _log("Sending POST request...");
        final response = await http.post(
          url,
          headers: headers,
          body: body,
        );

        _log("Response status code: ${response.statusCode}");
        _log("Response body: ${response.body}");

        if (response.statusCode == 200 || response.statusCode == 201) {
          _log("SUCCESS! Configuration sent.");
        } else {
          _log("FAILED! Configuration not sent.");
        }
      } catch (e) {
        _log("HTTP ERROR: $e");
      }

    } catch (e) {
      _log("GENERAL ERROR: $e");
    } finally {
      setState(() {
        _isSending = false;
      });
    }
  }














  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Solar Config Test'),
      ),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton(
              onPressed: _isSending ? null : _testSendConfig,
              child: _isSending
                  ? CircularProgressIndicator(color: Colors.white)
                  : Text('Test Send Solar Config'),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 12),
              ),
            ),
            SizedBox(height: 20),
            Text('Log Output:', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Expanded(
              child: Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    _logOutput.isEmpty ? "No logs yet..." : _logOutput,
                    style: TextStyle(
                      color: Colors.greenAccent,
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}