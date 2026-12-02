import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../services/matching_service.dart';
import '../../services/buddy_filter_service.dart';
import '../../services/session_data.dart';
import '../../services/seed_service.dart';
import 'match_screen.dart';

class MatchLoader extends StatefulWidget {
  final String uid;
  const MatchLoader({super.key, required this.uid});
  @override
  State<MatchLoader> createState() => _MatchLoaderState();
}

class _MatchLoaderState extends State<MatchLoader> {
  final MatchingService _matchingSvc = MatchingService();
  final BuddyFilterService _filterSvc = BuddyFilterService();
  late Future<List<BuddyMatch>> _future;

  @override
  void initState() {
    super.initState();
    _future = runProcess(); 
  }

  Future<List<BuddyMatch>> runProcess() async {
    try {
      UserCoord coords;
      
      if (SessionData().manualCoord != null) {
        coords = SessionData().manualCoord!;
        debugPrint("Reusing pre-fetched coordinates: ${coords.lat}, ${coords.lng}");
      } else if (SessionData().useCurrentLocation) {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          coords = UserCoord(lat: 13.0827, lng: 80.2707); 
        } else {
          try {
            Position pos = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(accuracy: LocationAccuracy.low),
            ).timeout(const Duration(seconds: 50));
            coords = UserCoord(lat: pos.latitude, lng: pos.longitude);
          } catch (e) {
            coords = UserCoord(lat: 13.0827, lng: 80.2707); 
          }
        }
      } else {
        coords = UserCoord(lat: 13.0827, lng: 80.2707); 
      }

      // dynamically seed buddies around the user location (3 - 9 km)
      await SeedService().seedNearbyBuddies(coords);

      List<String> filteredIds = await _filterSvc.filterBuddies(
        userLocation: coords,
        requestedVehicleType: SessionData().requestedVehicleType ?? 'Car',
      );

      SessionData().filteredBuddyIds = filteredIds;
      
      if (filteredIds.isEmpty) {
        throw Exception("No buddies available in your area right now.");
      }

      return await _matchingSvc.findMatches(widget.uid);
    } catch (e) { 
      rethrow; 
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<BuddyMatch>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: Color(0xFF024425),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(height: 20),
                  Text("Matching your vibe...", style: TextStyle(color: Colors.white, fontSize: 16)),
                ],
              ),
            ),
          );
        }
        if (snap.hasError) return ErrorScreen(error: snap.error.toString());
        return MatchScreen(matches: snap.data ?? []);
      },
    );
  }
}

class ErrorScreen extends StatelessWidget {
  final String error;
  const ErrorScreen({super.key, required this.error});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF024425),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 48),
              const SizedBox(height: 20),
              Text(
                error, 
                style: const TextStyle(color: Colors.white, fontSize: 16), 
                textAlign: TextAlign.center
              ),
              const SizedBox(height: 30),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text("Go Back", style: TextStyle(color: Colors.white70)),
              )
            ],
          ),
        ),
      ),
    );
  }
}
