import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SessionManagementPage extends StatefulWidget {
  const SessionManagementPage({Key? key}) : super(key: key);

  @override
  _SessionManagementPageState createState() => _SessionManagementPageState();
}

class _SessionManagementPageState extends State<SessionManagementPage> {
  bool _isLoading = false;
  String _activeDevice = "Loading...";
  String? _currentUserId;
  String? _currentDeviceId;

  @override
  void initState() {
    super.initState();
    _getCurrentUser();
  }

  Future<void> _getCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _currentUserId = user.uid;
      await _fetchActiveDevice();
    }
  }

  // Get the active device info from Firestore
  Future<void> _fetchActiveDevice() async {
    if (_currentUserId == null) return;

    setState(() => _isLoading = true);

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUserId)
          .get();

      if (doc.exists) {
        final data = doc.data();
        _currentDeviceId = data?['activeDeviceId'];
        _activeDevice = data?['activeDeviceName'] ?? "None";
      } else {
        _activeDevice = "None";
      }
    } catch (e) {
      print('Error fetching active device: $e');
      _activeDevice = "Error loading device info";
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Logout the current user and clear all session data
  Future<void> _logout() async {
    setState(() => _isLoading = true);

    try {
      // Remove this device from active devices in Firestore
      if (_currentUserId != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(_currentUserId)
            .update({
          'activeDeviceId': null,
          'activeDeviceName': null,
          'isLoggedIn': false, // Mark as not logged in
          'lastLogout': FieldValue.serverTimestamp(),
        });
      }

      // Clear all local storage
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      // Sign out from Firebase
      await FirebaseAuth.instance.signOut();

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Successfully logged out'),
            backgroundColor: Colors.green,
          ),
        );
      }

      // Navigate to login page and clear navigation stack
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Logout failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Remove the active device and force logout
  Future<void> _removeActiveDevice() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Action'),
        content: const Text(
            'This will log out the active device from your account. You will need to log in again on one device. Continue?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Remove Device')),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);

    try {
      // Remove active device from Firestore
      if (_currentUserId != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(_currentUserId)
            .update({
          'activeDeviceId': null,
          'activeDeviceName': null,
          'isLoggedIn': false, // Mark as not logged in
          'lastLogout': FieldValue.serverTimestamp(),
        });
      }

      // Clear local storage and logout
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      await FirebaseAuth.instance.signOut();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Active device removed. Please log in again.'),
            backgroundColor: Colors.green,
          ),
        );

        // Navigate to login page
        Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to remove device: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Session Management'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active Device',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Only one device can be logged into your account at a time. To log in on a new device, you must first remove the currently active one.',
                      style: TextStyle(color: Colors.grey),
                    ),
                    const Divider(height: 32),
                    if (_isLoading && _activeDevice == "Loading...")
                      const Center(child: CircularProgressIndicator())
                    else
                      ListTile(
                        leading: const Icon(Icons.phone_android, size: 40),
                        title: Text(_activeDevice),
                        subtitle: const Text('Currently logged in'),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              icon: _isLoading
                  ? const SizedBox.shrink()
                  : const Icon(Icons.logout),
              label: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Remove Active Device'),
              onPressed: _isLoading || _activeDevice == "None"
                  ? null
                  : _removeActiveDevice,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: _isLoading
                  ? const SizedBox.shrink()
                  : const Icon(Icons.exit_to_app),
              label: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Logout'),
              onPressed: _isLoading ? null : _logout,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}