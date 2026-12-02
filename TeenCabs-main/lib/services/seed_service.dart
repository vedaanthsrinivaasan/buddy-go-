import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'session_data.dart';

class SeedService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> seedNearbyBuddies(UserCoord centerLocation) async {
    // 1. Fetch active interest cards from Firestore to assign to buddies
    final cardSnapshot = await _db
        .collection('interest_cards')
        .where('active', isEqualTo: true)
        .get();

    if (cardSnapshot.docs.isEmpty) {
      throw Exception(
          "No active interest cards found. Please verify that 'interest_cards' are seeded.");
    }

    // Group cards by category
    final Map<String, List<DocumentSnapshot>> cardsByCategory = {
      'interest': [],
      'passion': [],
      'career': [],
      'personality': [],
      'conversation_topic': [],
    };

    for (var doc in cardSnapshot.docs) {
      final category = doc['category'] as String?;
      if (category != null && cardsByCategory.containsKey(category)) {
        cardsByCategory[category]!.add(doc);
      }
    }

    // Check if we have at least one card per category
    for (var cat in cardsByCategory.keys) {
      if (cardsByCategory[cat]!.isEmpty) {
        throw Exception(
            "Category '$cat' has no active cards. Cannot seed buddies.");
      }
    }

    // 2. Define mock buddies — Chennai, age 22–29, college students & working professionals
    final List<Map<String, dynamic>> mockBuddyTemplates = [
      {
        'id': 'mock_buddy_arjun',
        'name': 'Arjun',
        'age': 24,
        'profession': 'Software Engineer',
        'rating': {'average': 4.9, 'count': 36},
        'vehicleType': 'Car',
        'vehicle': 'Honda City',
        'languages': ['Tamil', 'English'],
        // Near T. Nagar, Chennai
        'latBase': 13.0418,
        'lngBase': 80.2341,
      },
      {
        'id': 'mock_buddy_preethi',
        'name': 'Preethi',
        'age': 22,
        'profession': 'B.Tech Student (Final Year)',
        'rating': {'average': 4.7, 'count': 18},
        'vehicleType': 'Bike',
        'vehicle': 'Honda Activa',
        'languages': ['Tamil', 'English'],
        // Near Anna Nagar, Chennai
        'latBase': 13.0878,
        'lngBase': 80.2099,
      },
      {
        'id': 'mock_buddy_karthik',
        'name': 'Karthik',
        'age': 27,
        'profession': 'Marketing Executive',
        'rating': {'average': 4.8, 'count': 51},
        'vehicleType': 'Auto',
        'vehicle': 'Bajaj RE Auto',
        'languages': ['Tamil', 'English', 'Telugu'],
        // Near Velachery, Chennai
        'latBase': 12.9815,
        'lngBase': 80.2180,
      },
      {
        'id': 'mock_buddy_divya',
        'name': 'Divya',
        'age': 23,
        'profession': 'MBA Student (2nd Year)',
        'rating': {'average': 4.9, 'count': 12},
        'vehicleType': 'Car',
        'vehicle': 'Hyundai i20',
        'languages': ['Tamil', 'English'],
        // Near Adyar, Chennai
        'latBase': 13.0012,
        'lngBase': 80.2565,
      },
      {
        'id': 'mock_buddy_rahul',
        'name': 'Rahul',
        'age': 26,
        'profession': 'UI/UX Designer',
        'rating': {'average': 4.6, 'count': 29},
        'vehicleType': 'Bike',
        'vehicle': 'Royal Enfield Classic 350',
        'languages': ['Tamil', 'English'],
        // Near Porur, Chennai
        'latBase': 13.0358,
        'lngBase': 80.1570,
      },
    ];

    final random = Random();

    // 3. Write/Update each buddy in Firestore using a batch
    final batch = _db.batch();

    for (var buddy in mockBuddyTemplates) {
      final buddyId = buddy['id'] as String;

      // Generate a random distance between 3.0 km and 9.0 km
      final double distanceKm = 3.0 + random.nextDouble() * 6.0;
      final double angle = random.nextDouble() * 2 * pi;

      // Convert distance to latitude/longitude offsets in Chennai (approx. 111km/lat, 108km/lng)
      final double latOffset = (distanceKm / 111.0) * sin(angle);
      final double lngOffset = (distanceKm / 108.0) * cos(angle);

      final double buddyLat = centerLocation.lat + latOffset;
      final double buddyLng = centerLocation.lng + lngOffset;

      // Randomly select one card per category for this buddy
      final Map<String, dynamic> categoryScores = {};
      final List<String> completedCategories = [];

      cardsByCategory.forEach((category, docs) {
        final randomDoc = docs[random.nextInt(docs.length)];
        categoryScores[category] = {
          'cardId': randomDoc.id,
          'label': randomDoc['label'],
        };
        completedCategories.add(category);
      });

      final buddyDocData = {
        'name': buddy['name'],
        'age': buddy['age'],
        'profession': buddy['profession'],
        'rating': buddy['rating'],
        'vehicleType': buddy['vehicleType'],
        'vehicle': buddy['vehicle'],
        'languages': buddy['languages'],
        'isOnline': true,
        'hasActiveTrip': false,
        'location': GeoPoint(buddyLat, buddyLng),
        'categoryScores': categoryScores,
        'completedCategories': completedCategories,
        'verification': {'status': 'verified'},
        'updatedAt': FieldValue.serverTimestamp(),
      };

      batch.set(_db.collection('buddy_profiles').doc(buddyId), buddyDocData);
    }

    // Seed mock parent and teen users for testing safety notifications
    final parentRef = _db.collection('users').doc('mock_parent_user');
    batch.set(parentRef, {
      'uid': 'mock_parent_user',
      'email': 'parent@teencabs.com',
      'displayName': "Arun (Priya's Parent)",
      'role': 'parent',
      'fcmToken': 'mock_fcm_token_parent_123',
      'onboardingCompleted': true,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    final teenRef = _db.collection('users').doc('mock_teen_user');
    batch.set(teenRef, {
      'uid': 'mock_teen_user',
      'email': 'teen@teencabs.com',
      'displayName': 'Priya',
      'role': 'teen',
      'guardianId': 'mock_parent_user',
      'onboardingCompleted': true,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // Select random cards for teen
    final Map<String, dynamic> teenScores = {};
    final List<String> teenCompleted = [];
    cardsByCategory.forEach((category, docs) {
      final randomDoc = docs[random.nextInt(docs.length)];
      teenScores[category] = {
        'cardId': randomDoc.id,
        'label': randomDoc['label'],
      };
      teenCompleted.add(category);
    });

    final teenProfileRef = _db.collection('user_profiles').doc('mock_teen_user');
    batch.set(teenProfileRef, {
      'userId': 'mock_teen_user',
      'categoryScores': teenScores,
      'completedCategories': teenCompleted,
      'onboardingCompleted': true,
      'lastUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    try {
      await batch.commit();
      print("Successfully committed seed batch.");
    } catch (e) {
      print("Warning: Seed batch commit failed (possibly due to Firestore rules): $e");
    }
  }
}
