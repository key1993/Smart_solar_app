import 'package:http/io_client.dart';
import 'dart:io';
import 'dart:convert';
import 'dart:math'; // Make sure dart:math is imported for min()
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:smart_solar_app/models/solar_system_config.dart';
import 'package:flutter/services.dart';

// Shared HttpClient with badCertificateCallback
final HttpClient _customHttpClient = HttpClient()..badCertificateCallback = (c, h, p) => true;
final http.Client customIOClient = IOClient(_customHttpClient);
// Original global ioClient, in case it's used by other parts not shown or if a non-custom client is needed.
// Consider if this is still needed or if all http calls should use customIOClient.
final http.Client ioClient = http.Client();


class HomeAssistantService {
  static String baseUrl = '';
  static String accessToken = '';
  static double? _cachedSoilingLossValue;
  static DateTime? _lastSoilingLossFetchTime;

  static Map<String, String> get authHeaders =>
      {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

  static void setCredentials(
      {required String url, required String accessToken}) {
    HomeAssistantService.baseUrl = url;
    HomeAssistantService.accessToken = accessToken;
  }

  static Future<List<double>> getHourlyGridUsage(String entityId) async {
    final now = DateTime.now();
    // Consistent UTC usage for start and end times
    final start = DateTime.utc(now.year, now.month, now.day);
    final end = now.toUtc();

    final url = Uri.parse(
        '$baseUrl/api/history/period/${start.toIso8601String()}?end_time=${end
            .toIso8601String()}&filter_entity_id=$entityId');
    final response = await customIOClient.get(
        url, headers: authHeaders); // Use shared customIOClient

    if (response.statusCode != 200) throw Exception(
        'Failed to fetch data: ${response.statusCode} ${response.body}');
    final List data = jsonDecode(response.body);
    if (data.isEmpty || data.first is! List) return List.filled(24, 0.0);

    final entries = List<Map<String, dynamic>>.from(data.first);
    List<double> hourly = List.filled(24, 0.0);
    for (int i = 1; i < entries.length; i++) {
      try {
        final p1 = double.parse(entries[i - 1]['state']);
        final p2 = double.parse(entries[i]['state']);

        final t1 = DateTime.parse(entries[i -
            1]['last_changed']); // Assuming API returns local or UTC. Consistent handling is key.
        final t2 = DateTime.parse(entries[i]['last_changed']);

        final avgKw = ((p1 + p2) / 2) / 1000;
        final deltaHours = (t2
            .difference(t1)
            .inSeconds) / 3600.0;
        final energy = avgKw * deltaHours;

        if (energy >= 0 &&
            energy < 100) { // Assuming 100 kWh per interval is a sanity check
          int hourIndex = t1
              .toLocal()
              .hour; // Use local hour for indexing if chart is local time based
          hourly[hourIndex] += energy;
        }
      } catch (_) {
        continue;
      }
    }
    return hourly;
  }

  static Future<List<Map<String, dynamic>>> fetchGridHistory({
    required String entityId,
    required DateTime start,
    required DateTime end,
  }) async {
    final url = Uri.parse(
      '$baseUrl/api/history/period/${start
          .toUtc()
          .toIso8601String()}?end_time=${end
          .toUtc()
          .toIso8601String()}&filter_entity_id=$entityId',
    );
    final response = await customIOClient.get(
        url, headers: authHeaders); // Use shared customIOClient
    if (response.statusCode == 200) {
      final List rawData = jsonDecode(response.body);
      if (rawData.isNotEmpty && rawData.first is List) {
        return List<Map<String, dynamic>>.from(rawData.first);
      }
    }
    return [];
  }

  static Future<double> getAccurateDailyConsumption(String entityId) async {
    final now = DateTime.now();
    final start = DateTime.utc(
        now.year, now.month, now.day); // Start of day in UTC
    final end = now.toUtc(); // Current time in UTC

    final url = Uri.parse(
        '$baseUrl/api/history/period/${start.toIso8601String()}?end_time=${end
            .toIso8601String()}&filter_entity_id=$entityId');
    final response = await customIOClient.get(
        url, headers: authHeaders); // Use shared customIOClient

    if (response.statusCode != 200) {
      throw Exception(
          'API call failed: ${response.statusCode} ${response.body}');
    }

    final data = jsonDecode(response.body);
    if (data.isEmpty || data[0] is! List) return 0.0;
    final entries = List<Map<String, dynamic>>.from(data[0]);
    double totalKWh = 0.0;

    for (int i = 1; i < entries.length; i++) {
      try {
        final p1 = double.parse(entries[i - 1]['state']);
        final p2 = double.parse(entries[i]['state']);
        final t1 = DateTime.parse(entries[i - 1]['last_changed']).toUtc();
        final t2 = DateTime.parse(entries[i]['last_changed']).toUtc();

        if (t2.isBefore(t1)) continue; // Skip if data is out of order

        final avgKW = ((p1 + p2) / 2) / 1000; // Convert watts to kW
        final deltaHours = t2
            .difference(t1)
            .inSeconds / 3600.0;
        final energy = avgKW * deltaHours;

        if (energy >= 0 && energy < 100) { // Sanity check for energy value
          totalKWh += energy;
        }
      } catch (_) {
        continue;
      }
    }
    return totalKWh;
  }

  static Future<double> getClosestPowerValueAt(DateTime target,
      String entityId) async {
    final url = Uri.parse(
      '$baseUrl/api/history/period/${target.toUtc().subtract(
          Duration(minutes: 30)).toIso8601String()}?'
          'end_time=${target
          .toUtc()
          .add(Duration(minutes: 30))
          .toIso8601String()}&filter_entity_id=$entityId',
    );
    final response = await customIOClient.get(
        url, headers: authHeaders); // Use shared customIOClient
    if (response.statusCode == 200) {
      final List rawData = jsonDecode(response.body);
      if (rawData.isNotEmpty && rawData.first is List) {
        final entries = List<Map<String, dynamic>>.from(rawData.first);
        if (entries.isEmpty) return 0.0;

        final targetUtc = target.toUtc();
        final closest = entries.reduce((a, b) {
          final tA = DateTime.parse(a['last_changed']).toUtc();
          final tB = DateTime.parse(b['last_changed']).toUtc();
          return (tA.difference(targetUtc).abs() <
              tB.difference(targetUtc).abs()) ? a : b;
        });
        return double.tryParse(closest['state']) ?? 0.0;
      }
    }
    throw Exception(
        'Failed to fetch closest value: ${response.statusCode} ${response
            .body}');
  }

  static Future<double> getTotalAvailableConsumption(String entityId) async {
    final now = DateTime.now();
    final start = now.toUtc().subtract(
        Duration(days: 30)); // 30 days ago in UTC
    final end = now.toUtc(); // Current time in UTC

    final url = Uri.parse(
      '$baseUrl/api/history/period/${start.toIso8601String()}?end_time=${end
          .toIso8601String()}&filter_entity_id=$entityId',
    );
    final response = await customIOClient.get(
        url, headers: authHeaders); // Use shared customIOClient

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data.isNotEmpty && data[0] is List) {
        final entries = List<Map<String, dynamic>>.from(
            data[0]); // Ensure correct typing
        double totalKwh = 0.0;

        for (int i = 1; i < entries.length; i++) {
          try {
            final prev = entries[i - 1];
            final curr = entries[i];

            final p1 = double.parse(prev['state']);
            final p2 = double.parse(curr['state']);

            final t1 = DateTime.parse(prev['last_changed']).toUtc();
            final t2 = DateTime.parse(curr['last_changed']).toUtc();

            if (t2.isBefore(t1)) continue;

            final avgKw = (p1 + p2) / 2 / 1000;
            final hours = (t2
                .difference(t1)
                .inSeconds) / 3600.0;
            final energy = avgKw * hours;

            if (energy >= 0 && energy < 100) { // Sanity check
              totalKwh += energy;
            }
          } catch (_) {
            // Consider logging the error or specific entry causing issues
            continue;
          }
        }
        return totalKwh;
      }
    }
    throw Exception('Failed to fetch complete consumption history: ${response
        .statusCode} ${response.body}');
  }

  static Future<List<double>> getAccurateHourlyData(String entityId,
      DateTime day) async {
    // Use the baseUrl and authHeaders from the class static members
    final start = DateTime.utc(day.year, day.month, day.day);
    final end = start.add(Duration(days: 1));

    final url = Uri.parse(
      '${HomeAssistantService.baseUrl}/api/history/period/${start
          .toIso8601String()}?end_time=${end
          .toIso8601String()}&filter_entity_id=$entityId',
    );
    // Use customIOClient if HTTPS and bad certificate override is needed, or http.get if not.
    // Assuming customIOClient is preferred for consistency with other calls.
    final response = await customIOClient.get(
        url, headers: HomeAssistantService.authHeaders);


    if (response.statusCode != 200) {
      throw Exception(
          "Failed to fetch history: ${response.statusCode} ${response.body}");
    }

    final data = jsonDecode(response.body);
    if (data == null || data.isEmpty || data[0] is! List)
      return List.filled(24, 0.0);

    final entries = List<Map<String, dynamic>>.from(
        data[0]); // Ensure correct typing
    final List<double> hourlyTotals = List.filled(24, 0.0);

    for (int i = 1; i < entries.length; i++) {
      try {
        final p1 = double.parse(entries[i - 1]['state']);
        final p2 = double.parse(entries[i]['state']);
        final t1 = DateTime.parse(entries[i - 1]['last_changed']).toUtc();
        final t2 = DateTime.parse(entries[i]['last_changed']).toUtc();

        if (t2.isBefore(t1)) continue; // Skip out-of-order entries

        final avgKW = ((p1 + p2) / 2) / 1000;
        final durationSeconds = t2
            .difference(t1)
            .inSeconds;
        if (durationSeconds == 0) continue; // Avoid division by zero

        final energy = avgKW * (durationSeconds / 3600.0);

        if (energy < 0 || energy > 100)
          continue; // Sanity check, 100kWh in one interval is large

        // Distribute energy across affected hours
        DateTime cursor = t1;
        while (cursor.isBefore(t2)) {
          final hourStart = DateTime.utc(
              cursor.year, cursor.month, cursor.day, cursor.hour);
          final hourEnd = hourStart.add(Duration(hours: 1));

          final overlapStart = cursor;
          final overlapEnd = t2.isBefore(hourEnd) ? t2 : hourEnd;

          final overlapDurationSeconds = overlapEnd
              .difference(overlapStart)
              .inSeconds;
          if (overlapDurationSeconds <= 0) {
            cursor = hourEnd;
            continue;
          }

          final fraction = overlapDurationSeconds / durationSeconds;

          // Ensure hourIndex is within bounds (0-23)
          // The hour is based on UTC, ensure this matches dashboard expectation
          int hourIndex = hourStart.hour;
          if (hourIndex >= 0 && hourIndex < 24) {
            hourlyTotals[hourIndex] += energy * fraction;
          }
          cursor = hourEnd;
        }
      } catch (_) {
        // Log error or problematic entry
        continue;
      }
    }
    return hourlyTotals;
  }

  static Future<double> getHourlyRangeConsumption({
    required String entityId,
    required int startHour,
    required int endHour,
    DateTime? date,
  }) async {
    final now = DateTime.now();
    final targetDate = date ?? now;
    // Using UTC for consistency in API calls
    final start = DateTime.utc(
        targetDate.year, targetDate.month, targetDate.day, startHour);
    final end = DateTime.utc(
        targetDate.year, targetDate.month, targetDate.day, endHour);

    if (end.isBefore(start)) { // Basic validation
      throw ArgumentError('End hour must be after start hour.');
    }

    final url = Uri.parse(
        '$baseUrl/api/history/period/${start.toIso8601String()}?end_time=${end
            .toIso8601String()}&filter_entity_id=$entityId');
    final response = await customIOClient.get(
        url, headers: authHeaders); // Use shared customIOClient

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data.isNotEmpty && data[0] is List) {
        final entries = List<Map<String, dynamic>>.from(
            data[0]); // Ensure correct typing
        double totalKWh = 0.0;
        for (int i = 1; i < entries.length; i++) {
          try {
            final p1 = double.tryParse(entries[i - 1]['state']) ?? 0;
            final p2 = double.tryParse(entries[i]['state']) ?? 0;
            // Parse dates as UTC if that's how they are stored or should be interpreted
            final t1 = DateTime.parse(entries[i - 1]['last_changed']).toUtc();
            final t2 = DateTime.parse(entries[i]['last_changed']).toUtc();

            if (t2.isBefore(t1)) continue;

            final avgKw = ((p1 + p2) / 2) / 1000; // Convert to kW
            final durationHours = (t2
                .difference(t1)
                .inSeconds) / 3600.0;
            final energy = avgKw * durationHours;

            if (energy >= 0 && energy < 100) { // Sanity check
              totalKWh += energy;
            }
          } catch (_) {
            continue;
          }
        }
        return totalKWh;
      }
    }
    // Consider throwing an exception on failure or returning a specific error indicator
    // For now, returning 0.0 on error or no data.
    print('Failed to get hourly range consumption: ${response
        .statusCode} ${response.body}');
    return 0.0;
  }

  static Future<List<Map<String, dynamic>>> getRawPowerDataForHour({
    required String entityId,
    required DateTime day,
    required int hour,
  }) async {
    // Use the class static members for baseUrl and authHeaders
    final start = DateTime.utc(day.year, day.month, day.day, hour);
    final end = start.add(Duration(hours: 1));

    final url = Uri.parse(
      '${HomeAssistantService.baseUrl}/api/history/period/${start
          .toIso8601String()}?end_time=${end
          .toIso8601String()}&filter_entity_id=$entityId',
    );
    final response = await customIOClient.get(
        url, headers: HomeAssistantService.authHeaders); // Use customIOClient

    if (response.statusCode != 200) throw Exception(
        'Failed to fetch data: ${response.statusCode} ${response.body}');

    final data = jsonDecode(response.body);
    if (data.isEmpty || data[0] is! List) return [];

    final entries = List<Map<String, dynamic>>.from(data[0]); // Ensure typing
    return entries.map<Map<String, dynamic>>((e) {
      return {
        'time': DateTime.parse(e['last_changed']).toUtc(),
        'value': double.tryParse(e['state'] ?? '0') ?? 0.0,
      };
    }).toList();
  }

  static Future<Map<String, dynamic>> getGridUsageChartData({
    required String hourlyEntityId,
    required String dailyEntityId,
    required DateTime targetDate, // Changed from offsetDays
  }) async {
    // Build date range based on targetDate
    final start = DateTime(targetDate.year, targetDate.month,
        targetDate.day); // Midnight of targetDate
    final end = start.add(Duration(days: 1)); // Midnight of the next day

    // Fetch hourly history for the targetDate
    final history = await getSensorHistory(
        hourlyEntityId, start, end); // getSensorHistory now uses its params

    final List<double> hourlyValues = List.filled(24, 0.0);

    // Assuming history from getSensorHistory is a list of state objects over the period
    // And these states are already the kWh for that hour or need processing.
    // The current implementation in the original DashboardScreen._fetchGridChartData just takes the state.
    // If these are instantaneous power values, they need processing similar to getAccurateHourlyData.
    // For now, let's assume 'history' entries are what's expected for hourly chart.
    // If the 'state' from hourlyEntityId is *already* an hourly consumption total, this is simpler.
    // If not, this logic needs to be more like getAccurateHourlyData.
    // The original code in dashboard was:
    // final hourly = raw.map((entry) => double.tryParse(entry['state'].toString()) ?? 0.0).toList();
    // This implies the sensor itself provides hourly totals or averaged power that can be directly used.
    // Let's simulate that by distributing the history values into hours.

    for (var entry in history) {
      final ts = DateTime
          .parse(entry['last_changed'])
          .toLocal(); // Assuming chart is displayed in local time hours
      final val = double.tryParse(entry['state']) ?? 0.0;
      if (ts.hour >= 0 && ts.hour < 24) {
        // If one entity_id provides multiple values within an hour, this will sum them.
        // If the entity_id updates once per hour with the total for that hour, this is also fine.
        hourlyValues[ts.hour] =
            val; // Or += val if multiple entries contribute to an hour's total
      }
    }

    // Fetch the total daily consumption (could be from a separate daily sensor)
    // To get dailyTotal for the *targetDate*, we need to fetch history for dailyEntityId for that day.
    // Or if dailyEntityId is a sensor that resets daily and its current state is today's total:
    double dailyTotal = 0.0;
    final today = DateTime.now();
    if (targetDate.year == today.year && targetDate.month == today.month &&
        targetDate.day == today.day) {
      dailyTotal = await getCurrentState(dailyEntityId);
    } else {
      // For past dates, you'd need to calculate the sum from history,
      // or use a specific API if Home Assistant provides statistics/sum for a past day.
      // For simplicity, let's assume dailyEntityId's history represents daily totals for past days,
      // or we calculate it. This part can be complex depending on the sensor.
      // Using getAccurateDailyConsumption for the target day might be more accurate if dailyEntityId is a power sensor.
      // If dailyEntityId is a sensor that stores total for the day:
      final dailyHistory = await getSensorHistory(dailyEntityId, start, end);
      if (dailyHistory.isNotEmpty) {
        // Assuming the last state in the day for dailyEntityId is the total for that day
        dailyTotal = double.tryParse(dailyHistory.last['state']) ?? 0.0;
      } else {
        // Fallback or alternative logic if no history for dailyEntityId
        dailyTotal =
        await getAccurateDailyConsumptionForDay(dailyEntityId, targetDate);
      }
    }


    return {
      'hourly': hourlyValues, // This should be List<double>
      'daily': dailyTotal,
    };
  }

  // Helper for getGridUsageChartData if dailyEntityId needs calculation for a specific day
  static Future<double> getAccurateDailyConsumptionForDay(String entityId,
      DateTime day) async {
    final start = DateTime.utc(day.year, day.month, day.day);
    final end = start.add(Duration(days: 1));

    final url = Uri.parse(
        '$baseUrl/api/history/period/${start.toIso8601String()}?end_time=${end
            .toIso8601String()}&filter_entity_id=$entityId');
    final response = await customIOClient.get(url, headers: authHeaders);

    if (response.statusCode != 200) {
      // throw Exception('API call failed for daily consumption on $day: ${response.statusCode}');
      return 0.0; // Or handle error appropriately
    }

    final data = jsonDecode(response.body);
    if (data.isEmpty || data[0] is! List) return 0.0;
    final entries = List<Map<String, dynamic>>.from(data[0]);
    double totalKWh = 0.0;

    for (int i = 1; i < entries.length; i++) {
      try {
        final p1 = double.parse(entries[i - 1]['state']);
        final p2 = double.parse(entries[i]['state']);
        final t1 = DateTime.parse(entries[i - 1]['last_changed']).toUtc();
        final t2 = DateTime.parse(entries[i]['last_changed']).toUtc();

        if (t2.isBefore(t1)) continue;

        final avgKW = ((p1 + p2) / 2) / 1000;
        final deltaHours = t2
            .difference(t1)
            .inSeconds / 3600.0;
        final energy = avgKW * deltaHours;

        if (energy >= 0 && energy < 100) {
          totalKWh += energy;
        }
      } catch (_) {
        continue;
      }
    }
    return totalKWh;
  }


  // Get raw state history of a sensor. Uses its parameters.
  static Future<List<Map<String, dynamic>>> getSensorHistory(
      String entityId, DateTime startTime, DateTime endTime) async { // Uses parameters
    if (baseUrl.isEmpty || accessToken.isEmpty) {
      print("Cannot get sensor history: HA credentials not set.");
      throw Exception('HA credentials not set');
    }
    if (entityId.isEmpty) {
      print("Cannot get sensor history: Entity ID is empty.");
      throw Exception('Entity ID empty');
    }

    // Ensure startTime is before endTime
    if (startTime.isAfter(endTime)) {
      print("Error in getSensorHistory: startTime cannot be after endTime.");
      throw ArgumentError('startTime cannot be after endTime.');
    }


    final url = Uri.parse(
      // Use the provided startTime and endTime parameters, ensure they are in UTC for the API
      '$baseUrl/api/history/period/${startTime.toUtc().toIso8601String()}?end_time=${endTime.toUtc().toIso8601String()}&filter_entity_id=$entityId&minimal_response&no_attributes',
      // Added minimal_response and no_attributes for efficiency if you only need state and last_changed
    );
    print("DEBUG HA_Service: Fetching history for $entityId from $startTime to $endTime");
    print("DEBUG HA_Service: URL: $url");


    // Using a new client for each call as per existing pattern in this file, ensure it's closed.
    final client = HttpClient()..badCertificateCallback = (cert, host, port) => true;
    final ioClient = IOClient(client);

    try {
      final response = await ioClient.get(url, headers: authHeaders);
      client.close(); // Close the client

      if (response.statusCode == 200) {
        final List<dynamic> rawDataList = jsonDecode(response.body); // API returns a list containing one list of states
        if (rawDataList.isNotEmpty && rawDataList.first is List) {
          // The actual history entries are in the first element of the outer list
          return List<Map<String, dynamic>>.from(rawDataList.first);
        }
        return []; // Return empty list if data format is unexpected
      } else {
        print('Failed to fetch sensor history for $entityId: ${response.statusCode} ${response.body}');
        throw Exception('Failed to fetch sensor history: ${response.statusCode}');
      }
    } catch (e) {
      client.close(); // Ensure client is closed on error too
      print("Exception in getSensorHistory for $entityId: $e");
      throw Exception('Exception fetching sensor history: $e');
    }
  }

// In home_assistant_service.dart


  // Get latest state of a sensor
  static Future<double> getCurrentState(String entityId) async {
    if (baseUrl.isEmpty || entityId.isEmpty) {
      throw Exception('Base URL or Entity ID is empty for getCurrentState');
    }
    final url = Uri.parse('$baseUrl/api/states/$entityId');
    final response = await customIOClient.get(
        url, headers: authHeaders); // Use shared customIOClient

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return double.tryParse(data['state'].toString()) ?? 0.0;
    } else {
      throw Exception('Failed to fetch current state for $entityId: ${response
          .statusCode} ${response.body}');
    }
  }

  static Future<bool> updateEntityState(String entityId, String value) async {
    print(
        "DEBUG HA_Service: updateEntityState called for entity '$entityId' with value (first ${min(
            10, value.length)} chars): '${value.substring(
            0, min(10, value.length))}${value.length > 10 ? "..." : ""}'");

    if (baseUrl.isEmpty || accessToken.isEmpty) {
      print(
          "DEBUG HA_Service: Cannot update entity state: HA credentials (baseUrl or accessToken) are not set.");
      return false;
    }
    if (entityId.isEmpty) {
      print(
          "DEBUG HA_Service: Cannot update entity state: Entity ID is empty.");
      return false;
    }

    final url = Uri.parse('$baseUrl/api/states/$entityId');
    final body = jsonEncode({'state': value});
    final Map<String, String> requestHeaders = Map.from(authHeaders);

    print("DEBUG HA_Service: Sending POST to URL: $url");
    print("DEBUG HA_Service: With Headers: $requestHeaders");
    print("DEBUG HA_Service: With Body: $body");

    // Create a new client instance for this call, similar to other methods in your service file
    final client = HttpClient()
      ..badCertificateCallback = (c, h, p) => true;
    final ioClient = IOClient(client);

    try {
      final response = await ioClient.post(
        url,
        headers: requestHeaders,
        body: body,
      );

      print("DEBUG HA_Service: Response Status Code for $entityId: ${response
          .statusCode}");
      print("DEBUG HA_Service: Response Body for $entityId: ${response.body}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("DEBUG HA_Service: Successfully updated state for $entityId.");
        client.close(); // Close the manually created HttpClient
        return true;
      } else {
        print("DEBUG HA_Service: Failed to update state for $entityId.");
        client.close();
        return false;
      }
    } catch (e) {
      print(
          "DEBUG HA_Service: Exception during updateEntityState for $entityId: $e");
      client.close();
      return false;
    }
  }
  static Future<Map<String, dynamic>> getCurrentStateDetails(String entityId) async {
    if (baseUrl.isEmpty || entityId.isEmpty) {
      return {'state': null, 'unit': '', 'error': 'Configuration error: Base URL or Entity ID missing.'};
    }
    final url = Uri.parse('$baseUrl/api/states/$entityId');
    final client = HttpClient()..badCertificateCallback = (c, h, p) => true;
    final ioClient = IOClient(client);

    try {
      final response = await ioClient.get(url, headers: authHeaders);
      client.close(); // Close client after use

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        String rawStateString = data['state']?.toString() ?? 'unknown';
        double? stateValue;

        if (rawStateString.toLowerCase() == 'unavailable' || rawStateString.toLowerCase() == 'unknown') {
          stateValue = null;
        } else {
          stateValue = double.tryParse(rawStateString);
        }

        final unit = data['attributes']?['unit_of_measurement']?.toString() ?? "";
        return {'state': stateValue, 'unit': unit, 'raw_state': rawStateString, 'error': null};
      } else {
        return {'state': null, 'unit': '', 'error': 'API Error: ${response.statusCode} - ${response.reasonPhrase}'};
      }
    } catch (e) {
      client.close(); // Ensure client is closed on error too
      return {'state': null, 'unit': '', 'error': 'Network/Request Error: $e'};
    }
  }

  static Future<bool> sendSolarSystemConfig(SolarSystemConfig config) async {
    print("DEBUG HA_Service: Sending solar system configuration to Home Assistant");
    if (baseUrl.isEmpty || accessToken.isEmpty) {
      print("DEBUG HA_Service: Cannot send solar config: HA credentials not set.");
      return false;
    }

    bool success = true;

    try {
      // Method 1: Try to create the entity directly through states API
      final statesUrl = Uri.parse('$baseUrl/api/states/input_text.solar_system_config');
      final configJson = jsonEncode(config.toJson());

      final stateData = {
        "state": configJson.substring(0, min(255, configJson.length)), // Input text may have length restrictions
        "attributes": {
          "friendly_name": "Solar System Configuration",
          "editable": false
        }
      };

      // Create a new client instance for this call
      final client = HttpClient()..badCertificateCallback = (c, h, p) => true;
      final ioClient = IOClient(client);

      try {
        final stateResponse = await ioClient.post(
          statesUrl,
          headers: authHeaders,
          body: jsonEncode(stateData),
        );

        print("DEBUG HA_Service: Direct entity creation response: ${stateResponse.statusCode}");
        print("DEBUG HA_Service: Response body: ${stateResponse.body}");

        if (stateResponse.statusCode == 200 || stateResponse.statusCode == 201) {
          print("DEBUG HA_Service: Successfully created/updated entity");
          success = true;
        } else {
          // Method 2: Try the service API approach
          final serviceUrl = Uri.parse('$baseUrl/api/services/input_text/set_value');
          final serviceBody = jsonEncode({
            'entity_id': 'input_text.solar_system_config',
            'value': configJson.substring(0, min(255, configJson.length))
          });

          print("DEBUG HA_Service: Falling back to input_text.set_value service");
          final serviceResponse = await ioClient.post(
            serviceUrl,
            headers: authHeaders,
            body: serviceBody,
          );

          print("DEBUG HA_Service: Service API response: ${serviceResponse.statusCode}");
          print("DEBUG HA_Service: Service response body: ${serviceResponse.body}");

          success = serviceResponse.statusCode == 200 || serviceResponse.statusCode == 201;
        }
      } catch (e) {
        print("DEBUG HA_Service: Error in primary methods: $e");
        success = false;
      } finally {
        client.close();
      }

      // Method 3: Try creating individual sensor entities as a fallback
      await _createSolarSystemSensors(config);

      // Create notification
      await _createConfigNotification(config);

      return success;
    } catch (e) {
      print("DEBUG HA_Service: Overall error in sendSolarSystemConfig: $e");
      return false;
    }
  }

  // Helper function to check if an entity exists
  static Future<bool> checkEntityExists(String entityId) async {
    if (baseUrl.isEmpty || accessToken.isEmpty) {
      print("DEBUG HA_Service: Cannot check entity: HA credentials not set.");
      return false;
    }

    final url = Uri.parse('$baseUrl/api/states/$entityId');
    final client = HttpClient()..badCertificateCallback = (c, h, p) => true;
    final ioClient = IOClient(client);

    try {
      final response = await ioClient.get(url, headers: authHeaders);
      client.close();

      print("DEBUG HA_Service: Entity check for $entityId returned ${response.statusCode}");
      print("DEBUG HA_Service: Response body: ${response.body}");

      return response.statusCode == 200;
    } catch (e) {
      client.close();
      print("DEBUG HA_Service: Error checking entity $entityId: $e");
      return false;
    }
  }
  // New method to create individual sensors
  static Future<void> _createSolarSystemSensors(SolarSystemConfig config) async {
    // First, look up power/capacity information from JSON data
    final panelPower = await _lookupPanelPower(config.panelBrand, config.panelModel);
    final inverterCapacity = await _lookupInverterCapacity(config.inverterBrand, config.inverterModel);

    // Map of entity_id -> {state, attributes}
    final sensors = {
      'input_text.solar_system_type': {
        'state': config.systemType,
        'attributes': {
          'friendly_name': 'Solar System Type',
          'icon': 'mdi:solar-power',
        }
      },
      'input_text.solar_panel_count': {
        'state': config.panelCount.toString(),
        'attributes': {
          'friendly_name': 'Solar Panel Count',
          'icon': 'mdi:solar-panel',
          'unit_of_measurement': 'panels',
        }
      },
      'input_text.solar_panel_info': {
        // Now include power in the state instead of just model
        'state': panelPower != null ? '$panelPower' : '${config.panelBrand} ${config.panelModel}',
        'attributes': {
          'friendly_name': 'Solar Panel Power',
          'icon': 'mdi:solar-panel-large',
          'brand': config.panelBrand,
          'model': config.panelModel,
          'power_watt': panelPower,
          'unit_of_measurement': 'W',
        }
      },
      'input_text.solar_inverter_info': {
        // Now include capacity in the state instead of just model
        'state': inverterCapacity != null ? '$inverterCapacity' : '${config.inverterBrand} ${config.inverterModel}',
        'attributes': {
          'friendly_name': 'Solar Inverter Capacity',
          'icon': 'mdi:current-ac',
          'brand': config.inverterBrand,
          'model': config.inverterModel,
          'capacity_kw': inverterCapacity,
          'unit_of_measurement': 'kW',
        }
      },
      'input_text.solar_panel_tilt': {
        'state': config.tiltAngle.toString(),
        'attributes': {
          'friendly_name': 'Panel Tilt Angle',
          'icon': 'mdi:angle-acute',
          'unit_of_measurement': '°',
        }
      },
      'input_text.solar_panel_azimuth': {
        'state': config.azimuth.toString(),
        'attributes': {
          'friendly_name': 'Panel Azimuth',
          'icon': 'mdi:compass',
          'unit_of_measurement': '°',
        }
      }
    };

    // Add separate latitude and longitude input_text if location is valid
    if (config.location != null &&
        config.location['latitude'] != null &&
        config.location['longitude'] != null) {
      final lat = config.location['latitude'];
      final lng = config.location['longitude'];

      if (lat != 0 || lng != 0) {
        // Latitude input_text
        sensors['input_text.solar_system_latitude'] = {
          'state': lat.toString(),
          'attributes': {
            'friendly_name': 'Solar System Latitude',
            'icon': 'mdi:latitude',
            'unit_of_measurement': '°',
          }
        };

        // Longitude sensor
        sensors['input_text.solar_system_longitude'] = {
          'state': lng.toString(),
          'attributes': {
            'friendly_name': 'Solar System Longitude',
            'icon': 'mdi:longitude',
            'unit_of_measurement': '°',
          }
        };
      }
    }

    // Create or update each sensor
    for (var entityId in sensors.keys) {
      try {
        final client = HttpClient()..badCertificateCallback = (c, h, p) => true;
        final ioClient = IOClient(client);

        final url = Uri.parse('$baseUrl/api/states/$entityId');
        final response = await ioClient.post(
          url,
          headers: authHeaders,
          body: jsonEncode(sensors[entityId]),
        );

        client.close();

        if (response.statusCode != 200 && response.statusCode != 201) {
          print("DEBUG HA_Service: Failed to create/update sensor $entityId: ${response.statusCode}");
        }
      } catch (e) {
        print("DEBUG HA_Service: Error creating sensor $entityId: $e");
      }
    }
  }

  // New method to look up panel power from JSON data
  static Future<int?> _lookupPanelPower(String brand, String model) async {
    try {
      // Load panel data from asset
      final String jsonData = await rootBundle.loadString('assets/data/solar_panels.json');
      final List<dynamic> panels = jsonDecode(jsonData);

      // Find matching brand
      final brandData = panels.firstWhere(
              (item) => item['brand'] == brand,
          orElse: () => null
      );

      if (brandData != null && brandData['models'] != null) {
        // Find matching model
        final modelData = brandData['models'].firstWhere(
                (item) => item['model'] == model,
            orElse: () => null
        );

        if (modelData != null && modelData['power_watt'] != null) {
          return modelData['power_watt'];
        }
      }
    } catch (e) {
      print("Error looking up panel power: $e");
    }
    return null;
  }

  // New method to look up inverter capacity from JSON data
  static Future<double?> _lookupInverterCapacity(String brand, String model) async {
    try {
      // Load inverter data from asset
      final String jsonData = await rootBundle.loadString('assets/data/inverters.json');
      final List<dynamic> inverters = jsonDecode(jsonData);

      // Find matching inverter
      final inverterData = inverters.firstWhere(
              (item) => item['brand'] == brand && item['model'] == model,
          orElse: () => null
      );

      if (inverterData != null && inverterData['capacity_kw'] != null) {
        return inverterData['capacity_kw'].toDouble();
      }
    } catch (e) {
      print("Error looking up inverter capacity: $e");
    }
    return null;
  }

  static Future<bool> _createConfigNotification(SolarSystemConfig config) async {
    final notificationUrl = Uri.parse('$baseUrl/api/services/persistent_notification/create');
    final notificationBody = jsonEncode({
      'title': 'Solar System Configuration Updated',
      'message': '''
Solar system configuration updated from Smart Solar App:

System Type: ${config.systemType}
Panel Brand: ${config.panelBrand}
Panel Model: ${config.panelModel}
Number of Panels: ${config.panelCount}
Inverter Brand: ${config.inverterBrand}
Inverter Model: ${config.inverterModel}
Tilt Angle: ${config.tiltAngle}°
Azimuth: ${config.azimuth}°
Location: ${config.location['latitude']}, ${config.location['longitude']}

This information will be used for solar production calculations.
''',
      'notification_id': 'solar_system_config_updated',
    });

    // Rest of the method remains unchanged
    final client = HttpClient()..badCertificateCallback = (c, h, p) => true;
    final ioClient = IOClient(client);

    try {
      final response = await ioClient.post(
        notificationUrl,
        headers: authHeaders,
        body: notificationBody,
      );

      client.close();

      if (response.statusCode == 200 || response.statusCode == 201) {
        print("DEBUG HA_Service: Successfully created solar config notification");
        return true;
      } else {
        print("DEBUG HA_Service: Failed to create notification: ${response.statusCode} ${response.body}");
        return false;
      }
    } catch (e) {
      client.close();
      print("DEBUG HA_Service: Exception creating notification: $e");
      return false;
    }
  }

  static Future<double> getSoilingLoss() async {
    // Check if we have a cached value and if it's less than 3 hours old
    final now = DateTime.now();
    if (_cachedSoilingLossValue != null && _lastSoilingLossFetchTime != null) {
      final difference = now.difference(_lastSoilingLossFetchTime!);
      if (difference.inHours < 3) {
        print("DEBUG HA_Service: Using cached soiling loss value: $_cachedSoilingLossValue");
        return _cachedSoilingLossValue!;
      }
    }

    if (baseUrl.isEmpty || accessToken.isEmpty) {
      print("DEBUG HA_Service: Cannot get soiling loss: HA credentials not set.");
      // Return cached value if available, even if older than 3 hours
      if (_cachedSoilingLossValue != null) {
        print("DEBUG HA_Service: Using expired cached soiling loss value due to missing credentials");
        return _cachedSoilingLossValue!;
      }
      return -1;
    }

    final url = Uri.parse('$baseUrl/api/states/input_text.daily_soiling_loss');
    final client = HttpClient()..badCertificateCallback = (c, h, p) => true;
    final ioClient = IOClient(client);

    try {
      final response = await ioClient.get(url, headers: authHeaders);
      client.close();

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final stateValue = data['state'];

        if (stateValue != null) {
          String valueStr = stateValue.toString();
          valueStr = valueStr.replaceAll('%', '');

          final value = double.tryParse(valueStr);
          if (value != null) {
            _cachedSoilingLossValue = value;
            _lastSoilingLossFetchTime = now;
            return value;
          }
        }
      }

      // If request fails but we have a cached value, return it
      if (_cachedSoilingLossValue != null) {
        print("DEBUG HA_Service: Using cached soiling loss due to failed fetch");
        return _cachedSoilingLossValue!;
      }

      return -1;
    } catch (e) {
      client.close();
      print("DEBUG HA_Service: Error getting soiling loss: $e");

      // Return cached value on error if available
      if (_cachedSoilingLossValue != null) {
        print("DEBUG HA_Service: Using cached soiling loss due to error");
        return _cachedSoilingLossValue!;
      }

      return -1;
    }
  }
}

