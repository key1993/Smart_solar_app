import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/io_client.dart';

class CleaningReservationService {
  static const String _baseUrl = 'https://cleaning-reservation.onrender.com/admin';

  // Send data to cleaning reservation admin endpoint
  static Future<bool> sendData(Map<String, dynamic> data, String endpoint) async {
    try {
      // Create HTTP client with SSL certificate bypass
      final HttpClient httpClient = HttpClient()
        ..badCertificateCallback = (cert, host, port) => true;
      final IOClient ioClient = IOClient(httpClient);

      // Add metadata to the data
      final enrichedData = {
        ...data,
        'timestamp': DateTime.now().toIso8601String(),
        'app_type': 'smart_solar_app',
        'user_id': FirebaseAuth.instance.currentUser?.uid ?? 'unknown',
        'device_info': await _getDeviceInfo(),
      };

      final response = await ioClient.post(
        Uri.parse('$_baseUrl/$endpoint'),
        headers: {
          'Content-Type': 'application/json',
          'User-Agent': 'SmartSolarApp/1.0',
          'X-App-Version': '1.0.0',
          'X-Source': 'smart_solar_app',
        },
        body: jsonEncode(enrichedData),
      ).timeout(Duration(seconds: 20));

      ioClient.close();

      if (response.statusCode == 200 || response.statusCode == 201) {
        print('✅ Data successfully sent to cleaning reservation admin: $endpoint');
        print('Response: ${await response.body}');
        return true;
      } else {
        print('⚠️ Failed to send data to cleaning reservation admin. Status: ${response.statusCode}');
        print('Response body: ${await response.body}');
        return false;
      }
    } catch (e) {
      print('Error sending data to cleaning reservation admin: $e');
      return false;
    }
  }

  // Send user registration data
  static Future<bool> sendRegistrationData({
    required String fullName,
    required String email,
    required String phone,
    required String haUrl,
    String? haToken,
  }) async {
    final registrationData = {
      'full_name': fullName,
      'email': email,
      'phone': phone,
      'ha_url': haUrl,
      'ha_token_available': haToken != null && haToken.isNotEmpty,
      'registration_date': DateTime.now().toIso8601String(),
      'status': 'active',
      'user_type': 'smart_solar_user',
    };

    return await sendData(registrationData, 'register-user');
  }

  // Send solar system configuration data
  static Future<bool> sendSolarSystemData(Map<String, dynamic> solarData) async {
    final enrichedSolarData = {
      ...solarData,
      'configuration_date': DateTime.now().toIso8601String(),
      'system_type': 'solar_panel_system',
    };

    return await sendData(enrichedSolarData, 'solar-system-data');
  }

  // Send device status updates
  static Future<bool> sendDeviceStatus({
    required String deviceId,
    required String status,
    Map<String, dynamic>? additionalData,
  }) async {
    final statusData = {
      'device_id': deviceId,
      'status': status,
      'status_date': DateTime.now().toIso8601String(),
      'device_type': 'smart_solar_device',
      ...?additionalData,
    };

    return await sendData(statusData, 'device-status');
  }

  // Send error reports
  static Future<bool> sendErrorReport({
    required String errorType,
    required String errorMessage,
    String? stackTrace,
    Map<String, dynamic>? contextData,
  }) async {
    final errorData = {
      'error_type': errorType,
      'error_message': errorMessage,
      'stack_trace': stackTrace,
      'error_date': DateTime.now().toIso8601String(),
      'app_version': '1.0.0',
      ...?contextData,
    };

    return await sendData(errorData, 'error-report');
  }

  // Send usage analytics
  static Future<bool> sendUsageAnalytics({
    required String feature,
    required String action,
    Map<String, dynamic>? metadata,
  }) async {
    final analyticsData = {
      'feature': feature,
      'action': action,
      'usage_date': DateTime.now().toIso8601String(),
      'session_id': DateTime.now().millisecondsSinceEpoch.toString(),
      ...?metadata,
    };

    return await sendData(analyticsData, 'usage-analytics');
  }

  // Get basic device information
  static Future<Map<String, String>> _getDeviceInfo() async {
    try {
      return {
        'platform': Platform.operatingSystem,
        'platform_version': Platform.operatingSystemVersion,
        'local_hostname': Platform.localHostname,
        'number_of_processors': Platform.numberOfProcessors.toString(),
      };
    } catch (e) {
      return {
        'platform': 'unknown',
        'error': e.toString(),
      };
    }
  }

  // Test connection to the admin endpoint
  static Future<bool> testConnection() async {
    try {
      final HttpClient httpClient = HttpClient()
        ..badCertificateCallback = (cert, host, port) => true;
      final IOClient ioClient = IOClient(httpClient);

      final response = await ioClient.get(
        Uri.parse('$_baseUrl/health'),
        headers: {
          'User-Agent': 'SmartSolarApp/1.0',
        },
      ).timeout(Duration(seconds: 10));

      ioClient.close();

      if (response.statusCode == 200) {
        print('✅ Connection to cleaning reservation admin successful');
        return true;
      } else {
        print('⚠️ Connection test failed. Status: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('❌ Connection test failed: $e');
      return false;
    }
  }
}
