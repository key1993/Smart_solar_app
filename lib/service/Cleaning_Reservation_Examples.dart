import 'package:smart_solar_app/service/cleaning_reservation_service.dart';

/// Examples of how to use the CleaningReservationService
/// This file shows various ways to send data to your cleaning reservation admin endpoint
class CleaningReservationExamples {

  /// Example: Send solar system configuration data
  static Future<void> sendSolarSystemConfig({
    required String inverterType,
    required int panelCount,
    required double systemCapacity,
    required String location,
  }) async {
    final solarData = {
      'inverter_type': inverterType,
      'panel_count': panelCount,
      'system_capacity_kw': systemCapacity,
      'location': location,
      'installation_date': DateTime.now().toIso8601String(),
    };

    final success = await CleaningReservationService.sendSolarSystemData(solarData);

    if (success) {
      print('✅ Solar system data sent successfully');
    } else {
      print('❌ Failed to send solar system data');
    }
  }

  /// Example: Send device status update
  static Future<void> sendDeviceStatusUpdate({
    required String deviceId,
    required String status,
    String? batteryLevel,
    String? temperature,
  }) async {
    final additionalData = <String, dynamic>{};

    if (batteryLevel != null) {
      additionalData['battery_level'] = batteryLevel;
    }

    if (temperature != null) {
      additionalData['temperature'] = temperature;
    }

    final success = await CleaningReservationService.sendDeviceStatus(
      deviceId: deviceId,
      status: status,
      additionalData: additionalData,
    );

    if (success) {
      print('✅ Device status sent successfully');
    } else {
      print('❌ Failed to send device status');
    }
  }

  /// Example: Send error report
  static Future<void> sendErrorReport({
    required String errorType,
    required String errorMessage,
    String? stackTrace,
    Map<String, dynamic>? contextData,
  }) async {
    final success = await CleaningReservationService.sendErrorReport(
      errorType: errorType,
      errorMessage: errorMessage,
      stackTrace: stackTrace,
      contextData: contextData,
    );

    if (success) {
      print('✅ Error report sent successfully');
    } else {
      print('❌ Failed to send error report');
    }
  }

  /// Example: Send usage analytics
  static Future<void> sendUsageAnalytics({
    required String feature,
    required String action,
    Map<String, dynamic>? metadata,
  }) async {
    final success = await CleaningReservationService.sendUsageAnalytics(
      feature: feature,
      action: action,
      metadata: metadata,
    );

    if (success) {
      print('✅ Usage analytics sent successfully');
    } else {
      print('❌ Failed to send usage analytics');
    }
  }

  /// Example: Test connection to admin endpoint
  static Future<void> testAdminConnection() async {
    final isConnected = await CleaningReservationService.testConnection();

    if (isConnected) {
      print('✅ Successfully connected to cleaning reservation admin');
    } else {
      print('❌ Failed to connect to cleaning reservation admin');
    }
  }

  /// Example: Send custom data to any endpoint
  static Future<void> sendCustomData({
    required String endpoint,
    required Map<String, dynamic> data,
  }) async {
    final success = await CleaningReservationService.sendData(data, endpoint);

    if (success) {
      print('✅ Custom data sent successfully to $endpoint');
    } else {
      print('❌ Failed to send custom data to $endpoint');
    }
  }
}

/// Usage examples:
///
/// 1. Send solar system data:
/// await CleaningReservationExamples.sendSolarSystemConfig(
///   inverterType: 'SMA Sunny Boy',
///   panelCount: 12,
///   systemCapacity: 4.8,
///   location: 'Amman, Jordan',
/// );
///
/// 2. Send device status:
/// await CleaningReservationExamples.sendDeviceStatusUpdate(
///   deviceId: 'solar_monitor_001',
///   status: 'online',
///   batteryLevel: '85%',
///   temperature: '25°C',
/// );
///
/// 3. Send error report:
/// await CleaningReservationExamples.sendErrorReport(
///   errorType: 'connection_error',
///   errorMessage: 'Failed to connect to inverter',
///   contextData: {'inverter_id': 'inv_001', 'retry_count': 3},
/// );
///
/// 4. Send usage analytics:
/// await CleaningReservationExamples.sendUsageAnalytics(
///   feature: 'qr_scanner',
///   action: 'scan_attempt',
///   metadata: {'scan_result': 'success', 'scan_time_ms': 1500},
/// );
///
/// 5. Test connection:
/// await CleaningReservationExamples.testAdminConnection();
///
/// 6. Send custom data:
/// await CleaningReservationExamples.sendCustomData(
///   endpoint: 'custom-endpoint',
///   data: {'key': 'value', 'timestamp': DateTime.now().toIso8601String()},
/// );
