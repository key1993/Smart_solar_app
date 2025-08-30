import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:location/location.dart';
import 'dart:convert'; // Added for jsonEncode
import 'package:http/http.dart' as http; // Added for http

class LocationSetupPage extends StatefulWidget {
  @override
  _LocationSetupPageState createState() => _LocationSetupPageState();
}

class _LocationSetupPageState extends State<LocationSetupPage> {
  bool _isLoading = false;
  bool _locationDetected = false;
  double _latitude = 0.0;
  double _longitude = 0.0;

  @override
  void initState() {
    super.initState();
    _detectLocation();
  }

  Future<void> _detectLocation() async {
    setState(() {
      _isLoading = true;
    });

    Location location = Location();
    bool serviceEnabled;
    PermissionStatus permissionGranted;
    LocationData locationData;

    try {
      // Check if location service is enabled
      serviceEnabled = await location.serviceEnabled();
      if (!serviceEnabled) {
        serviceEnabled = await location.requestService();
        if (!serviceEnabled) {
          setState(() {
            _isLoading = false;
          });
          return;
        }
      }

      // Check if permission is granted
      permissionGranted = await location.hasPermission();
      if (permissionGranted == PermissionStatus.denied) {
        permissionGranted = await location.requestPermission();
        if (permissionGranted != PermissionStatus.granted) {
          setState(() {
            _isLoading = false;
          });
          return;
        }
      }

      // Get location
      locationData = await location.getLocation();

      setState(() {
        _latitude = locationData.latitude ?? 0.0;
        _longitude = locationData.longitude ?? 0.0;
        _locationDetected = _latitude != 0.0 || _longitude != 0.0;
        _isLoading = false;
      });
    } catch (e) {
      print('Error detecting location: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _saveLocationAndContinue() async {
    if (!_locationDetected) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Please detect your location first'))
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();

      // Save location data
      await prefs.setDouble('location_latitude', _latitude);
      await prefs.setDouble('location_longitude', _longitude);

      // THIS IS THE KEY LINE THAT WAS MISSING OR NOT WORKING PROPERLY
      // Make sure to set location_setup_completed to true
      await prefs.setBool('location_setup_completed', true);

      print("DEBUG: Location setup completed flag set to TRUE");

      // Send registration data to the API endpoint
      print("DEBUG: Sending registration data to API...");
      final apiSuccess = await _sendRegistrationDataToAPI();

      if (apiSuccess) {
        print("DEBUG: API call successful, proceeding to dashboard");
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Registration data sent successfully!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      } else {
        print("DEBUG: API call failed, but continuing to dashboard");
        // Show warning message but don't block navigation
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('⚠️ Registration data could not be sent, but you can continue'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
      }

      // Navigate to dashboard
      Navigator.pushReplacementNamed(context, '/dashboard');
    } catch (e) {
      print('Error saving location: $e');
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving location data'))
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Location Setup'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Location Detection',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 16),
            Text(
              'To optimize your solar performance calculations, we need your location data.',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade700,
              ),
            ),
            SizedBox(height: 32),

            if (_isLoading)
              Center(child: CircularProgressIndicator())
            else if (_locationDetected)
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 48,
                        color: Colors.green,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Location Detected',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Latitude: ${_latitude.toStringAsFixed(6)}',
                        style: TextStyle(fontSize: 16),
                      ),
                      Text(
                        'Longitude: ${_longitude.toStringAsFixed(6)}',
                        style: TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                ),
              )
            else
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Icon(
                        Icons.location_off,
                        size: 48,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Location Not Detected',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 16),
                      ElevatedButton.icon(
                        icon: Icon(Icons.my_location),
                        label: Text('Detect My Location'),
                        onPressed: _detectLocation,
                      ),
                    ],
                  ),
                ),
              ),

            Spacer(),

            ElevatedButton(
              onPressed: _locationDetected ? _saveLocationAndContinue : null,
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Theme.of(context).primaryColor,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
              ),
              child: Text('CONTINUE TO DASHBOARD'),
            ),
          ],
        ),
      ),
    );
  }

  /// Sends registration data to the cleaning reservation API endpoint
  Future<bool> _sendRegistrationDataToAPI() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Gather all required data
      final fullName = prefs.getString('registered_full_name') ?? '';
      final phone = prefs.getString('registered_phone') ?? '';
      final haUrl = prefs.getString('ha_url') ?? '';
      final haToken = prefs.getString('ha_token') ?? '';

      if (fullName.isEmpty || phone.isEmpty || haUrl.isEmpty || haToken.isEmpty) {
        print('ERROR: Missing required registration data');
        return false;
      }

      // Format location data
      final location = '${_latitude.toStringAsFixed(6)},${_longitude.toStringAsFixed(6)}';

      // Format current date
      final signupDate = DateTime.now().toIso8601String().split('T')[0]; // YYYY-MM-DD format

      final registrationData = {
        'full_name': fullName,
        'signup_date': signupDate,
        'phone': phone,
        'location': location,
        'system_type': 'Solar Panel System',
        'ha_url': haUrl,
        'ha_token': haToken,
        'subscription_type': 'monthly',
      };

      print('DEBUG: Sending registration data to API: ${_sanitizeDataForLogging(registrationData)}');

      // Send to your API endpoint
      final response = await http.post(
        Uri.parse('https://cleaning-reservation.onrender.com/register_client'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(registrationData),
      ).timeout(Duration(seconds: 15));

      if (response.statusCode == 200 || response.statusCode == 201) {
        print('✅ Registration data successfully sent to cleaning reservation API');
        print('Response: ${response.body}');
        return true;
      } else {
        print('⚠️ Failed to send registration data. Status: ${response.statusCode}');
        print('Response body: ${response.body}');
        return false;
      }
    } catch (e) {
      print('ERROR: Exception while sending registration data: $e');
      return false;
    }
  }

  /// Sanitizes data for logging (hides sensitive information)
  Map<String, dynamic> _sanitizeDataForLogging(Map<String, dynamic> data) {
    final sanitized = Map<String, dynamic>.from(data);
    if (sanitized.containsKey('ha_token') && sanitized['ha_token'].toString().isNotEmpty) {
      final token = sanitized['ha_token'].toString();
      sanitized['ha_token'] = '${token.substring(0, 8)}...${token.substring(token.length - 4)}';
    }
    return sanitized;
  }
}