import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class CleaningServiceApi {
  static const String baseUrl = 'https://cleaning-reservation.onrender.com';

  // Create a new reservation on the server with updated payload
  static Future<Map<String, dynamic>> createReservation({
    required String date,
    required String timeSlot,
    required String longitude,
    required String latitude,
    required String numberOfPanels,
    required String fullName,
  }) async {
    try {
      // CRITICAL DEBUG: Log exactly what we're receiving and sending
      print('🔍 DEBUG: createReservation called with fullName: "$fullName"');
      print('🔍 DEBUG: fullName length: ${fullName.length}');
      print('🔍 DEBUG: fullName is empty: ${fullName.isEmpty}');
      print('🔍 DEBUG: fullName == "Anonymous User": ${fullName == "Anonymous User"}');

      final response = await http.post(
        Uri.parse('$baseUrl/reservations'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_id': fullName,
          'date': date,
          'time_slot': timeSlot,
          'longitude': longitude,
          'latitude': latitude,
          'number_of_panels': numberOfPanels,
        }),
      );

      // CRITICAL DEBUG: Log the actual API payload
      final payload = {
        'user_id': fullName,
        'date': date,
        'time_slot': timeSlot,
        'longitude': longitude,
        'latitude': latitude,
        'number_of_panels': numberOfPanels,
      };
      print('🔍 DEBUG: API Payload being sent: $payload');
      print('🔍 DEBUG: user_id field value: "${payload['user_id']}"');
      print('🔍 DEBUG: user_id field type: ${payload['user_id'].runtimeType}');

      final responseData = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {
          'success': true,
          'id': responseData['id'],
          'message': responseData['message']
        };
      } else {
        return {
          'success': false,
          'error': responseData['error'] ?? 'Unknown error occurred'
        };
      }
    } catch (e) {
      print('Error creating reservation: $e');
      return {
        'success': false,
        'error': 'Network or server error: $e'
      };
    }
  }

  // Updated cancel reservation method to use POST instead of DELETE
  static Future<Map<String, dynamic>> cancelReservation(String reservationId) async {
    try {
      // Using POST to the new delete endpoint
      final response = await http.post(
        Uri.parse('$baseUrl/delete/$reservationId'),
        headers: {'Content-Type': 'application/json'},
        // No body needed as per new API spec
      );

      // Try to parse response if available
      Map<String, dynamic> responseData = {};
      if (response.body.isNotEmpty) {
        try {
          responseData = jsonDecode(response.body);
        } catch (e) {
          print('Error parsing response JSON: $e');
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {
          'success': true,
          'message': responseData['message'] ?? 'Reservation cancelled successfully'
        };
      } else {
        return {
          'success': false,
          'error': responseData['error'] ?? 'Failed to cancel reservation: ${response.statusCode}'
        };
      }
    } catch (e) {
      print('Error canceling reservation: $e');
      return {
        'success': false,
        'error': 'Network or server error: $e'
      };
    }
  }
  static Future<Map<String, dynamic>> getReservationCost(String reservationId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/cost/$reservationId'),
      );

      final responseData = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (responseData.containsKey('cost')) {
          return {
            'success': true,
            'cost': responseData['cost'],
            'status': 'cost_available'
          };
        } else if (responseData.containsKey('message')) {
          return {
            'success': true,
            'message': responseData['message'],
            'status': 'pending'
          };
        } else {
          return {
            'success': false,
            'error': 'Invalid response format',
            'status': 'error'
          };
        }
      } else {
        return {
          'success': false,
          'error': responseData['error'] ?? 'Error getting cost',
          'status': 'not_found'
        };
      }
    } catch (e) {
      print('Error getting reservation cost: $e');
      return {
        'success': false,
        'error': 'Network or server error: $e',
        'status': 'error'
      };
    }
  }

// Approve a reservation
  static Future<Map<String, dynamic>> approveReservation(String reservationId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/approve/$reservationId'),
        headers: {'Content-Type': 'application/json'},
      );

      final responseData = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {
          'success': true,
          'message': responseData['message'] ?? 'Reservation approved successfully'
        };
      } else {
        return {
          'success': false,
          'error': responseData['error'] ?? 'Failed to approve reservation'
        };
      }
    } catch (e) {
      print('Error approving reservation: $e');
      return {
        'success': false,
        'error': 'Network or server error: $e'
      };
    }
  }

// Deny a reservation
  static Future<Map<String, dynamic>> denyReservation(String reservationId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/deny/$reservationId'),
        headers: {'Content-Type': 'application/json'},
      );

      final responseData = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {
          'success': true,
          'message': responseData['message'] ?? 'Reservation denied successfully'
        };
      } else {
        return {
          'success': false,
          'error': responseData['error'] ?? 'Failed to deny reservation'
        };
      }
    } catch (e) {
      print('Error denying reservation: $e');
      return {
        'success': false,
        'error': 'Network or server error: $e'
      };
    }
  }
}