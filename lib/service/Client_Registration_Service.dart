import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_solar_app/service/home_assistant_service.dart';

class ClientRegistrationService {
  static const String REGISTRATION_API_URL = "https://cleaning-reservation.onrender.com/register_client";
  static const String REGISTRATION_COMPLETED_KEY = "client_registration_completed";

  /// Registers the client with the web platform
  /// Returns true if successful, false otherwise
  static Future<bool> registerClient() async {
    try {
      // Check if registration was already completed
      if (await isRegistrationCompleted()) {
        print("DEBUG: Client registration already completed, skipping...");
        return true;
      }

      // Gather all required data
      final registrationData = await _gatherRegistrationData();

      if (registrationData == null) {
        print("ERROR: Failed to gather registration data");
        return false;
      }

      // Make the API call
      final response = await http.post(
        Uri.parse(REGISTRATION_API_URL),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode(registrationData),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        // Mark registration as completed
        await _markRegistrationCompleted();
        print("SUCCESS: Client registered successfully with web platform");
        return true;
      } else {
        print("ERROR: Registration failed with status ${response.statusCode}: ${response.body}");
        return false;
      }
    } catch (e) {
      print("ERROR: Exception during client registration: $e");
      return false;
    }
  }

  /// Gathers all the required data for registration
  static Future<Map<String, dynamic>?> _gatherRegistrationData() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Get user data from SharedPreferences
      final fullName = prefs.getString('registered_full_name') ??
          prefs.getString('user_full_name') ?? '';
      final phone = prefs.getString('registered_phone') ??
          prefs.getString('user_phone') ?? '';

      if (fullName.isEmpty || phone.isEmpty) {
        print("ERROR: Missing user data - fullName: '$fullName', phone: '$phone'");
        return null;
      }

      // Get system type
      final systemType = prefs.getString('solar_system_type') ?? 'Unknown';

      // Get location data
      String location = "0.0,0.0"; // Default fallback
      try {
        final latitude = await HomeAssistantService.getCurrentStateDetails('input_text.solar_system_latitude');
        final longitude = await HomeAssistantService.getCurrentStateDetails('input_text.solar_system_longitude');

        final lat = latitude['raw_state']?.toString() ?? "0.0";
        final lng = longitude['raw_state']?.toString() ?? "0.0";
        location = "$lat,$lng";
      } catch (e) {
        print("WARNING: Could not fetch location from HA, using default: $e");
      }

      // Get HA URL and Token from Home Assistant
      String haUrl = '';
      String haToken = '';

      try {
        final haUrlState = await HomeAssistantService.getCurrentStateDetails('input_text.ha_url');
        final haTokenState = await HomeAssistantService.getCurrentStateDetails('input_text.ha_token');

        haUrl = haUrlState['raw_state']?.toString() ?? '';
        haToken = haTokenState['raw_state']?.toString() ?? '';

        // Fallback to SharedPreferences if HA entities are not available
        if (haUrl.isEmpty || haToken.isEmpty) {
          haUrl = prefs.getString('ha_url') ?? '';
          haToken = prefs.getString('ha_token') ?? '';
        }
      } catch (e) {
        print("WARNING: Could not fetch HA credentials from entities, using SharedPreferences: $e");
        haUrl = prefs.getString('ha_url') ?? '';
        haToken = prefs.getString('ha_token') ?? '';
      }

      if (haUrl.isEmpty || haToken.isEmpty) {
        print("ERROR: Missing HA credentials - haUrl: '$haUrl', haToken length: ${haToken.length}");
        return null;
      }

      // Format current date
      final signupDate = DateTime.now().toIso8601String().split('T')[0]; // YYYY-MM-DD format

      final registrationData = {
        'full_name': fullName,
        'signup_date': signupDate,
        'phone': phone,
        'location': location,
        'system_type': systemType,
        'ha_url': haUrl,
        'ha_token': haToken,
        'subscription_type': 'monthly', // Add the required subscription_type field
      };

      print("DEBUG: Registration data prepared: ${_sanitizeDataForLogging(registrationData)}");
      return registrationData;

    } catch (e) {
      print("ERROR: Exception while gathering registration data: $e");
      return null;
    }
  }

  /// Sanitizes data for logging (hides sensitive information)
  static Map<String, dynamic> _sanitizeDataForLogging(Map<String, dynamic> data) {
    final sanitized = Map<String, dynamic>.from(data);
    if (sanitized.containsKey('ha_token') && sanitized['ha_token'].toString().isNotEmpty) {
      final token = sanitized['ha_token'].toString();
      sanitized['ha_token'] = '${token.substring(0, 8)}...${token.substring(token.length - 4)}';
    }
    return sanitized;
  }

  /// Checks if registration has already been completed
  static Future<bool> isRegistrationCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(REGISTRATION_COMPLETED_KEY) ?? false;
  }

  /// Marks registration as completed
  static Future<void> _markRegistrationCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(REGISTRATION_COMPLETED_KEY, true);
    await prefs.setString('registration_completed_date', DateTime.now().toIso8601String());
  }

  /// Forces registration to be attempted again (for debugging purposes only)
  static Future<void> resetRegistrationStatus() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(REGISTRATION_COMPLETED_KEY);
    await prefs.remove('registration_completed_date');
    print("DEBUG: Registration status reset - will register again on next setup completion");
  }

  /// Gets registration status for debugging
  static Future<Map<String, dynamic>> getRegistrationStatus() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'completed': prefs.getBool(REGISTRATION_COMPLETED_KEY) ?? false,
      'completed_date': prefs.getString('registration_completed_date'),
    };
  }
}