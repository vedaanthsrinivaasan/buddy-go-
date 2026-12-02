import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'session_data.dart';

// ── MODELS ────────────────────────────────────────────────
// (No changes here)
class CardMatch {
  final String teenCard;
  final String buddyCard;
  final int    similarityPercent;

  const CardMatch({
    required this.teenCard,
    required this.buddyCard,
    required this.similarityPercent,
  });
}

class BuddyMatch {
  final String          buddyId;
  final String          buddyName;
  final int             age;
  final String          profession;
  final double          ratingAverage;
  final int             ratingCount;
  final List<CardMatch> cardMatches;
  final int             compatibilityScore;
  final double          distanceKm;
  final int             etaMinutes;
  final String          vehicle;
  final String          vehicleType;

  const BuddyMatch({
    required this.buddyId,
    required this.buddyName,
    required this.age,
    required this.profession,
    required this.ratingAverage,
    required this.ratingCount,
    required this.cardMatches,
    required this.compatibilityScore,
    required this.distanceKm,
    required this.etaMinutes,
    required this.vehicle,
    required this.vehicleType,
  });
}

// ── KUHN-MUNKRES (HUNGARIAN) SOLVER ──
class HungarianAlgorithm {
  late int _n;
  late List<List<double>> _cost;
  late List<double> _u;
  late List<double> _v;
  late List<int> _p;
  late List<int> _way;

  HungarianAlgorithm(List<List<double>> matrix) {
    _n = matrix.length;
    _cost = List.generate(_n + 1, (_) => List.filled(_n + 1, 0.0));
    for (int i = 0; i < _n; i++) {
      for (int j = 0; j < _n; j++) {
        _cost[i + 1][j + 1] = matrix[i][j];
      }
    }
    _u = List.filled(_n + 1, 0.0);
    _v = List.filled(_n + 1, 0.0);
    _p = List.filled(_n + 1, 0);
    _way = List.filled(_n + 1, 0);
  }

  List<int> solve() {
    for (int i = 1; i <= _n; i++) {
      _p[0] = i;
      int j0 = 0;
      List<double> minv = List.filled(_n + 1, double.infinity);
      List<bool> used = List.filled(_n + 1, false);
      do {
        used[j0] = true;
        int i0 = _p[j0];
        double delta = double.infinity;
        int j1 = 0;
        for (int j = 1; j <= _n; j++) {
          if (!used[j]) {
            double cur = _cost[i0][j] - _u[i0] - _v[j];
            if (cur < minv[j]) {
              minv[j] = cur;
              _way[j] = j0;
            }
            if (minv[j] < delta) {
              delta = minv[j];
              j1 = j;
            }
          }
        }
        for (int j = 0; j <= _n; j++) {
          if (used[j]) {
            _u[_p[j]] += delta;
            _v[j] -= delta;
          } else {
            minv[j] -= delta;
          }
        }
        j0 = j1;
      } while (_p[j0] != 0);

      do {
        int j1 = _way[j0];
        _p[j0] = _p[j1];
        j0 = j1;
      } while (j0 != 0);
    }

    List<int> assignment = List.filled(_n, -1);
    for (int j = 1; j <= _n; j++) {
      if (_p[j] > 0) {
        assignment[_p[j] - 1] = j - 1;
      }
    }
    return assignment;
  }
}

// ── SERVICE ───────────────────────────────────────────────

class MatchingService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  double _cosine(List<double> a, List<double> b) {
    if (a.length != b.length || a.isEmpty) return 0.0;
    double dot = 0, magA = 0, magB = 0;
    for (int i = 0; i < a.length; i++) {
      dot  += a[i] * b[i];
      magA += a[i] * a[i];
      magB += b[i] * b[i];
    }
    magA = sqrt(magA);
    magB = sqrt(magB);
    if (magA == 0.0 || magB == 0.0) return 0.0;
    return dot / (magA * magB);
  }

  Map<String, Map<String, String>> _extractCards(Map<String, dynamic> data) {
    final result = <String, Map<String, String>>{};
    data.forEach((key, value) {
      if (key.contains('.')) {
        final parts = key.split('.');
        if (parts.length == 3 && parts[0] == 'categoryScores') {
          result[parts[1]] ??= {};
          result[parts[1]]![parts[2]] = value?.toString() ?? '';
        } else if (parts.length == 2 && parts[0] == 'categoryScores') {
          if (value is Map) {
            result[parts[1]] = {
              'cardId': value['cardId']?.toString() ?? '',
              'label':  value['label']?.toString()  ?? '',
            };
          }
        }
      } else if (key == 'categoryScores' && value is Map) {
        value.forEach((cat, cardData) {
          if (cardData is Map) {
            result[cat.toString()] = {
              'cardId': cardData['cardId']?.toString() ?? '',
              'label':  cardData['label']?.toString()  ?? '',
            };
          }
        });
      }
    });
    return result;
  }

  Future<List<BuddyMatch>> findMatches(String userId) async {
    // 1. Fetch teen profile from user_profiles
    final teenEmbeddings = <Map<String, dynamic>>[];
    Map<String, Map<String, String>> teenCardMap = {};
    try {
      final profileSnap = await _db.collection('user_profiles').doc(userId).get();
      if (profileSnap.exists) {
        teenCardMap = _extractCards(profileSnap.data()!);
      }
    } catch (e) {
      print("Warning: Failed to fetch teen profile from Firestore: $e");
    }

    // 2. Fetch every filtered buddy's profile in parallel with Future.wait
    UserCoord userCoord = SessionData().manualCoord ?? UserCoord(lat: 13.0827, lng: 80.2707);
    final List<String> filteredIds = SessionData().filteredBuddyIds;
    if (filteredIds.isEmpty) {
      return [];
    }

    final Map<String, Map<String, dynamic>> buddyProfilesData = {};
    try {
      final List<DocumentSnapshot> buddyDocs = await Future.wait(
        filteredIds.map((id) => _db.collection('buddy_profiles').doc(id).get())
      );
      for (int i = 0; i < filteredIds.length; i++) {
        final doc = buddyDocs[i];
        final buddyId = filteredIds[i];
        if (doc.exists) {
          buddyProfilesData[buddyId] = doc.data() as Map<String, dynamic>;
        } else {
          buddyProfilesData[buddyId] = _getLocalBuddyMockData(buddyId, userCoord);
        }
      }
    } catch (e) {
      print("Warning: Parallel buddy profile fetch failed, using fallbacks: $e");
      for (final buddyId in filteredIds) {
        buddyProfilesData[buddyId] = _getLocalBuddyMockData(buddyId, userCoord);
      }
    }

    // 3. Collect every card ID needed across teen's cards and every buddy's cards
    final Set<String> allCardIds = {};
    for (final entry in teenCardMap.values) {
      final cardId = entry['cardId'] ?? '';
      if (cardId.isNotEmpty) allCardIds.add(cardId);
    }
    for (final buddyData in buddyProfilesData.values) {
      final buddyCardMap = _extractCards(buddyData);
      for (final entry in buddyCardMap.values) {
        final cardId = entry['cardId'] ?? '';
        if (cardId.isNotEmpty) allCardIds.add(cardId);
      }
    }

    // 4. Fetch all card embeddings in chunked whereIn queries (30 IDs per batch)
    final Map<String, List<double>> cachedEmbeddings = {};
    if (allCardIds.isNotEmpty) {
      try {
        final List<String> idList = allCardIds.toList();
        final List<List<String>> batches = [];
        for (int i = 0; i < idList.length; i += 30) {
          batches.add(idList.sublist(i, min(i + 30, idList.length)));
        }

        final List<QuerySnapshot> querySnaps = await Future.wait(
          batches.map((batch) => _db.collection('interest_cards')
              .where(FieldPath.documentId, whereIn: batch)
              .get())
        );

        for (final snap in querySnaps) {
          for (final doc in snap.docs) {
            final data = doc.data() as Map<String, dynamic>?;
            final raw = data?['embedding'];
            if (raw != null) {
              cachedEmbeddings[doc.id] = (raw as List).map((e) => (e as num).toDouble()).toList();
            }
          }
        }
      } catch (e) {
        print("Warning: Chunked card embedding batch fetch failed: $e");
      }
    }

    // Populate teen embeddings
    for (final entry in teenCardMap.entries) {
      final cardId = entry.value['cardId'] ?? '';
      final label  = entry.value['label']  ?? '';
      final emb = cachedEmbeddings[cardId];
      if (emb != null) {
        teenEmbeddings.add({'label': label, 'embedding': emb});
      }
    }

    // Teen fallback (384 MiniLM vector dimensions)
    if (teenEmbeddings.isEmpty) {
      final rng = Random(userId.hashCode);
      List<double> generateMockEmb() => List.generate(384, (_) => rng.nextDouble());
      teenEmbeddings.add({'label': 'Acoustic Cover', 'embedding': generateMockEmb()});
      teenEmbeddings.add({'label': 'Hill Station Trekking', 'embedding': generateMockEmb()});
      teenEmbeddings.add({'label': 'Sci-Fi Novels', 'embedding': generateMockEmb()});
      teenEmbeddings.add({'label': 'Backpacking', 'embedding': generateMockEmb()});
    }

    final results = <BuddyMatch>[];

    for (final buddyId in filteredIds) {
      final buddyData = buddyProfilesData[buddyId]!;
      final buddyCardMap = _extractCards(buddyData);
      
      final buddyEmbeddings = <Map<String, dynamic>>[];
      for (final entry in buddyCardMap.entries) {
        final cardId = entry.value['cardId'] ?? '';
        final label  = entry.value['label']  ?? '';
        final emb = cachedEmbeddings[cardId];
        if (emb != null) {
          buddyEmbeddings.add({'label': label, 'embedding': emb});
        }
      }

      if (buddyEmbeddings.isEmpty) {
        final rng = Random(buddyId.hashCode);
        List<double> generateMockEmb() => List.generate(384, (_) => rng.nextDouble());
        buddyEmbeddings.add({'label': 'Acoustic Cover', 'embedding': generateMockEmb()});
        buddyEmbeddings.add({'label': 'Sci-Fi Novels', 'embedding': generateMockEmb()});
      }

      // Build similarity grid padded to square N x N
      int r = teenEmbeddings.length;
      int c = buddyEmbeddings.length;
      int n = max(r, c);

      List<List<double>> grid = List.generate(
        n, 
        (i) => List.generate(
          n, 
          (j) {
            if (i >= r || j >= c) {
              return 0.0; // Padded element similarity is 0.0
            }

            final teenLabel = teenEmbeddings[i]['label'] as String;
            final buddyLabel = buddyEmbeddings[j]['label'] as String;

            // Exact match normalization (lowercase, punctuation/whitespace stripped)
            String normalize(String s) => s.toLowerCase().replaceAll(RegExp(r'[^\w\s]'), '').trim();
            if (normalize(teenLabel) == normalize(buddyLabel)) {
              return 1.0;
            }

            return _cosine(
              teenEmbeddings[i]['embedding'], 
              buddyEmbeddings[j]['embedding']
            );
          }
        )
      );

      // Solve cost matrix using Hungarian Algorithm (cost = 1.0 - similarity)
      List<List<double>> costMatrix = List.generate(
        n,
        (i) => List.generate(n, (j) => 1.0 - grid[i][j])
      );

      final assignment = HungarianAlgorithm(costMatrix).solve();

      double totalCalibratedScore = 0.0;
      int validPairsCount = 0;
      final List<CardMatch> breakdown = [];

      for (int i = 0; i < n; i++) {
        int j = assignment[i];
        if (i < r && j < c) {
          double rawSimilarity = grid[i][j];
          
          // Calibration: Min-Max stretch (0.30 - 0.85)
          double calibrated = (rawSimilarity - 0.30) / (0.85 - 0.30);
          if (calibrated < 0.0) calibrated = 0.0;
          if (calibrated > 1.0) calibrated = 1.0;

          double similarityPercent = calibrated * 100.0;
          totalCalibratedScore += calibrated;
          validPairsCount++;

          breakdown.add(CardMatch(
            teenCard: teenEmbeddings[i]['label'],
            buddyCard: buddyEmbeddings[j]['label'],
            similarityPercent: similarityPercent.round(),
          ));
        }
      }

      final averageCalibrated = validPairsCount > 0 
          ? (totalCalibratedScore / validPairsCount) 
          : 0.0;
      
      final finalCompatibility = (averageCalibrated * 100.0).round().clamp(0, 100);

      double ratingAverage = 0;
      int ratingCount = 0;
      if (buddyData['rating'] is Map) {
        final r = buddyData['rating'] as Map;
        ratingAverage = (r['average'] as num? ?? 0).toDouble();
        ratingCount = (r['count'] as num? ?? 0).toInt();
      }

      // Calculate distance and ETA
      double distanceInKm = 0.0;
      try {
        final GeoPoint buddyLoc = buddyData['location'] as GeoPoint;
        final double distanceInMeters = Geolocator.distanceBetween(
          userCoord.lat, userCoord.lng,
          buddyLoc.latitude, buddyLoc.longitude
        );
        distanceInKm = distanceInMeters / 1000;
      } catch (_) {}
      
      final int etaMinutes = max(2, (distanceInKm * 2.5).round());

      results.add(BuddyMatch(
        buddyId: buddyId,
        buddyName: buddyData['name'] as String? ?? 'Buddy',
        age: (buddyData['age'] as num? ?? 0).toInt(),
        profession: buddyData['profession'] as String? ?? '',
        ratingAverage: ratingAverage,
        ratingCount: ratingCount,
        cardMatches: breakdown,
        compatibilityScore: finalCompatibility,
        distanceKm: distanceInKm,
        etaMinutes: etaMinutes,
        vehicle: buddyData['vehicle'] as String? ?? 'Vehicle',
        vehicleType: buddyData['vehicleType'] as String? ?? 'Car',
      ));
    }

    results.sort((a, b) => b.compatibilityScore.compareTo(a.compatibilityScore));
    return results;
  }

  Map<String, dynamic> _getLocalBuddyMockData(String buddyId, UserCoord userCoord) {
    // Generate coordinates between 3 and 9 km from userCoord
    final random = Random(buddyId.hashCode);
    final double distanceKm = 3.0 + random.nextDouble() * 6.0;
    final double angle = random.nextDouble() * 2 * pi;
    final double latOffset = (distanceKm / 111.0) * sin(angle);
    final double lngOffset = (distanceKm / 108.0) * cos(angle);
    final double buddyLat = userCoord.lat + latOffset;
    final double buddyLng = userCoord.lng + lngOffset;

    String name = 'Arjun';
    int age = 24;
    String profession = 'Software Engineer';
    String vehicleType = 'Car';
    String vehicle = 'Honda City';
    Map rating = {'average': 4.9, 'count': 36};

    if (buddyId.contains('preethi')) {
      name = 'Preethi';
      age = 22;
      profession = 'College Student';
      vehicleType = 'Bike';
      vehicle = 'Activa 6G';
      rating = {'average': 4.7, 'count': 18};
    } else if (buddyId.contains('karthik')) {
      name = 'Karthik';
      age = 27;
      profession = 'Sales Manager';
      vehicleType = 'Auto';
      vehicle = 'Bajaj RE Auto';
      rating = {'average': 4.8, 'count': 51};
    } else if (buddyId.contains('divya')) {
      name = 'Divya';
      age = 23;
      profession = 'Content Creator';
      vehicleType = 'Car';
      vehicle = 'Maruti Swift';
      rating = {'average': 4.9, 'count': 12};
    } else if (buddyId.contains('rahul')) {
      name = 'Rahul';
      age = 26;
      profession = 'Digital Designer';
      vehicleType = 'Bike';
      vehicle = 'Suzuki Access';
      rating = {'average': 4.6, 'count': 29};
    }

    return {
      'name': name,
      'age': age,
      'profession': profession,
      'rating': rating,
      'vehicleType': vehicleType,
      'vehicle': vehicle,
      'languages': ['English', 'Tamil'],
      'isOnline': true,
      'hasActiveTrip': false,
      'location': GeoPoint(buddyLat, buddyLng),
      'categoryScores': {
        'Music': {'cardId': 'card_music', 'label': 'Acoustic Cover'},
        'Nature': {'cardId': 'card_nature', 'label': 'Hill Station Trekking'},
        'Reading': {'cardId': 'card_reading', 'label': 'Sci-Fi Novels'},
        'Travel': {'cardId': 'card_travel', 'label': 'Backpacking'},
      }
    };
  }
}