import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:smart_solar_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class CleaningReservationSyncService {
  static const String _collectionName = 'cleaning_reservations';

  // Stream controller for real-time updates
  static Stream<CleaningReservation?> getReservationStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return Stream.value(null);

    return FirebaseFirestore.instance
        .collection(_collectionName)
        .doc(user.uid)
        .snapshots()
        .map((doc) {
      if (doc.exists && doc.data() != null) {
        try {
          return CleaningReservation.fromJson(doc.data()!);
        } catch (e) {
          print('Error parsing reservation from Firestore: $e');
          return null;
        }
      }
      return null;
    });
  }

  // Save reservation to Firestore (replaces local storage)
  static Future<void> saveReservation(CleaningReservation reservation) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('User not authenticated');

    try {
      // Save to Firestore
      await FirebaseFirestore.instance
          .collection(_collectionName)
          .doc(user.uid)
          .set(reservation.toJson());

      // Also save to local storage as backup
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('active_cleaning_reservation', jsonEncode(reservation.toJson()));

      print('Reservation saved to Firestore and local storage');
    } catch (e) {
      print('Error saving reservation to Firestore: $e');
      // Fallback to local storage only
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('active_cleaning_reservation', jsonEncode(reservation.toJson()));
      throw e;
    }
  }

  // Load reservation from Firestore (with local fallback)
  static Future<CleaningReservation?> loadReservation() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    try {
      // Try Firestore first
      final doc = await FirebaseFirestore.instance
          .collection(_collectionName)
          .doc(user.uid)
          .get();

      if (doc.exists && doc.data() != null) {
        final reservation = CleaningReservation.fromJson(doc.data()!);
        print('Reservation loaded from Firestore');
        return reservation;
      }
    } catch (e) {
      print('Error loading from Firestore: $e');
    }

    // Fallback to local storage
    try {
      final prefs = await SharedPreferences.getInstance();
      final reservationJson = prefs.getString('active_cleaning_reservation');
      if (reservationJson != null) {
        final reservation = CleaningReservation.fromJson(jsonDecode(reservationJson));
        print('Reservation loaded from local storage');

        // Sync back to Firestore if local data exists
        if (reservation != null) {
          await saveReservation(reservation);
        }

        return reservation;
      }
    } catch (e) {
      print('Error loading from local storage: $e');
    }

    return null;
  }

  // Delete reservation from both Firestore and local storage
  static Future<void> deleteReservation() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // Delete from Firestore
      await FirebaseFirestore.instance
          .collection(_collectionName)
          .doc(user.uid)
          .delete();

      // Delete from local storage
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('active_cleaning_reservation');

      print('Reservation deleted from Firestore and local storage');
    } catch (e) {
      print('Error deleting reservation: $e');
      // Try local deletion as fallback
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('active_cleaning_reservation');
      } catch (localError) {
        print('Error deleting from local storage: $localError');
      }
    }
  }

  // Update reservation status in real-time
  static Future<void> updateReservationStatus(String status) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // Update in Firestore
      await FirebaseFirestore.instance
          .collection(_collectionName)
          .doc(user.uid)
          .update({'status': status});

      print('Reservation status updated in Firestore: $status');
    } catch (e) {
      print('Error updating reservation status: $e');
    }
  }

  // Sync local reservation to Firestore (for existing users)
  static Future<void> syncLocalToFirestore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final reservationJson = prefs.getString('active_cleaning_reservation');

      if (reservationJson != null) {
        final reservation = CleaningReservation.fromJson(jsonDecode(reservationJson));

        // Check if Firestore already has this reservation
        final doc = await FirebaseFirestore.instance
            .collection(_collectionName)
            .doc(user.uid)
            .get();

        if (!doc.exists || doc.data() == null) {
          // No Firestore data, sync local data
          await saveReservation(reservation);
          print('Local reservation synced to Firestore');
        } else {
          // Firestore has data, check if local is newer
          final firestoreReservation = CleaningReservation.fromJson(doc.data()!);
          if (reservation.date.isAfter(firestoreReservation.date)) {
            await saveReservation(reservation);
            print('Local reservation (newer) synced to Firestore');
          } else {
            // Firestore is newer, update local
            await prefs.setString('active_cleaning_reservation', jsonEncode(firestoreReservation.toJson()));
            print('Firestore reservation synced to local storage');
          }
        }
      }
    } catch (e) {
      print('Error syncing local to Firestore: $e');
    }
  }
}
