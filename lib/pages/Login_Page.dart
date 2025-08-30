import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter/services.dart';
import 'package:smart_solar_app/pages/register_page.dart';
import 'dart:io';
import 'package:smart_solar_app/service/home_assistant_service.dart';
import 'package:smart_solar_app/pages/solar_system_workflow_page.dart';
import 'package:smart_solar_app/main.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'dart:convert'; // Import this to use jsonEncode

class LoginPage extends StatefulWidget {
  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool _rememberMe = false;
  bool _isBiometricAvailable = false;
  bool _isLoading = false;
  String? _errorMessage;

  final LocalAuthentication _localAuth = LocalAuthentication();

  @override
  void initState() {
    super.initState();
    _checkBiometricSupport();
    _loadSavedCredentials();

    // Add listeners to text controllers to handle credential clearing
    emailController.addListener(_onCredentialsChanged);
    passwordController.addListener(_onCredentialsChanged);
  }

  Future<void> _checkBiometricSupport() async {
    try {
      final canAuthenticateWithBiometrics = await _localAuth.canCheckBiometrics;
      final canAuthenticate = canAuthenticateWithBiometrics || await _localAuth.isDeviceSupported();

      setState(() {
        _isBiometricAvailable = canAuthenticate;
      });

      // If device supports biometrics and user has previously enabled "Remember Me"
      final prefs = await SharedPreferences.getInstance();
      final shouldRemember = prefs.getBool('remember_me') ?? false;

      if (_isBiometricAvailable && shouldRemember) {
        // Attempt biometric auth on startup
        _authenticateWithBiometrics();
      }
    } on PlatformException catch (e) {
      print("Error checking biometric support: $e");
      setState(() {
        _isBiometricAvailable = false;
      });
    }
  }

  Future<void> _authenticateWithBiometrics() async {
    try {
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Authenticate to access your account',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );

      if (didAuthenticate) {
        final prefs = await SharedPreferences.getInstance();
        final savedEmail = prefs.getString('saved_email');
        final savedPassword = prefs.getString('saved_password');

        if (savedEmail != null && savedPassword != null) {
          if (mounted) {
            setState(() {
              // Ensure "Remember me" is active when using biometrics to prevent credential deletion
              _rememberMe = true;
            });
          }
          emailController.text = savedEmail;
          passwordController.text = savedPassword;
          // Automatically log in
          _login();
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('No saved credentials found. Please log in manually first.')),
            );
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Authentication cancelled.')),
          );
        }
      }
    } on PlatformException catch (e) {
      print("Authentication error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Biometric error: ${e.message}')),
        );
      }
    }
  }

  Future<void> _loadSavedCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final shouldRemember = prefs.getBool('remember_me') ?? false;
      final savedEmail = prefs.getString('saved_email');
      final savedPassword = prefs.getString('saved_password');

      print('DEBUG: Loading saved credentials - remember_me: $shouldRemember');
      print('DEBUG: Saved email exists: ${savedEmail != null}');
      print('DEBUG: Saved password exists: ${savedPassword != null}');

      if (shouldRemember && savedEmail != null && savedPassword != null) {
        if (mounted) {
          setState(() {
            emailController.text = savedEmail;
            passwordController.text = savedPassword;
            _rememberMe = true;
          });
          print('DEBUG: Credentials loaded successfully');
        }
      } else {
        print('DEBUG: No saved credentials found or remember_me is false');
      }
    } catch (e) {
      print('DEBUG: Error loading saved credentials: $e');
    }
  }

  Future<void> _saveCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final email = emailController.text.trim();
      final password = passwordController.text.trim();

      print('DEBUG: Saving credentials - remember_me: $_rememberMe');
      print('DEBUG: Email to save: ${email.isNotEmpty ? "exists" : "empty"}');
      print('DEBUG: Password to save: ${password.isNotEmpty ? "exists" : "empty"}');

      if (_rememberMe && email.isNotEmpty && password.isNotEmpty) {
        await prefs.setString('saved_email', email);
        await prefs.setString('saved_password', password);
        await prefs.setBool('remember_me', true);
        print('DEBUG: Credentials saved successfully');
      } else {
        // Clear saved credentials if "Remember Me" is turned off or fields are empty
        await prefs.remove('saved_email');
        await prefs.remove('saved_password');
        await prefs.setBool('remember_me', false);
        print('DEBUG: Credentials cleared');
      }
    } catch (e) {
      print('DEBUG: Error saving credentials: $e');
    }
  }

  void _onCredentialsChanged() {
    // If user manually clears credentials and "Remember Me" is checked, uncheck it
    if (_rememberMe && (emailController.text.isEmpty || passwordController.text.isEmpty)) {
      setState(() {
        _rememberMe = false;
      });
      // Clear saved credentials
      _saveCredentials();
    }
  }

  Future<String> _getDeviceId() async {
    final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;

      // Create a truly unique device ID by combining multiple hardware identifiers
      // This ensures each device gets a unique ID even if they have similar names
      final List<String> identifiers = [
        androidInfo.id,                    // Device ID
        androidInfo.serialNumber,          // Serial number
        androidInfo.fingerprint,           // Build fingerprint
        androidInfo.version.sdkInt.toString(), // SDK version
        androidInfo.hardware,              // Hardware type
        androidInfo.product,               // Product name
        androidInfo.device,                // Device name
        androidInfo.manufacturer,          // Manufacturer
        androidInfo.brand,                 // Brand
        androidInfo.model,                 // Model
      ];

      // Filter out null/empty values and create a unique hash
      final validIdentifiers = identifiers.where((id) => id.isNotEmpty && id != "unknown").toList();
      final combinedString = validIdentifiers.join("_");

      // Create a hash to ensure consistent length and uniqueness
      final hashCode = combinedString.hashCode.abs();
      final uniqueId = "${androidInfo.brand}_${androidInfo.model}_${hashCode}";

      print('DEBUG: Generated device ID: $uniqueId');
      print('DEBUG: Raw identifiers: $validIdentifiers');

      return uniqueId;
    } else if (Platform.isIOS) {
      final IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
      final List<String> identifiers = [
        iosInfo.identifierForVendor ?? "unknown_vendor",
        iosInfo.name,
        iosInfo.model,
        iosInfo.systemVersion,
        iosInfo.localizedModel ?? "unknown_model",
      ];

      final validIdentifiers = identifiers.where((id) => id.isNotEmpty && id != "unknown").toList();
      final combinedString = validIdentifiers.join("_");
      final hashCode = combinedString.hashCode.abs();
      final uniqueId = "${iosInfo.name}_${iosInfo.model}_$hashCode";

      print('DEBUG: Generated iOS device ID: $uniqueId');
      return uniqueId;
    }
    return "unknown_device";
  }

  Future<String> _getDeviceName() async {
    final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;

      // Create a truly unique device name by combining multiple identifiers
      final List<String> nameParts = [
        androidInfo.brand,
        androidInfo.model,
        androidInfo.version.release,
        androidInfo.serialNumber.length >= 6
            ? androidInfo.serialNumber.substring(0, 6)
            : androidInfo.serialNumber,
        androidInfo.fingerprint.length >= 8
            ? androidInfo.fingerprint.substring(0, 8)
            : androidInfo.fingerprint,
      ];

      // Filter out null/empty values and create a unique name
      final validParts = nameParts.where((part) => part.isNotEmpty && part != "unknown").toList();
      final uniqueName = validParts.join(" - ");

      print('DEBUG: Generated Android device name: $uniqueName');
      return uniqueName;
    } else if (Platform.isIOS) {
      final IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
      final List<String> nameParts = [
        iosInfo.name,
        iosInfo.model,
        iosInfo.systemVersion,
        iosInfo.localizedModel ?? "unknown_model",
      ];

      final validParts = nameParts.where((part) => part.isNotEmpty && part != "unknown").toList();
      final uniqueName = validParts.join(" - ");

      print('DEBUG: Generated iOS device name: $uniqueName');
      return uniqueName;
    }
    return "Unknown Device";
  }

  // Send FCM token to Home Assistant
  Future<void> _sendFcmTokenToHA() async {
    try {
      // Get the current FCM token (don't delete it first - that's dangerous!)
      print('DEBUG: Getting current FCM token for login...');
      final fcmToken = await FirebaseMessaging.instance.getToken();

      if (fcmToken != null && fcmToken.isNotEmpty) {
        print('DEBUG: FCM token obtained: ${fcmToken.substring(0, 8)}...${fcmToken.substring(fcmToken.length - 4)}');

        // Verify this token is valid and not empty
        if (fcmToken.length < 100) {
          print('⚠️ WARNING: FCM token seems too short (${fcmToken.length} chars). This might not be a valid FCM token.');
        }

        // Use HomeAssistantService to send the token
        const String haFcmTokenEntityId = "input_text.smart_solar_app_fcm_token";
        final success = await HomeAssistantService.updateEntityState(haFcmTokenEntityId, fcmToken);

        if (success) {
          print('✅ FCM token successfully sent to Home Assistant during login');
          print('DEBUG: Token sent to entity: $haFcmTokenEntityId');
        } else {
          print('⚠️ Failed to send FCM token to Home Assistant during login');
        }
      } else {
        print('❌ No FCM token available to send');
      }
    } catch (e) {
      print('ERROR: Exception while sending FCM token to Home Assistant during login: $e');
      rethrow;
    }
  }

  Future<void> _login() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Email and password are required';
        _isLoading = false;
      });
      return;
    }

    try {
      // Step 1: Sign in with Firebase Authentication
      final UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = userCredential.user;
      if (user == null) throw Exception("Login failed, user not found.");

      // Step 2: Session Management - Prevent multiple device logins
      final deviceId = await _getDeviceId();
      final deviceName = await _getDeviceName();
      final userDocRef = FirebaseFirestore.instance.collection('users').doc(user.uid);

      print('DEBUG: Login attempt - Device ID: $deviceId');
      print('DEBUG: Login attempt - Device Name: $deviceName');

      // CRITICAL: Check if this account is already logged in on ANY device
      final userDoc = await userDocRef.get();

      if (userDoc.exists) {
        final data = userDoc.data()!;
        final currentActiveDeviceId = data['activeDeviceId'];
        final currentActiveDeviceName = data['activeDeviceName'];
        final isCurrentlyLoggedIn = data['isLoggedIn'] ?? false;

        // ALLOW RE-LOGIN if this is the same device (app restart scenario)
        if (currentActiveDeviceId == deviceId) {
          // Same device, allow re-login even if marked as logged in
          // This handles app restart scenarios
          print('DEBUG: Same device detected, allowing re-login');
          print('DEBUG: Current active device ID: $currentActiveDeviceId');
          print('DEBUG: New device ID: $deviceId');
        }
        // BLOCK LOGIN if another device is already active
        else if (currentActiveDeviceId != null && currentActiveDeviceId != deviceId) {
          print('DEBUG: DEVICE CONFLICT DETECTED!');
          print('DEBUG: Current active device ID: $currentActiveDeviceId');
          print('DEBUG: New device ID: $deviceId');
          print('DEBUG: Current active device name: $currentActiveDeviceName');
          print('DEBUG: New device name: $deviceName');

          setState(() {
            _errorMessage = '🚫 ACCESS DENIED: This account is already active on device: $currentActiveDeviceName\n\nYou must logout from the other device first.';
            _isLoading = false;
          });
          await FirebaseAuth.instance.signOut();
          return;
        }

        // BLOCK LOGIN if marked as logged in but device ID doesn't match
        else if (isCurrentlyLoggedIn && currentActiveDeviceId != deviceId) {
          setState(() {
            _errorMessage = '🚫 ACCESS DENIED: This account is already logged in on another device.\n\nYou must logout from the other device first.';
            _isLoading = false;
          });
          await FirebaseAuth.instance.signOut();
          return;
        }

        // Clear any stale login flags
        if (isCurrentlyLoggedIn && currentActiveDeviceId == null) {
          await userDocRef.update({
            'isLoggedIn': false,
            'lastLogout': FieldValue.serverTimestamp(),
          });
        }
      }



      // Set this device as the active device
      await userDocRef.set({
        'activeDeviceId': deviceId,
        'activeDeviceName': deviceName,
        'lastLogin': FieldValue.serverTimestamp(),
        'isLoggedIn': true,
      }, SetOptions(merge: true));

      // Additional security: Force logout any other devices that might be logged in
      // This ensures only one device can be active at any time
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
        'activeDeviceId': deviceId,
        'activeDeviceName': deviceName,
        'isLoggedIn': true,
        'lastLogin': FieldValue.serverTimestamp(),
      });

      // Device management is now handled above

      // Step 3: Fetch ALL configs from Firestore and save locally
      final prefs = await SharedPreferences.getInstance();
      bool solarSetupComplete = false;
      bool previewShown = false;

      // Get the user document again for configuration loading
      final userDocForConfig = await userDocRef.get();
      if (userDocForConfig.exists) {
        final data = userDocForConfig.data()!;

        // Load user profile information
        if (data.containsKey('full_name')) {
          await prefs.setString('registered_full_name', data['full_name']);
          print('DEBUG: Loaded full_name from Firestore: ${data['full_name']}');
        } else {
          print('DEBUG: No full_name found in Firestore data');
        }
        if (data.containsKey('phone')) {
          await prefs.setString('registered_phone', data['phone']);
          print('DEBUG: Loaded phone from Firestore: ${data['phone']}');
        }

        // Load HA credentials
        if (data.containsKey('ha_url')) await prefs.setString('ha_url', data['ha_url']);
        if (data.containsKey('ha_token')) await prefs.setString('ha_token', data['ha_token']);

        if (data.containsKey('setup_flags')) {
          solarSetupComplete = data['setup_flags']['solar_setup_completed'] ?? false;
          previewShown = data['setup_flags']['device_preview_shown'] ?? false;
        }

        if (data.containsKey('solar_system_config')) await prefs.setString('solarSystemConfig', jsonEncode(data['solar_system_config']));
        if (data.containsKey('selected_ha_devices')) await prefs.setString('saved_selected_ha_entities', jsonEncode(data['selected_ha_devices']));

        await prefs.setBool('solar_setup_completed', solarSetupComplete);
        await prefs.setBool('device_preview_shown', previewShown);
      }

      // Step 4: Proceed with app flow
      await _saveCredentials();
      final haUrl = prefs.getString('ha_url');
      final haToken = prefs.getString('ha_token');

      // *** MODIFICATION STARTS HERE ***
      // Final safeguard: ensure credentials were actually loaded before proceeding.
      if (haUrl == null || haToken == null || haUrl.isEmpty || haToken.isEmpty) {
        throw Exception("HA credentials could not be loaded from your cloud account. Please try again or re-register if the issue persists.");
      }

      HomeAssistantService.setCredentials(url: haUrl, accessToken: haToken);
      // *** MODIFICATION ENDS HERE ***

      // Step 5: Send FCM token to Home Assistant for this device
      try {
        print('DEBUG: About to send FCM token to Home Assistant...');
        print('DEBUG: HA URL: ${haUrl.substring(0, 20)}...');
        print('DEBUG: HA Token available: ${haToken.isNotEmpty ? "Yes" : "No"}');

        await _sendFcmTokenToHA();
        print('FCM token sent to Home Assistant for device login');
      } catch (e) {
        print('Warning: Could not send FCM token to Home Assistant: $e');
        // Don't block login if FCM token sending fails
      }

      // Navigation logic
      if (solarSetupComplete && previewShown) {
        Navigator.pushReplacementNamed(context, '/dashboard');
      } else if (!solarSetupComplete) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SolarSystemWorkflowPage()));
      } else {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeAssistantDevicePreviewPage()));
      }

    } on FirebaseAuthException catch (e) {
      setState(() {
        if (e.code == 'user-not-found' || e.code == 'wrong-password' || e.code == 'invalid-credential') {
          _errorMessage = 'Invalid email or password.';
        } else {
          _errorMessage = 'Login error: ${e.message}';
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        if (e.toString().contains('DEVICE_CONFLICT:')) {
          final deviceName = e.toString().split('DEVICE_CONFLICT:')[1];
          _errorMessage = 'This account is already active on device: $deviceName\n\nPlease logout from the other device first.';
        } else {
          _errorMessage = 'An unexpected error occurred: $e';
        }
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24.0, 8.0, 24.0, 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/images/logo.png',
                    height: 200,
                    fit: BoxFit.contain,
                  ),
                ),
                SizedBox(height: 32),

                if (_errorMessage != null)
                  Container(
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: Colors.red),
                    ),
                  ),

                SizedBox(height: 16),

                TextField(
                  controller: emailController,
                  decoration: InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email),
                    border: OutlineInputBorder(),
                    suffixIcon: _rememberMe && emailController.text.isNotEmpty
                        ? Icon(Icons.check_circle, color: Colors.green, size: 20)
                        : null,
                  ),
                  keyboardType: TextInputType.emailAddress,
                ),
                SizedBox(height: 16),

                TextField(
                  controller: passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock),
                    border: OutlineInputBorder(),
                    suffixIcon: _rememberMe && passwordController.text.isNotEmpty
                        ? Icon(Icons.check_circle, color: Colors.green, size: 20)
                        : null,
                  ),
                ),
                SizedBox(height: 8),

                Row(
                  children: [
                    Checkbox(
                      value: _rememberMe,
                      onChanged: (value) async {
                        setState(() {
                          _rememberMe = value ?? false;
                        });

                        // Save the preference immediately
                        if (value == true && emailController.text.isNotEmpty && passwordController.text.isNotEmpty) {
                          await _saveCredentials();
                        } else if (value == false) {
                          await _saveCredentials();
                        }
                      },
                    ),
                    Text('Remember me'),
                    Spacer(),
                    TextButton(
                      onPressed: () {
                        // Implement forgot password flow
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Forgot password feature coming soon'))
                        );
                      },
                      child: Text('Forgot Password?'),
                    ),
                  ],
                ),

                SizedBox(height: 24),

                ElevatedButton(
                  onPressed: _isLoading ? null : _login,
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? CircularProgressIndicator(color: Colors.white)
                      : Text('LOGIN'),
                ),

                SizedBox(height: 16),

                if (_isBiometricAvailable)
                  ElevatedButton.icon(
                    icon: Icon(Icons.fingerprint),
                    label: Text('Login with Biometrics'),
                    onPressed: _authenticateWithBiometrics,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey.shade200,
                      foregroundColor: Colors.black87,
                    ),
                  ),

                SizedBox(height: 24),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text("Don't have an account?"),
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => RegisterPage()),
                        );
                      },
                      child: Text('Register'),
                    ),
                  ],
                ),

                SizedBox(height: 32),

                // Enhanced by Ebsher Energy Systems text
                Center(
                  child: Text(
                    'Enhanced by Ebsher Energy Systems',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    // Remove listeners
    emailController.removeListener(_onCredentialsChanged);
    passwordController.removeListener(_onCredentialsChanged);

    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }
}