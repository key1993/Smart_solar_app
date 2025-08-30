// Add this new file to manage notifications with debouncing
import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_solar_app/models/app_notification.dart';
import 'dart:math';

class NotificationManager {
  List<AppNotification> _notifications = [];
  int _unreadCount = 0;

  // Keep track of when specific alerts were last triggered
  Map<String, DateTime> _lastAlertTimestamps = {};

  // Configurable cooldown periods (in minutes)
  Map<String, int> _alertCooldownMinutes = {
    'system_offline': 30,    // Wait 30 minutes between offline alerts for the same entity
    'zero_production': 60,   // Wait 1 hour between zero production alerts
    'general_error': 15,     // Wait 15 minutes between general errors
  };

  // Load notifications from SharedPreferences
  Future<void> loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String>? notificationsJson = prefs.getStringList('app_notifications');
    if (notificationsJson != null) {
      _notifications = notificationsJson
          .map((jsonString) => AppNotification.fromJson(jsonDecode(jsonString)))
          .toList();
      _unreadCount = _notifications.where((n) => !n.isRead).length;
    }
  }

  // Save notifications to SharedPreferences
  Future<void> saveToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> notificationsJson = _notifications
        .map((notification) => jsonEncode(notification.toJson()))
        .toList();
    await prefs.setStringList('app_notifications', notificationsJson);
  }

  // Add a notification with debouncing
  void addNotification({
    required String title,
    required String body,
    required AppNotificationType type,
    required String alertCategory,
    String? entityId,  // Optional entity ID for more specific debouncing
    Map<String, dynamic>? data,
  }) {
    // Create a unique key for this type of alert
    String alertKey = entityId != null ? "${alertCategory}_${entityId}" : alertCategory;

    // Check if we're within the cooldown period
    DateTime now = DateTime.now();
    if (_lastAlertTimestamps.containsKey(alertKey)) {
      int cooldownMinutes = _alertCooldownMinutes[alertCategory] ?? 15; // Default to 15 minutes
      DateTime earliestNextAlert = _lastAlertTimestamps[alertKey]!.add(Duration(minutes: cooldownMinutes));

      if (now.isBefore(earliestNextAlert)) {
        print("Skipping notification for $alertKey: Within cooldown period");
        return; // Skip this notification - still in cooldown
      }
    }

    // If we got here, create the notification
    final newNotification = AppNotification(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: title,
        body: body,
        timestamp: now,
        type: type,
        data: data ?? {"alert_category": alertCategory}
    );

    // Update the last timestamp for this alert type
    _lastAlertTimestamps[alertKey] = now;

    // Add the notification to our list
    _notifications.insert(0, newNotification);
    if (!newNotification.isRead) {
      _unreadCount++;
    }

    // Save to persistent storage
    saveToPrefs();
  }

  // System offline error with debouncing
  void addSystemOfflineError(String entityId, String errorDetails) {
    addNotification(
      title: "Solar System Alert",
      body: "Cannot reach $entityId. Might be offline/misconfigured. Error: ${errorDetails.substring(0, min(errorDetails.length, 50))}",
      type: AppNotificationType.error,
      alertCategory: "system_offline",
      entityId: entityId,
    );
  }

  // Zero production error with debouncing
  void addZeroProductionError(double powerValueKw, String unit) {
    addNotification(
        title: "Solar Production Alert",
        body: "System reporting no/low power ($powerValueKw $unit) during daytime. Please check.",
        type: AppNotificationType.solarAlert,
        alertCategory: "zero_production"
    );
  }

  // General methods to access state
  List<AppNotification> get notifications => _notifications;
  int get unreadCount => _unreadCount;

  void markAsRead(String notificationId) {
    final index = _notifications.indexWhere((n) => n.id == notificationId);
    if (index != -1 && !_notifications[index].isRead) {
      _notifications[index].isRead = true;
      _unreadCount = max(0, _unreadCount - 1);
      saveToPrefs();
    }
  }

  void markAllAsRead() {
    for (var notification in _notifications) {
      notification.isRead = true;
    }
    _unreadCount = 0;
    saveToPrefs();
  }

  void clearAllRead() {
    _notifications.removeWhere((n) => n.isRead);
    saveToPrefs();
  }
}