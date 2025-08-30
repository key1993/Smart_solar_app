// lib/models/app_notification.dart
import 'dart:convert';

// Defines the different categories for notifications
enum AppNotificationType { error, warning, info, solarAlert, gridAlert }

class AppNotification {
  final String id;
  final String title;
  final String body;
  final DateTime timestamp;
  final AppNotificationType type;
  final Map<String, dynamic>? data; // Optional payload from FCM
  bool isRead;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    required this.type,
    this.data,
    this.isRead = false,
  });

  // Methods for storing notifications in SharedPreferences
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'timestamp': timestamp.toIso8601String(),
    'type': type.toString(),
    'data': data,
    'isRead': isRead,
  };

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
    id: json['id'],
    title: json['title'],
    body: json['body'],
    timestamp: DateTime.parse(json['timestamp']),
    type: AppNotificationType.values.firstWhere(
          (e) => e.toString() == json['type'],
      orElse: () => AppNotificationType.info, // Default to 'info' if type is unknown
    ),
    data: json['data'] != null ? Map<String, dynamic>.from(json['data']) : null,
    isRead: json['isRead'] ?? false,
  );
}