import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math' as math;
import 'dart:async';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../services/session_data.dart';

const Color kGreen = Color(0xFF024425);
const Color kWhite = Color(0xFFFFFFFF);
const Color kLightGrey = Color(0xFFF5F5F5);
const Color kTextGrey = Color(0xFF8A8A8A);
const Color kLightGreen = Color(0xFFE8F5E9);
const Color kGold = Color(0xFFD4A843);

class RideSimulatorScreen extends StatefulWidget {
  final String currentUserId;
  final String role; // 'parent' or 'teen'

  const RideSimulatorScreen({
    super.key,
    required this.currentUserId,
    required this.role,
  });

  @override
  State<RideSimulatorScreen> createState() => _RideSimulatorScreenState();
}

class _RideSimulatorScreenState extends State<RideSimulatorScreen> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  bool _creatingMockRide = false;

  Timer? _simulationTimer;
  List<List<double>> _routePoints = [];
  int _currentPointIndex = 0;
  bool _isSimulating = false;

  GoogleMapController? _mapController;
  LatLng? _currentDriverLatLng;

  @override
  void dispose() {
    _simulationTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  Set<Marker> _buildMarkers(UserCoord pickup, UserCoord dest, LatLng? driver) {
    return {
      Marker(
        markerId: const MarkerId('pickup'),
        position: LatLng(pickup.lat, pickup.lng),
        infoWindow: const InfoWindow(title: 'Pickup'),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      ),
      Marker(
        markerId: const MarkerId('destination'),
        position: LatLng(dest.lat, dest.lng),
        infoWindow: const InfoWindow(title: 'Destination'),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
      ),
      if (driver != null)
        Marker(
          markerId: const MarkerId('driver'),
          position: driver,
          infoWindow: const InfoWindow(title: 'Driver Location'),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        ),
    };
  }

  Set<Polyline> _buildPolylines() {
    if (_routePoints.isEmpty) return {};
    return {
      Polyline(
        polylineId: const PolylineId('route_path'),
        points: _routePoints.map((pt) => LatLng(pt[0], pt[1])).toList(),
        color: kGreen,
        width: 5,
      ),
    };
  }


  List<List<double>> _decodePolyline(String encoded) {
    List<List<double>> points = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    try {
      while (index < len) {
        int b, shift = 0, result = 0;
        do {
          b = encoded.codeUnitAt(index++) - 63;
          result |= (b & 0x1f) << shift;
          shift += 5;
        } while (b >= 0x20);
        int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
        lat += dlat;

        shift = 0;
        result = 0;
        do {
          b = encoded.codeUnitAt(index++) - 63;
          result |= (b & 0x1f) << shift;
          shift += 5;
        } while (b >= 0x20);
        int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
        lng += dlng;

        points.add([lat / 1E5, lng / 1E5]);
      }
    } catch (e) {
      debugPrint("Error decoding polyline: $e");
    }
    return points;
  }

  void _startSimulation(String rideId, String polyline, Map<String, dynamic> data) {
    if (_isSimulating) return;

    var decoded = _decodePolyline(polyline);
    if (decoded.isEmpty) {
      // Fallback: Interpolate 10 points between pickup and destination coordinates
      final startGeo = data['pickupLocation'] as GeoPoint?;
      final endGeo = data['destinationLocation'] as GeoPoint?;
      if (startGeo != null && endGeo != null) {
        decoded = List.generate(10, (i) {
          final pct = i / 9;
          return [
            startGeo.latitude + (endGeo.latitude - startGeo.latitude) * pct,
            startGeo.longitude + (endGeo.longitude - startGeo.longitude) * pct,
          ];
        });
      }
    }

    if (decoded.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("No route coordinates available to simulate."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _routePoints = decoded;
      _currentPointIndex = 0;
      _isSimulating = true;
      _currentDriverLatLng = LatLng(decoded.first[0], decoded.first[1]);
    });

    _simulationTimer = Timer.periodic(const Duration(milliseconds: 1500), (timer) async {
      if (_currentPointIndex >= _routePoints.length) {
        _stopSimulation();
        return;
      }

      final pt = _routePoints[_currentPointIndex];
      if (mounted) {
        setState(() {
          _currentDriverLatLng = LatLng(pt[0], pt[1]);
        });
        _mapController?.animateCamera(CameraUpdate.newLatLng(_currentDriverLatLng!));
      }

      await _simulateLocationPing(rideId, pt[0], pt[1]);

      if (mounted) {
        setState(() {
          _currentPointIndex++;
        });
      }
    });
  }

  void _stopSimulation() {
    _simulationTimer?.cancel();
    if (mounted) {
      setState(() {
        _isSimulating = false;
        _currentPointIndex = 0;
        _routePoints = [];
        _currentDriverLatLng = null;
      });
    }
  }

  Future<void> _createMockRide() async {
    setState(() => _creatingMockRide = true);
    try {
      // Fetch a buddy doc
      final buddiesSnap = await _db.collection('buddy_profiles').limit(1).get();
      if (buddiesSnap.docs.isEmpty) {
        throw Exception("No buddy profiles found. Please run seed script first.");
      }

      final buddyDoc = buddiesSnap.docs.first;
      final buddyId = buddyDoc.id;
      final buddyData = buddyDoc.data();

      final buddyName = buddyData['name'] ?? 'Arjun';
      final buddyAge = buddyData['age'] ?? 24;
      final buddyProfession = buddyData['profession'] ?? 'Software Engineer';
      final buddyVehicle = buddyData['vehicle'] ?? 'Honda City';
      final buddyVehicleType = buddyData['vehicleType'] ?? 'Car';
      final buddyPhone = buddyData['phone'] ?? '+91 98765 43210';
      final buddyPhoto = buddyData['photo'] ?? 'assets/images/sports_coach.png';

      final pickup = SessionData().pickupLabel ?? 'Loyola College, Chennai';
      final destination = SessionData().destination ?? 'Marina Beach, Chennai';
      final pickupLoc = SessionData().manualCoord ?? UserCoord(lat: 13.0623, lng: 80.2341);
      final destLoc = SessionData().destinationCoord ?? UserCoord(lat: 13.0500, lng: 80.2825);

      // Create mock ride
      final newRideRef = await _db.collection('rides').add({
        'teenId': 'mock_teen_user',
        'parentId': 'mock_parent_user',
        'buddyId': buddyId,
        'status': 'booked',
        'pickupLabel': pickup,
        'destinationLabel': destination,
        'pickupLocation': GeoPoint(pickupLoc.lat, pickupLoc.lng),
        'destinationLocation': GeoPoint(destLoc.lat, destLoc.lng),
        'driverLocation': GeoPoint(pickupLoc.lat, pickupLoc.lng),
        'statusUpdatedAt': FieldValue.serverTimestamp(),
        'buddyName': buddyName,
        'buddyAge': buddyAge,
        'buddyProfession': buddyProfession,
        'buddyVehicle': buddyVehicle,
        'buddyVehicleType': buddyVehicleType,
        'buddyPhone': buddyPhone,
        'buddyPhoto': buddyPhoto,
      });

      final String message = "Priya booked a ride from $pickup to $destination.\n\n"
          "Buddy Details:\n"
          "• Name: $buddyName (Age $buddyAge, $buddyProfession)\n"
          "• Phone: $buddyPhone\n"
          "• Vehicle: $buddyVehicle ($buddyVehicleType)";

      // Write booked notification as fallback
      await _db.collection('parent_notifications').add({
        'parentId': 'mock_parent_user',
        'teenId': 'mock_teen_user',
        'rideId': newRideRef.id,
        'type': 'ride_booked',
        'title': '🚕 Safe Ride Booked: Priya\'s Trip',
        'message': message,
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Mock ride booked! 'onRideBooked' Cloud Function triggered."),
            backgroundColor: kGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to book ride: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _creatingMockRide = false);
    }
  }

  Future<void> _updateStatus(String rideId, String status) async {
    try {
      final rideDoc = await _db.collection('rides').doc(rideId).get();
      final rideData = rideDoc.exists ? (rideDoc.data() as Map<String, dynamic>) : null;
      final parentId = rideData?['parentId'] ?? 'mock_parent_user';
      final teenId = rideData?['teenId'] ?? 'mock_teen_user';

      await _db.collection('rides').doc(rideId).update({
        'status': status,
        'statusUpdatedAt': FieldValue.serverTimestamp(),
      });

      // Fallback notifications for status transitions
      if (status == 'picked_up') {
        await _db.collection('parent_notifications').add({
          'parentId': parentId,
          'teenId': teenId,
          'rideId': rideId,
          'type': 'buddy_picked_up',
          'title': '👋 Priya Picked Up',
          'message': 'Priya has been picked up by the travel buddy. Preparing to start the ride.',
          'createdAt': FieldValue.serverTimestamp(),
          'read': false,
        });
      } else if (status == 'in_progress') {
        await _db.collection('parent_notifications').add({
          'parentId': parentId,
          'teenId': teenId,
          'rideId': rideId,
          'type': 'ride_in_progress',
          'title': '🚕 Safe Ride Started: Priya\'s Trip',
          'message': 'Priya\'s ride has started. The travel buddy is driving to the destination.',
          'createdAt': FieldValue.serverTimestamp(),
          'read': false,
        });
      } else if (status == 'completed') {
        await _db.collection('parent_notifications').add({
          'parentId': parentId,
          'teenId': teenId,
          'rideId': rideId,
          'type': 'ride_completed',
          'title': '✅ Safety Update: Priya Arrived Safely',
          'message': 'Priya has safely arrived at the destination and was dropped off.',
          'createdAt': FieldValue.serverTimestamp(),
          'read': false,
        });
      } else if (status == 'cancelled') {
        await _db.collection('parent_notifications').add({
          'parentId': parentId,
          'teenId': teenId,
          'rideId': rideId,
          'type': 'ride_cancelled',
          'title': '⚠️ Ride Cancelled',
          'message': 'The active safety ride session has been cancelled.',
          'createdAt': FieldValue.serverTimestamp(),
          'read': false,
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Ride advanced to: $status. Cloud Function triggered."),
            backgroundColor: kGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error updating status: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _updateProgress(String rideId, int progress) async {
    try {
      await _db.collection('rides').doc(rideId).update({
        'progressPercent': progress,
      });
    } catch (e) {
      debugPrint("Error updating progressPercent: $e");
    }
  }

  Future<void> _simulateLocationPing(String rideId, double lat, double lng) async {
    try {
      await _db.collection('rides').doc(rideId).update({
        'driverLocation': GeoPoint(lat, lng),
      });

      await _clientSideFallbackTrigger(rideId, lat, lng);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Simulated location ping sent. Distance recalculated on backend."),
            backgroundColor: kGreen,
            duration: Duration(milliseconds: 1500),
          ),
        );
      }
    } catch (e) {
      debugPrint("Error simulating location ping: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kWhite,
      appBar: AppBar(
        backgroundColor: kWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Ride Simulator',
          style: TextStyle(
            color: kGreen,
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        iconTheme: const IconThemeData(color: kGreen),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _db
            .collection('rides')
            .where(widget.role == 'parent' ? 'parentId' : 'teenId', isEqualTo: widget.currentUserId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: kGreen));
          }

          final rides = snapshot.data?.docs ?? [];
          
          // Sort in memory by statusUpdatedAt descending
          final sortedRides = List<QueryDocumentSnapshot>.from(rides)
            ..sort((a, b) {
              final aTime = (a.data() as Map<String, dynamic>)['statusUpdatedAt'] as Timestamp?;
              final bTime = (b.data() as Map<String, dynamic>)['statusUpdatedAt'] as Timestamp?;
              if (aTime == null && bTime == null) return 0;
              if (aTime == null) return 1;
              if (bTime == null) return -1;
              return bTime.compareTo(aTime);
            });

          final activeRides = sortedRides.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final status = data['status'] ?? '';
            return status != 'completed' && status != 'cancelled';
          }).toList();

          final activeRideList = activeRides.isNotEmpty ? [activeRides.first] : <QueryDocumentSnapshot>[];

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: kLightGreen.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kGreen.withValues(alpha: 0.2)),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Milestone Tester Panel',
                      style: TextStyle(
                        color: kGreen,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'This screen lets you create mock rides and manually push status updates. The Parent Safety system listens to these Firestore updates via Cloud Functions triggers to fire real notifications.',
                      style: TextStyle(color: kGreen, fontSize: 12, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (activeRideList.isEmpty) ...[
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Text(
                      'No active trips in simulator.',
                      style: TextStyle(color: kTextGrey, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kGreen,
                    foregroundColor: kWhite,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _creatingMockRide ? null : _createMockRide,
                  icon: _creatingMockRide
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(color: kWhite, strokeWidth: 2),
                        )
                      : const Icon(Icons.add_road_rounded),
                  label: const Text('Book Mock Ride (Loyola College → Marina Beach)'),
                ),
              ] else ...[
                const Text(
                  'Active Simulated Trip',
                  style: TextStyle(
                    color: kGreen,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                ...activeRideList.map((doc) {
                  final rideId = doc.id;
                  final data = doc.data() as Map<String, dynamic>;
                  final status = data['status'] ?? 'booked';
                  final progress = (data['progressPercent'] as num? ?? 0).toInt();
                  final halfwayNotified = data['halfwayNotifiedAt'] != null;
                  final startGeo = data['pickupLocation'] as GeoPoint?;
                  final endGeo = data['destinationLocation'] as GeoPoint?;
                  final pickupLoc = startGeo != null ? UserCoord(lat: startGeo.latitude, lng: startGeo.longitude) : UserCoord(lat: 13.0623, lng: 80.2341);
                  final destLoc = endGeo != null ? UserCoord(lat: endGeo.latitude, lng: endGeo.longitude) : UserCoord(lat: 13.0500, lng: 80.2825);

                  return Container(
                    padding: const EdgeInsets.all(18),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: kWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: kLightGrey, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Ride ID: ...${rideId.substring(rideId.length - 6)}',
                              style: const TextStyle(
                                color: kGreen,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: kLightGreen,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                status.toUpperCase(),
                                style: const TextStyle(
                                  color: kGreen,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Route: ${data['pickupLabel']} → ${data['destinationLabel']}',
                          style: const TextStyle(color: Colors.black87, fontSize: 12),
                        ),
                        const SizedBox(height: 16),
                        const Divider(height: 1, color: kLightGrey),
                        const SizedBox(height: 14),
                        const Text(
                          'Simulate Milestones',
                          style: TextStyle(
                            color: kGreen,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _actionButton(
                              label: 'Picked Up',
                              active: status == 'booked',
                              onTap: () => _updateStatus(rideId, 'picked_up'),
                            ),
                            _actionButton(
                              label: 'Start Trip',
                              active: status == 'picked_up',
                              onTap: () => _updateStatus(rideId, 'in_progress'),
                            ),
                            _actionButton(
                              label: 'Complete Ride',
                              active: status == 'in_progress',
                              onTap: () => _updateStatus(rideId, 'completed'),
                            ),
                            _actionButton(
                              label: 'Cancel Ride',
                              active: status == 'booked' || status == 'picked_up' || status == 'in_progress',
                              color: const Color(0xFFC62828),
                              onTap: () => _updateStatus(rideId, 'cancelled'),
                            ),
                          ],
                        ),
                        if (status == 'in_progress') ...[
                          const SizedBox(height: 16),
                          Container(
                            height: 220,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: kLightGrey, width: 2),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: GoogleMap(
                                initialCameraPosition: CameraPosition(
                                  target: LatLng(pickupLoc.lat, pickupLoc.lng),
                                  zoom: 12.5,
                                ),
                                markers: _buildMarkers(pickupLoc, destLoc, _currentDriverLatLng),
                                polylines: _buildPolylines(),
                                onMapCreated: (controller) {
                                  _mapController = controller;
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Realistic Buddy Movement Simulation',
                            style: TextStyle(
                              color: kGreen,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (_isSimulating) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Simulating travel along route... (Point $_currentPointIndex of ${_routePoints.length})',
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: kGreen),
                                      ),
                                      const SizedBox(height: 6),
                                      LinearProgressIndicator(
                                        value: _routePoints.isEmpty ? 0 : _currentPointIndex / _routePoints.length,
                                        color: kGreen,
                                        backgroundColor: kLightGrey,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFC62828),
                                    foregroundColor: kWhite,
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: _stopSimulation,
                                  child: const Text('Stop', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                          ] else ...[
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: kGreen,
                                  foregroundColor: kWhite,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                                label: const Text(
                                  'Start Route Simulation',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                                onPressed: () {
                                  final polyline = data['routePolyline'] ?? '';
                                  _startSimulation(rideId, polyline, data);
                                },
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Progress Percent: $progress%',
                                style: const TextStyle(
                                  color: Colors.black87,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (halfwayNotified)
                                const Row(
                                  children: [
                                    Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32), size: 14),
                                    SizedBox(width: 4),
                                    Text(
                                      'Halfway alert sent',
                                      style: TextStyle(color: Color(0xFF2E7D32), fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          Slider(
                            value: progress.toDouble(),
                            min: 0,
                            max: 100,
                            activeColor: kGreen,
                            inactiveColor: kLightGrey,
                            onChanged: (val) {
                              _updateProgress(rideId, val.round());
                            },
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
              const SizedBox(height: 30),
              const Divider(height: 1, color: kLightGrey),
              const SizedBox(height: 20),
              const Text(
                'Recent Simulated Trips History',
                style: TextStyle(
                  color: kGreen,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              ...rides.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final status = data['status'] ?? '';
                return status == 'completed' || status == 'cancelled';
              }).take(5).map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final status = data['status'] ?? '';
                final isCompleted = status == 'completed';

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: kLightGrey.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Trip ID: ...${doc.id.substring(doc.id.length - 6)}',
                            style: const TextStyle(color: kGreen, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${data['pickupLabel']} → ${data['destinationLabel']}',
                            style: const TextStyle(color: kTextGrey, fontSize: 10),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isCompleted ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          status.toUpperCase(),
                          style: TextStyle(
                            color: isCompleted ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required bool active,
    required VoidCallback onTap,
    Color color = kGreen,
  }) {
    return SizedBox(
      height: 34,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: active ? color : kTextGrey.withValues(alpha: 0.3), width: 1.5),
          foregroundColor: active ? color : kTextGrey,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          backgroundColor: active ? color.withValues(alpha: 0.04) : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        onPressed: active ? onTap : null,
        child: Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Future<void> _clientSideFallbackTrigger(String rideId, double lat, double lng) async {
    try {
      final rideDoc = await _db.collection('rides').doc(rideId).get();
      if (!rideDoc.exists) return;
      final rideData = rideDoc.data() as Map<String, dynamic>;
 
      final pickupGeo = rideData['pickupLocation'] as GeoPoint?;
      final destGeo = rideData['destinationLocation'] as GeoPoint?;
      if (pickupGeo == null || destGeo == null) return;
 
      final totalDist = _calculateDistance(pickupGeo.latitude, pickupGeo.longitude, destGeo.latitude, destGeo.longitude);
      if (totalDist == 0) return;
 
      final distRemaining = _calculateDistance(lat, lng, destGeo.latitude, destGeo.longitude);
 
      double progress = ((totalDist - distRemaining) / totalDist) * 100;
      if (progress < 0) progress = 0;
      if (progress > 100) progress = 100;
 
      await _db.collection('rides').doc(rideId).update({
        'progressPercent': progress.round(),
      });
 
      final parentId = rideData['parentId'] ?? 'mock_parent_user';
      final teenId = rideData['teenId'] ?? 'mock_teen_user';
 
      // Speed of 30 km/h -> 0.5 km/min.
      final double etaMinutes = distRemaining / 0.5;
      final int etaMinutesRounded = etaMinutes.round();
 
      final halfwayNotified = rideData['halfwayNotifiedAt'] != null;
      if (progress >= 50 && !halfwayNotified) {
        await _db.collection('rides').doc(rideId).update({
          'halfwayNotifiedAt': FieldValue.serverTimestamp(),
        });
        await _db.collection('parent_notifications').add({
          'parentId': parentId,
          'teenId': teenId,
          'rideId': rideId,
          'type': 'ride_halfway',
          'title': '🚨 Halfway Alert: Priya\'s Ride',
          'message': 'Priya is 50% of the way to the destination.\n\n'
              '• Remaining distance: ${distRemaining.toStringAsFixed(1)} km\n'
              '• Estimated Arrival: $etaMinutesRounded mins',
          'createdAt': FieldValue.serverTimestamp(),
          'read': false,
        });
      }
 
      final status = rideData['status'] ?? 'booked';
      if (distRemaining <= 0.08 && status != 'completed') {
        await _db.collection('rides').doc(rideId).update({
          'status': 'completed',
          'statusUpdatedAt': FieldValue.serverTimestamp(),
        });
        await _db.collection('parent_notifications').add({
          'parentId': parentId,
          'teenId': teenId,
          'rideId': rideId,
          'type': 'ride_completed',
          'title': '✅ Safety Update: Priya Arrived Safely',
          'message': 'Priya has safely arrived at the destination and has been dropped off.',
          'createdAt': FieldValue.serverTimestamp(),
          'read': false,
        });
      }
    } catch (e) {
      debugPrint("Error in client-side safety trigger fallback: $e");
    }
  }

  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double p = 0.017453292519943295; 
    final double a = 0.5 -
        math.cos((lat2 - lat1) * p) / 2 +
        math.cos(lat1 * p) * math.cos(lat2 * p) * (1 - math.cos((lon2 - lon1) * p)) / 2;
    return 12742 * math.asin(math.sqrt(a)); 
  }
}
