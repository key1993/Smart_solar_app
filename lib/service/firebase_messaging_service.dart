// lib/services/firebase_messaging_service.dart

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:convert';
import 'dart:math'; // For min

// Assuming firebase_options.dart is in lib/widgets/
import 'package:smart_solar_app/firebase_options.dart';// Assuming home_assistant_service.dart is in lib/service/
import 'package:smart_solar_app/service/home_assistant_service.dart';


@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (kDebugMode) {
    print("Handling a background message from firebase_messaging_service.dart: ${message.messageId}");
    // ... (other background debugs)
  }
}

class FirebaseMessagingService {
  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  late FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin;
  static const String HA_FCM_TOKEN_ENTITY_ID = "input_text.smart_solar_app_fcm_token"; // VERIFY THIS ID

  String? _currentToken;
  String? get currentToken => _currentToken; // Getter for the token

  Future<void> initialize(FlutterLocalNotificationsPlugin localNotificationsPluginInstance) async {
    _flutterLocalNotificationsPlugin = localNotificationsPluginInstance;

    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true, announcement: false, badge: true, carPlay: false,
      criticalAlert: false, provisional: false, sound: true,
    );

    if (kDebugMode) {
      print('User granted FCM permission: ${settings.authorizationStatus}');
    }

    _currentToken = await _firebaseMessaging.getToken();
    if (kDebugMode) {
      print("DEBUG FCMService: Firebase Token obtained during init: ${_currentToken != null ? _currentToken!.substring(0,min(_currentToken!.length, 20))+"..." : "null"}");
    }
    // Don't send token here yet, wait for HA login. sendTokenToHA will be called from login page.

    _firebaseMessaging.onTokenRefresh.listen((String newToken) async {
      if (kDebugMode) {
        print("DEBUG FCMService: Token refreshed: ${newToken.substring(0,min(newToken.length, 20))}...");
      }
      _currentToken = newToken;
      // If user is already logged into HA (credentials are set), send the refreshed token
      if (HomeAssistantService.baseUrl.isNotEmpty && HomeAssistantService.accessToken.isNotEmpty) {
        await sendTokenToHA(_currentToken); // Use the class method
      }
    });

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      // ... (your existing foreground message handling with _flutterLocalNotificationsPlugin.show) ...
      if (kDebugMode) {
        print('Foreground FCM (Service): Got a message!');
        print('Foreground FCM (Service): Message data: ${message.data}');
      }
      RemoteNotification? notification = message.notification;
      if (notification != null) {
        if (kDebugMode) {
          print('Foreground FCM (Service): Displaying local notification for: ${notification.title}');
        }
        _flutterLocalNotificationsPlugin.show(
          notification.hashCode,
          notification.title,
          notification.body,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'foreground_app_notifications_service', // Unique Channel ID
              'App Foreground Service Notifications', // Channel Name
              channelDescription: 'Notifications displayed by service when app is in foreground.',
              importance: Importance.max,
              priority: Priority.high,
              icon: '@mipmap/ic_launcher',
            ),
            iOS: DarwinNotificationDetails(presentSound: true),
          ),
          payload: jsonEncode(message.data), // jsonEncode is now defined
        );
      }
    });

    FirebaseMessaging.instance.getInitialMessage().then((RemoteMessage? message) { /* ... */ });
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) { /* ... */ });
  }

  Future<void> sendTokenToHA(String? tokenToSend) async {
    if (tokenToSend == null || tokenToSend.isEmpty) { // Check if token is null or empty
      if (kDebugMode) print("DEBUG FCMService: Token is null or empty. Not sending to HA.");
      return;
    }
    if (HomeAssistantService.baseUrl.isEmpty || HomeAssistantService.accessToken.isEmpty) {
      if (kDebugMode) print("DEBUG FCMService: HA credentials not yet available. Token for $HA_FCM_TOKEN_ENTITY_ID not sent yet.");
      return;
    }

    // *** MODIFICATION IS HERE ***
    print("DEBUG FCMService: Force sending FCM token to Home Assistant ($HA_FCM_TOKEN_ENTITY_ID)...");

    bool success = await HomeAssistantService.updateEntityState(HA_FCM_TOKEN_ENTITY_ID, tokenToSend);
    if (success) {
      if (kDebugMode) print("DEBUG FCMService: FCM token successfully reported as sent to HA.");
    } else {
      if (kDebugMode) print("DEBUG FCMService: Failed to send FCM token to HA. Check HomeAssistantService logs.");
    }
  }
}