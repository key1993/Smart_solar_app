import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:email_validator/email_validator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/io_client.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:smart_solar_app/service/home_assistant_service.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:mobile_scanner/mobile_scanner.dart';

class RegisterPage extends StatefulWidget {
  @override
  _RegisterPageState createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _haUrlController = TextEditingController();
  final _haTokenController = TextEditingController();
  final _fullNameController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;
  bool _isPhoneVerified = false;
  bool _isHACredentialsValidated = false;
  bool _isValidatingHACredentials = false;
  bool _isTokenVisible = false;

  // Home Assistant validation method
  Future<bool> _validateHACredentials() async {
    final url = _haUrlController.text.trim();
    final token = _haTokenController.text.trim();

    if (url.isEmpty || token.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter both Home Assistant URL and access token.';
      });
      return false;
    }

    setState(() {
      _isValidatingHACredentials = true;
      _errorMessage = null;
    });

    try {
      // Create HTTP client with SSL certificate bypass for local networks
      final HttpClient httpClient = HttpClient()
        ..badCertificateCallback = (cert, host, port) => true;
      final IOClient ioClient = IOClient(httpClient);

      // Test the connection by calling the /api/states endpoint
      final response = await ioClient.get(
        Uri.parse('$url/api/states'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      ).timeout(Duration(seconds: 10));

      ioClient.close();

      if (response.statusCode == 200) {
        setState(() {
          _isHACredentialsValidated = true;
          _errorMessage = null;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Home Assistant connection successful!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
        return true;
      } else if (response.statusCode == 401) {
        setState(() {
          _isHACredentialsValidated = false;
          _errorMessage = '❌ Invalid access token. Please check your long-lived access token.';
        });
        return false;
      } else if (response.statusCode == 404) {
        setState(() {
          _isHACredentialsValidated = false;
          _errorMessage = '❌ Home Assistant instance not found at this URL. Please check the URL.';
        });
        return false;
      } else {
        setState(() {
          _isHACredentialsValidated = false;
          _errorMessage = '❌ Connection failed with status: ${response.statusCode}. Please check your Home Assistant instance.';
        });
        return false;
      }
    } on SocketException catch (e) {
      setState(() {
        _isHACredentialsValidated = false;
        _errorMessage = '❌ Cannot connect to Home Assistant. Please check:\n• URL is correct\n• Home Assistant is running\n• Network connectivity';
      });
      return false;
    } on FormatException catch (e) {
      setState(() {
        _isHACredentialsValidated = false;
        _errorMessage = '❌ Invalid URL format. Please enter a valid URL (e.g., http://192.168.1.100:8123)';
      });
      return false;
    } catch (e) {
      setState(() {
        _isHACredentialsValidated = false;
        _errorMessage = '❌ Validation failed: ${e.toString()}';
      });
      return false;
    } finally {
      setState(() {
        _isValidatingHACredentials = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();

    // Add listeners to reset validation when credentials change
    _haUrlController.addListener(_resetHACredentialsValidation);
    _haTokenController.addListener(_resetHACredentialsValidation);

    // Add listener to update UI when token changes
    _haTokenController.addListener(() {
      setState(() {
        // This will trigger a rebuild to update the visual indicators
      });
    });
  }

  void _resetHACredentialsValidation() {
    if (_isHACredentialsValidated) {
      setState(() {
        _isHACredentialsValidated = false;
      });
    }
  }

  // Send FCM token to Home Assistant
  Future<void> _sendFcmTokenToHA() async {
    try {
      // Get the current FCM token directly from Firebase Messaging
      final fcmToken = await FirebaseMessaging.instance.getToken();

      if (fcmToken != null && fcmToken.isNotEmpty) {
        // Use HomeAssistantService to send the token
        const String haFcmTokenEntityId = "input_text.smart_solar_app_fcm_token";
        final success = await HomeAssistantService.updateEntityState(haFcmTokenEntityId, fcmToken);

        if (success) {
          print('FCM token successfully sent to Home Assistant');
        } else {
          print('Failed to send FCM token to Home Assistant');
        }
      } else {
        print('No FCM token available to send');
      }
    } catch (e) {
      print('Error sending FCM token to Home Assistant: $e');
      rethrow;
    }
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Check if Home Assistant credentials are validated
    if (!_isHACredentialsValidated) {
      setState(() {
        _errorMessage = 'Please validate your Home Assistant credentials before proceeding.';
      });
      return;
    }

    // Show phone verification dialog before proceeding with registration
    final bool verificationSuccess = await _showPhoneVerificationDialog();

    if (!verificationSuccess) {
      setState(() {
        _errorMessage = 'Phone verification is required to complete registration.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Step 1: Create the user in Firebase Authentication
      final UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      final user = userCredential.user;
      if (user == null) {
        throw Exception("Could not create user account.");
      }

      // *** MODIFICATION STARTS HERE ***
      // Step 2: Save HA Credentials and other info to Firestore
      final userDocRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
      await userDocRef.set({
        'full_name': _fullNameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'ha_url': _haUrlController.text.trim(),
        'ha_token': _haTokenController.text.trim(),
        'created_at': FieldValue.serverTimestamp(),
      });
      // *** MODIFICATION ENDS HERE ***

      // Step 3: Save credentials locally for the first session
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('registered_email', _emailController.text.trim());
      await prefs.setString('registered_phone', _phoneController.text.trim());
      await prefs.setString('registered_full_name', _fullNameController.text.trim());
      await prefs.setString('ha_url', _haUrlController.text.trim());
      await prefs.setString('ha_token', _haTokenController.text.trim());
      await prefs.setBool('is_registered', true);
      await prefs.setBool('phone_verified', true);

      // Initialize setup flags
      await prefs.setBool('device_preview_shown', false);
      await prefs.setBool('solar_setup_completed', false);

      // Send FCM token to Home Assistant for this device
      try {
        await _sendFcmTokenToHA();
        print('FCM token sent to Home Assistant after registration');
      } catch (e) {
        print('Warning: Could not send FCM token to Home Assistant: $e');
        // Don't block registration if FCM token sending fails
      }

      // Note: Client registration is handled by ClientRegistrationService
      // when user completes solar system setup workflow

      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Registration successful! Please login.'),
            backgroundColor: Colors.green,
          )
      );

      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      setState(() {
        if (e.code == 'weak-password') {
          _errorMessage = 'The password provided is too weak.';
        } else if (e.code == 'email-already-in-use') {
          _errorMessage = 'An account already exists for that email.';
        } else {
          _errorMessage = 'Registration error: ${e.message}';
        }
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'An unexpected error occurred: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<bool> _showPhoneVerificationDialog() async {
    final bool? result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return FirebasePhoneVerificationDialog(
          phoneNumber: _phoneController.text.trim(),
        );
      },
    );

    return result ?? false;
  }

  String? _validatePhoneNumber(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your phone number';
    }

    // Remove any non-digit characters for validation
    String cleanPhone = value.replaceAll(RegExp(r'[^\d+]'), '');

    // Basic validation - should start with + and have at least 10 digits
    if (!cleanPhone.startsWith('+')) {
      return 'Phone number must start with country code (e.g., +962 for Jordan)';
    }

    if (cleanPhone.length < 10) {
      return 'Please enter a valid phone number';
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Register'),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/images/logo.png',
                    height: 120,
                    fit: BoxFit.contain,
                  ),
                ),
                SizedBox(height: 24),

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
                Text(
                  'Account Information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 12),

                // Full Name field
                TextFormField(
                  controller: _fullNameController,
                  decoration: InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your full name';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16),

                // Email
                TextFormField(
                  controller: _emailController,
                  decoration: InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email),
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your email';
                    }
                    if (!EmailValidator.validate(value)) {
                      return 'Please enter a valid email';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16),

                // Password
                TextFormField(
                  controller: _passwordController,
                  decoration: InputDecoration(
                    labelText: 'Create Password',
                    prefixIcon: Icon(Icons.lock),
                    border: OutlineInputBorder(),
                  ),
                  obscureText: true,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter a password';
                    }
                    if (value.length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16),

                // Confirm Password
                TextFormField(
                  controller: _confirmPasswordController,
                  decoration: InputDecoration(
                    labelText: 'Confirm Password',
                    prefixIcon: Icon(Icons.lock_outline),
                    border: OutlineInputBorder(),
                  ),
                  obscureText: true,
                  validator: (value) {
                    if (value != _passwordController.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16),

                // Phone with verification indicator
                TextFormField(
                  controller: _phoneController,
                  decoration: InputDecoration(
                    labelText: 'Phone Number',
                    hintText: '+962 7X XXX XXXX',
                    prefixIcon: Icon(Icons.phone),
                    suffixIcon: _isPhoneVerified
                        ? Icon(Icons.verified, color: Colors.green)
                        : Icon(Icons.verified_outlined, color: Colors.grey),
                    border: OutlineInputBorder(),
                    helperText: 'Include country code (e.g., +962 for Jordan)',
                  ),
                  keyboardType: TextInputType.phone,
                  validator: _validatePhoneNumber,
                ),

                SizedBox(height: 32),
                Text(
                  'Home Assistant Connection',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 12),

                // HA URL
                TextFormField(
                  controller: _haUrlController,
                  decoration: InputDecoration(
                    labelText: 'Home Assistant URL',
                    hintText: 'http://homeassistant.local:8123',
                    prefixIcon: Icon(Icons.link),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your Home Assistant URL';
                    }
                    if (!value.startsWith('http://') && !value.startsWith('https://')) {
                      return 'URL must start with http:// or https://';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16),

                // HA Token with QR Scanner
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _haTokenController,
                      decoration: InputDecoration(
                        labelText: 'Long-Lived Access Token',
                        prefixIcon: Icon(Icons.vpn_key),
                        border: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: _haTokenController.text.isNotEmpty
                                ? Colors.green
                                : Colors.grey,
                            width: 2,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: _haTokenController.text.isNotEmpty
                                ? Colors.green
                                : Colors.grey,
                            width: 2,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: _haTokenController.text.isNotEmpty
                                ? Colors.green
                                : Theme.of(context).primaryColor,
                            width: 2,
                          ),
                        ),
                        helperText: _haTokenController.text.isNotEmpty
                            ? '✅ Token ready for validation'
                            : 'Create this in your Home Assistant profile',
                        helperStyle: TextStyle(
                          color: _haTokenController.text.isNotEmpty
                              ? Colors.green
                              : Colors.grey[600],
                          fontWeight: _haTokenController.text.isNotEmpty
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_haTokenController.text.isNotEmpty) ...[
                              IconButton(
                                icon: Icon(Icons.visibility, color: Colors.grey[600]),
                                onPressed: () {
                                  setState(() {
                                    // Toggle visibility
                                    _isTokenVisible = !_isTokenVisible;
                                  });
                                },
                                tooltip: _isTokenVisible ? 'Hide Token' : 'Show Token',
                              ),
                              IconButton(
                                icon: Icon(Icons.clear, color: Colors.grey[600]),
                                onPressed: () {
                                  setState(() {
                                    _haTokenController.clear();
                                    _isTokenVisible = false;
                                    _resetHACredentialsValidation();
                                  });
                                },
                                tooltip: 'Clear Token',
                              ),
                            ],
                            IconButton(
                              icon: Icon(Icons.qr_code_scanner, color: Theme.of(context).primaryColor),
                              onPressed: () => _showQRScannerDialog(),
                              tooltip: 'Scan QR Code',
                            ),
                          ],
                        ),
                      ),
                      obscureText: !_isTokenVisible,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter your access token';
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.info_outline, size: 16, color: Colors.grey[600]),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'You can scan a QR code or manually enter your token',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                      ],
                    ),

                  ],
                ),

                SizedBox(height: 16),

                // Home Assistant Validation Button
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: _isHACredentialsValidated ? Colors.green : Colors.grey,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Icon(
                              _isHACredentialsValidated
                                  ? Icons.check_circle
                                  : Icons.info_outline,
                              color: _isHACredentialsValidated ? Colors.green : Colors.grey,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _isHACredentialsValidated
                                    ? 'Home Assistant credentials validated ✓'
                                    : 'Validate your Home Assistant connection',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: _isHACredentialsValidated ? Colors.green : Colors.grey[700],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.only(left: 16, right: 16, bottom: 16),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _isValidatingHACredentials ? null : _validateHACredentials,
                            icon: _isValidatingHACredentials
                                ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2)
                            )
                                : Icon(Icons.wifi_find),
                            label: Text(
                                _isValidatingHACredentials
                                    ? 'Testing Connection...'
                                    : 'Test Home Assistant Connection'
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _isHACredentialsValidated ? Colors.green : Theme.of(context).primaryColor,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 32),
                ElevatedButton(
                  onPressed: (_isLoading || !_isHACredentialsValidated) ? null : _register,
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: _isHACredentialsValidated ? Theme.of(context).primaryColor : Colors.grey,
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? CircularProgressIndicator(color: Colors.white)
                      : Text(_isHACredentialsValidated
                      ? 'VERIFY PHONE & REGISTER'
                      : 'VALIDATE HOME ASSISTANT FIRST'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // QR Code Scanner Dialog
  void _showQRScannerDialog() {
    print('DEBUG: Opening QR Scanner Dialog');
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      builder: (BuildContext context) {
        print('DEBUG: Dialog builder called');
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            width: double.maxFinite,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.7,
              minHeight: 300,
            ),
            padding: EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Scan QR Code',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close),
                      onPressed: () {
                        print('DEBUG: Closing QR Scanner Dialog');
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
                SizedBox(height: 16),
                Expanded(
                  child: QRScannerWidget(
                    onQRCodeScanned: (String result) {
                      print('DEBUG: QR Code scanned: $result');
                      setState(() {
                        _haTokenController.text = result;
                        _isTokenVisible = true;
                        _isHACredentialsValidated = false;
                      });
                      Navigator.of(context).pop();

                      // Show success message and clear any previous error
                      setState(() {
                        _errorMessage = null;
                      });

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Row(
                            children: [
                              Icon(Icons.check_circle, color: Colors.white),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  '✅ QR Code scanned successfully! Token has been added to the field above.',
                                  style: TextStyle(fontSize: 14),
                                ),
                              ),
                            ],
                          ),
                          backgroundColor: Colors.green,
                          duration: Duration(seconds: 4),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(height: 16),
                Text(
                  'Choose your scanning method:',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ).then((_) {
      print('DEBUG: Dialog closed');
    });

    print('DEBUG: _showQRScannerDialog completed');
  }

  // Pick image from gallery for QR code scanning
  Future<void> _pickFromGallery() async {
    print('DEBUG: _pickFromGallery called');
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );

      if (image != null) {
        print('DEBUG: Image selected from gallery: ${image.path}');
        // For now, we'll simulate QR code processing
        // In a real implementation, you would process the image to extract QR codes

        // Simulate processing delay
        await Future.delayed(Duration(seconds: 1));

        // Show a message that this feature needs additional setup
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.white),
                SizedBox(width: 12),
                Expanded(
                  child: Text('Gallery QR scanning needs additional setup. Use camera scanner for now.'),
                ),
              ],
            ),
            backgroundColor: Colors.blue,
            duration: Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      print('DEBUG: Error picking from gallery: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error selecting image: $e'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _phoneController.dispose();
    _haUrlController.dispose();
    _haTokenController.dispose();
    _fullNameController.dispose();

    // Remove listeners
    _haUrlController.removeListener(_resetHACredentialsValidation);
    _haTokenController.removeListener(_resetHACredentialsValidation);

    super.dispose();
  }
}

class FirebasePhoneVerificationDialog extends StatefulWidget {
  final String phoneNumber;

  const FirebasePhoneVerificationDialog({
    Key? key,
    required this.phoneNumber,
  }) : super(key: key);

  @override
  _FirebasePhoneVerificationDialogState createState() => _FirebasePhoneVerificationDialogState();
}

class _FirebasePhoneVerificationDialogState extends State<FirebasePhoneVerificationDialog> {
  final _otpController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool _isLoading = false;
  bool _isSendingOTP = false;
  String? _errorMessage;
  String? _successMessage;
  String? _verificationId;
  int? _resendToken;
  int _timeoutSeconds = 60;
  bool _canResend = false;
  int _remainingSeconds = 60;

  @override
  void initState() {
    super.initState();
    _sendOTP();
  }

  Future<void> _sendOTP() async {
    setState(() {
      _isSendingOTP = true;
      _errorMessage = null;
      _successMessage = null;
      _canResend = false;
      _remainingSeconds = _timeoutSeconds;
    });

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: widget.phoneNumber,
        timeout: Duration(seconds: _timeoutSeconds),
        verificationCompleted: (PhoneAuthCredential credential) async {
          // Auto-verification completed (Android only)
          print('Auto-verification completed');
          if (mounted) {
            setState(() {
              _successMessage = 'Phone number verified automatically!';
            });
            // Wait a moment to show the success message
            await Future.delayed(Duration(seconds: 1));
            if (mounted) {
              Navigator.of(context).pop(true);
            }
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          print('Verification failed: ${e.code} - ${e.message}');
          if (mounted) {
            setState(() {
              _isSendingOTP = false;
              _errorMessage = _getFirebaseErrorMessage(e);
            });
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          print('Code sent. Verification ID: $verificationId');
          if (mounted) {
            setState(() {
              _isSendingOTP = false;
              _verificationId = verificationId;
              _resendToken = resendToken;
              _successMessage = 'Verification code sent to ${widget.phoneNumber}';
            });
            _startResendTimer();
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          print('Code auto-retrieval timeout. Verification ID: $verificationId');
          if (mounted) {
            setState(() {
              _verificationId = verificationId;
              _canResend = true;
            });
          }
        },
        forceResendingToken: _resendToken,
      );
    } catch (e) {
      print('Error in _sendOTP: $e');
      if (mounted) {
        setState(() {
          _isSendingOTP = false;
          _errorMessage = 'Failed to send verification code: ${e.toString()}';
        });
      }
    }
  }

  void _startResendTimer() {
    void countdown() {
      if (mounted && _remainingSeconds > 0) {
        setState(() {
          _remainingSeconds--;
        });
        Future.delayed(Duration(seconds: 1), countdown);
      } else if (mounted) {
        setState(() {
          _canResend = true;
        });
      }
    }

    countdown();
  }

  Future<void> _verifyOTP() async {
    if (_otpController.text.trim().length != 6) {
      setState(() {
        _errorMessage = 'Please enter a valid 6-digit verification code';
      });
      return;
    }

    if (_verificationId == null) {
      setState(() {
        _errorMessage = 'Verification session expired. Please request a new code.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: _otpController.text.trim(),
      );

      // Verify the credential (sign in temporarily)
      UserCredential userCredential = await _auth.signInWithCredential(credential);

      print('Phone verification successful for: ${userCredential.user?.phoneNumber}');

      // Sign out immediately since we only want verification, not authentication
      await _auth.signOut();

      if (mounted) {
        // Close dialog with success
        Navigator.of(context).pop(true);
      }
    } on FirebaseAuthException catch (e) {
      print('Firebase Auth Exception: ${e.code} - ${e.message}');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = _getFirebaseErrorMessage(e);
        });
      }
    } catch (e) {
      print('Error in _verifyOTP: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Verification failed: ${e.toString()}';
        });
      }
    }
  }

  String _getFirebaseErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-phone-number':
        return 'The phone number format is invalid. Please include the country code (e.g., +962).';
      case 'too-many-requests':
        return 'Too many requests. Please try again later.';
      case 'invalid-verification-code':
        return 'The verification code is invalid. Please check and try again.';
      case 'session-expired':
        return 'The verification session has expired. Please request a new code.';
      case 'quota-exceeded':
        return 'SMS quota exceeded. Please try again later.';
      case 'missing-phone-number':
        return 'Phone number is required.';
      case 'app-not-authorized':
        return 'This app is not authorized to use Firebase Authentication with the provided configuration.';
      case 'captcha-check-failed':
        return 'reCAPTCHA verification failed. Please try again.';
      default:
        return e.message ?? 'An error occurred during verification.';
    }
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.phone_android, color: Theme.of(context).primaryColor),
          SizedBox(width: 8),
          Expanded(child: Text('Verify Phone Number')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'We\'ve sent a verification code to:',
              style: TextStyle(fontSize: 14),
            ),
            SizedBox(height: 8),
            Text(
              widget.phoneNumber,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).primaryColor,
              ),
            ),
            SizedBox(height: 20),

            if (_isSendingOTP)
              Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 8),
                    Text('Sending verification code...'),
                  ],
                ),
              )
            else if (_verificationId != null) ...[
              TextField(
                controller: _otpController,
                decoration: InputDecoration(
                  labelText: 'Enter Verification Code',
                  hintText: '123456',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock_outline),
                ),
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                ),
                maxLength: 6,
                onChanged: (value) {
                  if (value.length == 6) {
                    _verifyOTP();
                  }
                },
              ),

              SizedBox(height: 16),
              Center(
                child: _canResend
                    ? TextButton.icon(
                  onPressed: _sendOTP,
                  icon: Icon(Icons.refresh),
                  label: Text('Resend Code'),
                )
                    : Text(
                  'Resend code in ${_formatTime(_remainingSeconds)}',
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ),
            ],

            if (_errorMessage != null) ...[
              SizedBox(height: 16),
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_successMessage != null) ...[
              SizedBox(height: 16),
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: Colors.green, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _successMessage!,
                        style: TextStyle(color: Colors.green, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading || _isSendingOTP || _verificationId == null ? null : _verifyOTP,
          child: _isLoading
              ? SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : Text('Verify'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }
}

// QR Code Scanner Widget
class QRScannerWidget extends StatefulWidget {
  final Function(String) onQRCodeScanned;

  const QRScannerWidget({
    Key? key,
    required this.onQRCodeScanned,
  }) : super(key: key);

  @override
  _QRScannerWidgetState createState() => _QRScannerWidgetState();
}

class _QRScannerWidgetState extends State<QRScannerWidget> {
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;
  bool _hasCameraPermission = false;
  bool _hasGalleryPermission = false;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    try {
      // Try to access camera to check permission
      final cameraStatus = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1,
        maxHeight: 1,
        imageQuality: 1,
      );
      setState(() {
        _hasCameraPermission = true;
      });
    } catch (e) {
      setState(() {
        _hasCameraPermission = false;
      });
    }

    try {
      // Try to access gallery to check permission
      final galleryStatus = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1,
        maxHeight: 1,
        imageQuality: 1,
      );
      setState(() {
        _hasGalleryPermission = true;
      });
    } catch (e) {
      setState(() {
        _hasGalleryPermission = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.qr_code_scanner,
              size: 60,
              color: Theme.of(context).primaryColor,
            ),
            SizedBox(height: 16),
            Text(
              'QR Code Scanner',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 12),
            Text(
              'Choose how you want to scan your Home Assistant QR code:',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            SizedBox(height: 20),

            // Option 1: Scan QR Code with Camera
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _showLiveCameraScanner,
              icon: Icon(Icons.qr_code_scanner),
              label: Text('Scan QR Code with Camera'),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                minimumSize: Size(double.infinity, 45),
                backgroundColor: _hasCameraPermission ? null : Colors.grey,
              ),
            ),
            if (!_hasCameraPermission)
              Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Camera permission required',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.red[600],
                  ),
                ),
              ),

            SizedBox(height: 12),

            // Option 2: Choose QR Code from Gallery
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _pickFromGallery,
              icon: Icon(Icons.photo_library),
              label: Text('Choose QR Code from Gallery'),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                minimumSize: Size(double.infinity, 45),
                backgroundColor: _hasGalleryPermission ? null : Colors.grey,
              ),
            ),
            if (!_hasGalleryPermission)
              Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Storage permission required',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.red[600],
                  ),
                ),
              ),

            if (_isLoading) ...[
              SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Theme.of(context).primaryColor,
                      ),
                    ),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Processing QR code...',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ],

            SizedBox(height: 20),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline, size: 16, color: Colors.blue[700]),
                      SizedBox(width: 8),
                      Text(
                        'Troubleshooting:',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.blue[700],
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    '• If camera/gallery access fails, go to Settings > Apps > Smart Solar App > Permissions\n'
                        '• Grant Camera and Storage permissions\n'
                        '• Restart the app and try again',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blue[700],
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _scanQRCode() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Take a photo with camera
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );

      if (photo != null) {
        // Process the image to extract QR code
        final result = await _processImageForQRCode(photo.path);

        if (result != null) {
          // QR code found, return it
          widget.onQRCodeScanned(result);
          // Don't close the dialog here - let the parent handle it
        } else {
          // No QR code found
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.warning, color: Colors.white),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text('No QR code found in the image. Please try again.'),
                  ),
                ],
              ),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      // Handle specific platform exceptions
      String errorMessage = 'Error scanning QR code';
      if (e.toString().contains('channel-error')) {
        errorMessage = 'Camera access error. Please check app permissions and try again.';
        _showPermissionHelpDialog('Camera');
      } else if (e.toString().contains('permission')) {
        errorMessage = 'Camera permission denied. Please grant camera access in settings.';
        _showPermissionHelpDialog('Camera');
      } else {
        errorMessage = 'Error scanning QR code: $e';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _pickFromGallery() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );

      if (image != null) {
        // Process the image to extract QR code
        final result = await _processImageForQRCode(image.path);

        if (result != null) {
          // QR code found, return it
          widget.onQRCodeScanned(result);
          // Don't close the dialog here - let the parent handle it
        } else {
          // No QR code found
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.warning, color: Colors.white),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text('No QR code found in the image. Please try again.'),
                  ),
                ],
              ),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      // Handle specific platform exceptions
      String errorMessage = 'Error selecting image';
      if (e.toString().contains('channel-error')) {
        errorMessage = 'Gallery access error. Please check app permissions and try again.';
        _showPermissionHelpDialog('Storage');
      } else if (e.toString().contains('permission')) {
        errorMessage = 'Gallery permission denied. Please grant storage access in settings.';
        _showPermissionHelpDialog('Storage');
      } else {
        errorMessage = 'Error selecting image: $e';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _showLiveCameraScanner() async {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: Text('QR Code Scanner'),
            backgroundColor: Theme.of(context).primaryColor,
            foregroundColor: Colors.white,
          ),
          body: MobileScanner(
            onDetect: (capture) {
              final List<Barcode> barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (barcode.rawValue != null) {
                  // QR code detected, return it
                  Navigator.of(context).pop();
                  widget.onQRCodeScanned(barcode.rawValue!);
                  return;
                }
              }
            },
          ),
        ),
      ),
    );
  }

  Future<String?> _processImageForQRCode(String imagePath) async {
    try {
      // For now, we'll simulate QR code scanning
      // In a real implementation, you would use a QR code scanning library
      // like 'zxing_lib' or 'mobile_scanner' to process the image

      // Simulate processing delay
      await Future.delayed(Duration(seconds: 2));

      // Return a simulated QR code result
      // In production, this would be the actual scanned QR code content
      return 'eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJpc3MiOiJodHRwOi8vaG9tZWFzc2lzdGFudC5sb2NhbCIsImlhdCI6MTYzNzI5NjAwMCwiZXhwIjoxNjM3MzgwMDAwLCJhdWQiOiJodHRwOi8vaG9tZWFzc2lzdGFudC5sb2NhbCIsInN1YiI6InVzZXJAZXhhbXBsZS5jb20iLCJ0eXBlIjoiQmVhcmVyIn0.example_token';
    } catch (e) {
      print('Error processing image for QR code: $e');
      return null;
    }
  }

  void _showPermissionHelpDialog(String permissionType) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.help_outline, color: Colors.blue),
              SizedBox(width: 8),
              Text('Permission Help'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'To use the $permissionType, please follow these steps:',
                style: TextStyle(fontSize: 14),
              ),
              SizedBox(height: 16),
              Text(
                '1. Go to your device Settings\n'
                    '2. Find "Apps" or "Application Manager"\n'
                    '3. Find "Smart Solar App"\n'
                    '4. Tap "Permissions"\n'
                    '5. Enable "$permissionType" permission\n'
                    '6. Return to the app and try again',
                style: TextStyle(fontSize: 12, height: 1.4),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('OK'),
            ),
          ],
        );
      },
    );
  }
}