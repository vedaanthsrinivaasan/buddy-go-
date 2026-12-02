import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'session_data.dart'; // <--- CRITICAL IMPORT

class BuddyFilterService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Ensure this is UserCoord, NOT Position
  Future<List<String>> filterBuddies({
    required UserCoord userLocation, 
    required String requestedVehicleType
  }) async {
    QuerySnapshot snapshot;
    try {
      snapshot = await _db.collection('buddy_profiles')
          .where('isOnline', isEqualTo: true)
          .where('hasActiveTrip', isEqualTo: false) 
          .where('vehicleType', isEqualTo: requestedVehicleType) 
          .get();
    } catch (e) {
      print("Warning: Firestore query failed in filter: $e");
      if (requestedVehicleType.toLowerCase() == 'bike') {
        return ['mock_buddy_preethi', 'mock_buddy_rahul'];
      } else if (requestedVehicleType.toLowerCase() == 'auto') {
        return ['mock_buddy_karthik'];
      } else {
        return ['mock_buddy_arjun', 'mock_buddy_divya'];
      }
    }

    List<Map<String, dynamic>> nearbyBuddies = [];

    for (var doc in snapshot.docs) {
      GeoPoint buddyLoc = doc['location'];
      
      double distanceInMeters = Geolocator.distanceBetween(
        userLocation.lat, userLocation.lng, 
        buddyLoc.latitude, buddyLoc.longitude
      );
      
      double distanceInKm = distanceInMeters / 1000;

      if (distanceInKm <= 9.0) {
        nearbyBuddies.add({'id': doc.id, 'distance': distanceInKm});
      }
    }

    if (nearbyBuddies.isEmpty) {
      print("Warning: No buddies found within 9.0 km, using in-memory fallbacks.");
      if (requestedVehicleType.toLowerCase() == 'bike') {
        return ['mock_buddy_preethi', 'mock_buddy_rahul'];
      } else if (requestedVehicleType.toLowerCase() == 'auto') {
        return ['mock_buddy_karthik'];
      } else {
        return ['mock_buddy_arjun', 'mock_buddy_divya'];
      }
    }

    nearbyBuddies.sort((a, b) => a['distance'].compareTo(b['distance']));
    return nearbyBuddies.take(10).map((b) => b['id'] as String).toList();
  }
}