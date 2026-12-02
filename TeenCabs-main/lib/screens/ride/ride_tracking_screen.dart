import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import '../../services/matching_service.dart';
import '../../services/session_data.dart';
import '../../services/notification_service.dart';
import '../onboarding/pre_swipe_screen.dart';
import '../match/match_screen.dart';

// ── DESIGN TOKENS ──────────────────────────────────────────
const Color kGreen      = Color(0xFF024425);
const Color kWhite      = Color(0xFFFFFFFF);
const Color kOffWhite   = Color(0xFFF7F9F7);
const Color kLightGrey  = Color(0xFFF2F4F2);
const Color kTextGrey   = Color(0xFF8A8A8A);
const Color kGold       = Color(0xFFD4A843);
const Color kCancelRed  = Color(0xFFE74C3C);

enum TrackingState {
  waitingApproval,
  declined,
  accepted,
  arrived,
  inProgress,
  completed,
  cancelled
}

class RideTrackingScreen extends StatefulWidget {
  final BuddyMatch selectedBuddy;
  final List<BuddyMatch> remainingMatches;
  final UserCoord pickupCoord;
  final UserCoord destCoord;
  final String pickupLabel;
  final String destLabel;
  final String currentUserId;

  const RideTrackingScreen({
    super.key,
    required this.selectedBuddy,
    required this.remainingMatches,
    required this.pickupCoord,
    required this.destCoord,
    required this.pickupLabel,
    required this.destLabel,
    required this.currentUserId,
  });

  @override
  State<RideTrackingScreen> createState() => _RideTrackingScreenState();
}

class _RideTrackingScreenState extends State<RideTrackingScreen> with SingleTickerProviderStateMixin {
  late BuddyMatch _currentBuddy;
  late List<BuddyMatch> _remaining;
  TrackingState _state = TrackingState.waitingApproval;
  late String _otp;
  
  // Parent Safety Watch States
  bool _halfwayNotified = false;
  int _selectedRating = 0;
  
  // Animation controller for the waiting radar pulse
  late AnimationController _pulseController;
  Timer? _approvalTimer;
  Timer? _trackingTimer;

  // Map settings
  GoogleMapController? _mapController;
  LatLng? _driverLocation;
  int _simulationStep = 0;
  final int _totalSteps = 15;

  // Selected driver starting point
  late LatLng _driverStartLoc;

  // Mock driver detail extractors
  String _getAvatarUrl(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('arjun')) return 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150';
    if (lower.contains('preethi')) return 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=150';
    if (lower.contains('karthik')) return 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=150';
    if (lower.contains('divya')) return 'https://images.unsplash.com/photo-1544005313-94ddf0286df2?w=150';
    if (lower.contains('suresh')) return 'https://images.unsplash.com/photo-1522075469751-3a6694fb2f61?w=150';
    if (lower.contains('rahul')) return 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=150';
    if (lower.contains('ananya')) return 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150';
    if (lower.contains('meera')) return 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=150';

    final femalePics = [
      'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=150',
      'https://images.unsplash.com/photo-1488426862026-3ee34a7d66df?w=150',
      'https://images.unsplash.com/photo-1524504388940-b1c1722653e1?w=150',
      'https://images.unsplash.com/photo-1508214751196-bcfd4ca60f91?w=150',
    ];
    final malePics = [
      'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?w=150',
      'https://images.unsplash.com/photo-1492562080023-ab3db95bfbce?w=150',
      'https://images.unsplash.com/photo-1489980508314-941910ded1f4?w=150',
      'https://images.unsplash.com/photo-1519085360753-af0119f7cbe7?w=150',
    ];

    final isFemale = lower.contains('priya') || lower.contains('ananya') || lower.contains('meera') || lower.contains('preethi') || lower.contains('divya') || lower.contains('female');
    final list = isFemale ? femalePics : malePics;
    return list[name.hashCode.abs() % list.length];
  }

  String _getVehicleColor(String name) {
    if (name.contains('Arjun')) return 'White';
    if (name.contains('Preethi')) return 'Red';
    if (name.contains('Karthik')) return 'Grey';
    if (name.contains('Divya')) return 'Blue';
    return 'Black';
  }

  String _getVehicleDescription(BuddyMatch buddy) {
    final color = _getVehicleColor(buddy.buddyName);
    return '$color ${buddy.vehicle}';
  }

  IconData _getVehicleIcon(String vehicleType) {
    final type = vehicleType.toLowerCase();
    if (type == 'bike') return Icons.two_wheeler_rounded;
    if (type == 'auto') return Icons.local_taxi_rounded;
    return Icons.directions_car_filled_rounded;
  }

  String _getLicensePlate(String name) {
    final int hash = name.hashCode.abs() % 9000 + 1000;
    return 'TN 07 BY $hash';
  }

  String _getPhoneNumber(String name) {
    final int hash = name.hashCode.abs() % 900000 + 100000;
    return '+91 9840$hash';
  }

  double _calculatePrice(double distance) {
    return 30.0 + (distance * 15.0);
  }

  String _guardianId = 'mock_parent_user';

  @override
  void initState() {
    super.initState();
    _otp = '${Random().nextInt(9000) + 1000}';
    _currentBuddy = widget.selectedBuddy;
    _remaining = List.from(widget.remainingMatches);
    
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    // Force permission check dialog when the tracking starts
    NotificationService().requestPermissions();

    _loadGuardianId();
    _initApprovalSimulation();
  }

  Future<void> _loadGuardianId() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.currentUserId)
          .get();
      if (doc.exists) {
        final data = doc.data();
        if (data != null && data['guardianId'] != null) {
          setState(() {
            _guardianId = data['guardianId'] as String;
          });
        }
      }
    } catch (e) {
      debugPrint("Error loading guardianId: $e");
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _approvalTimer?.cancel();
    _trackingTimer?.cancel();
    super.dispose();
  }

  void _initApprovalSimulation() {
    _state = TrackingState.waitingApproval;
    _pulseController.repeat();
    _approvalTimer?.cancel();
    _trackingTimer?.cancel();
    
    // Determine a mock driver starting point (roughly 3-9 km away from pickup)
    // For realism, let's place it at our calculated offset
    final double angle = Random().nextDouble() * 2 * pi;
    final double distanceDegLat = (_currentBuddy.distanceKm / 111.0) * sin(angle);
    final double distanceDegLng = (_currentBuddy.distanceKm / 108.0) * cos(angle);

    _driverStartLoc = LatLng(
      widget.pickupCoord.lat + distanceDegLat,
      widget.pickupCoord.lng + distanceDegLng,
    );
    _driverLocation = _driverStartLoc;
    _simulationStep = 0;

    // Trigger auto-acceptance after 4 seconds if not manual accepted/declined
    _approvalTimer = Timer(const Duration(seconds: 4), () {
      _acceptRide();
    });
  }

  void _acceptRide() {
    _approvalTimer?.cancel();
    setState(() {
      _state = TrackingState.accepted;
    });

    final String buddyName = _currentBuddy.buddyName;
    final int buddyAge = _currentBuddy.age;
    final String buddyProfession = _currentBuddy.profession;
    final String buddyPhone = _getPhoneNumber(buddyName);
    final String buddyVehicle = _getVehicleDescription(_currentBuddy);
    
    final String message = "Priya has booked a ride from ${widget.pickupLabel} to ${widget.destLabel}.\n\n"
        "Buddy Details:\n"
        "• Name: $buddyName (Age $buddyAge, $buddyProfession)\n"
        "• Phone: $buddyPhone\n"
        "• Vehicle: $buddyVehicle";

    _sendParentNotification(
      'ride_booked', 
      '🚕 Safe Ride Confirmed: Priya\'s Trip', 
      message
    );
    _startDriverTrackingSimulation();
  }

  void _declineRide() {
    _approvalTimer?.cancel();
    _trackingTimer?.cancel();
    setState(() {
      _state = TrackingState.declined;
    });
  }

  void _startDriverTrackingSimulation() {
    _trackingTimer?.cancel();
    _trackingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;

      setState(() {
        _simulationStep++;
        
        if (_state == TrackingState.accepted) {
          // Move from start location to pickup location
          double t = _simulationStep / _totalSteps;
          if (t >= 1.0) {
            t = 1.0;
            _state = TrackingState.arrived;
            _trackingTimer?.cancel();
          }
          
          _driverLocation = LatLng(
            _driverStartLoc.latitude + (widget.pickupCoord.lat - _driverStartLoc.latitude) * t,
            _driverStartLoc.longitude + (widget.pickupCoord.lng - _driverStartLoc.longitude) * t,
          );
        } else if (_state == TrackingState.inProgress) {
          // Move from pickup location to destination location
          double t = _simulationStep / _totalSteps;
          
          // Calculate distance in real-time
          double totalDist = Geolocator.distanceBetween(
            widget.pickupCoord.lat, widget.pickupCoord.lng,
            widget.destCoord.lat, widget.destCoord.lng
          );
          double remainingDist = Geolocator.distanceBetween(
            _driverLocation!.latitude, _driverLocation!.longitude,
            widget.destCoord.lat, widget.destCoord.lng
          );
          
          // Check for halfway milestone
          if (remainingDist <= totalDist / 2 && !_halfwayNotified) {
            _halfwayNotified = true;
            final double remainingDistKm = remainingDist / 1000.0;
            // 30 km/h -> 0.5 km/min.
            final int etaMinutes = (remainingDistKm / 0.5).round();
            _sendParentNotification(
              'ride_halfway', 
              '🚨 Halfway Alert: Priya\'s Ride', 
              'Priya is 50% of the way to ${widget.destLabel}.\n\n'
              '• Remaining distance: ${remainingDistKm.toStringAsFixed(1)} km\n'
              '• Estimated Arrival: $etaMinutes mins'
            );
          }

          if (t >= 1.0) {
            t = 1.0;
            _state = TrackingState.completed;
            _trackingTimer?.cancel();
            _sendParentNotification(
              'ride_completed', 
              '✅ Safety Update: Priya Arrived Safely', 
              'Priya has safely arrived at ${widget.destLabel} and has been dropped off.'
            );
          }

          _driverLocation = LatLng(
            widget.pickupCoord.lat + (widget.destCoord.lat - widget.pickupCoord.lat) * t,
            widget.pickupCoord.lng + (widget.destCoord.lng - widget.pickupCoord.lng) * t,
          );
        }
      });

      // Animate map camera to follow driver
      if (_driverLocation != null && _mapController != null) {
        _mapController!.animateCamera(
          CameraUpdate.newLatLng(_driverLocation!),
        );
      }
    });
  }

  void _startRide() {
    setState(() {
      _state = TrackingState.inProgress;
      _simulationStep = 0;
    });
    _sendParentNotification(
      'buddy_picked_up', 
      '👋 Priya Picked Up', 
      'Priya has been picked up by the travel buddy and the ride has started.'
    );
    _startDriverTrackingSimulation();
  }

  Future<void> _cancelRide() async {
    _approvalTimer?.cancel();
    _trackingTimer?.cancel();

    // Write cancellation in Firestore for demo purposes
    try {
      await FirebaseFirestore.instance.collection('rides').add({
        'teenId': widget.currentUserId,
        'buddyId': _currentBuddy.buddyId,
        'status': 'cancelled',
        'statusUpdatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}

    _sendParentNotification(
      'ride_cancelled', 
      'Ride Cancelled', 
      "Priya's ride request with ${_currentBuddy.buddyName} to ${widget.destLabel} has been cancelled."
    );

    if (mounted) {
      setState(() {
        _state = TrackingState.cancelled;
      });
    }
  }

  // ── BUILD MARKERS ──────────────────────────────────────────
  Set<Marker> _buildMarkers() {
    final markers = <Marker>{};

    // User Pickup marker
    markers.add(Marker(
      markerId: const MarkerId('pickup'),
      position: LatLng(widget.pickupCoord.lat, widget.pickupCoord.lng),
      infoWindow: InfoWindow(title: 'Pickup: ${widget.pickupLabel}'),
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
    ));

    // Destination marker
    markers.add(Marker(
      markerId: const MarkerId('destination'),
      position: LatLng(widget.destCoord.lat, widget.destCoord.lng),
      infoWindow: InfoWindow(title: 'Destination: ${widget.destLabel}'),
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
    ));

    // Driver/Buddy marker
    if (_driverLocation != null) {
      markers.add(Marker(
        markerId: const MarkerId('driver'),
        position: _driverLocation!,
        infoWindow: InfoWindow(title: '${_currentBuddy.buddyName} (${_currentBuddy.profession})'),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
      ));
    }

    return markers;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kOffWhite,
      body: SafeArea(
        child: Column(
          children: [
            // Top App Bar
            _buildTopBar(),
            
            // Main Content Area
            Expanded(
              child: Stack(
                children: [
                  // Map View (for active tracking)
                  if (_state != TrackingState.waitingApproval && 
                      _state != TrackingState.declined && 
                      _state != TrackingState.cancelled)
                    GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: LatLng(widget.pickupCoord.lat, widget.pickupCoord.lng),
                        zoom: 13.5,
                      ),
                      markers: _buildMarkers(),
                      onMapCreated: (controller) {
                        _mapController = controller;
                      },
                    ),

                  // Request Radar Overlay
                  if (_state == TrackingState.waitingApproval)
                    _buildRadarOverlay(),

                  // Declined Selection Overlay
                  if (_state == TrackingState.declined)
                    _buildDeclinedOverlay(),

                  // Cancelled Overlay
                  if (_state == TrackingState.cancelled)
                    _buildCancelledOverlay(),

                  // Professional bottom details panel (Uber-like bottom sheet)
                  if (_state != TrackingState.waitingApproval && 
                      _state != TrackingState.declined && 
                      _state != TrackingState.cancelled)
                    _buildUberBottomPanel(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── APP BAR ────────────────────────────────────────────────
  Widget _buildTopBar() {
    return Container(
      color: kWhite,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black, size: 20),
            onPressed: () {
              _approvalTimer?.cancel();
              _trackingTimer?.cancel();
              Navigator.pop(context);
            },
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _state == TrackingState.waitingApproval 
                  ? 'Requesting Ride' 
                  : _state == TrackingState.declined 
                      ? 'Ride Declined' 
                      : 'Vibe Ride Tracking',
              style: const TextStyle(
                color: Colors.black,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── RADAR REQUESTING LAYOUT ────────────────────────────────
  Widget _buildRadarOverlay() {
    return Container(
      color: kOffWhite,
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Radar pulsing animation
          Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  return Container(
                    width: 180 * _pulseController.value,
                    height: 180 * _pulseController.value,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: kGreen.withOpacity(0.15 * (1 - _pulseController.value)),
                    ),
                  );
                },
              ),
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  return Container(
                    width: 280 * _pulseController.value,
                    height: 280 * _pulseController.value,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: kGreen.withOpacity(0.08 * (1 - _pulseController.value)),
                    ),
                  );
                },
              ),
              CircleAvatar(
                radius: 46,
                backgroundColor: kGreen.withOpacity(0.08),
                child: CircleAvatar(
                  radius: 42,
                  backgroundImage: NetworkImage(_getAvatarUrl(_currentBuddy.buddyName)),
                  backgroundColor: kLightGrey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Text(
            'Requesting ${_currentBuddy.buddyName}',
            style: const TextStyle(
              color: Colors.black,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${_currentBuddy.profession}  ·  ${_currentBuddy.age} yrs',
            style: const TextStyle(color: kTextGrey, fontSize: 14),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: kWhite,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: kLightGrey),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: kGreen),
                ),
                const SizedBox(width: 10),
                Text(
                  'Waiting for approval...',
                  style: TextStyle(
                    color: kGreen.withOpacity(0.9),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          // Simulator helper controls at the bottom
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kLightGrey),
            ),
            child: Column(
              children: [
                const Text(
                  'Simulation Testing Console',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: kTextGrey),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: kCancelRed,
                          side: const BorderSide(color: kCancelRed),
                        ),
                        onPressed: _declineRide,
                        child: const Text('Decline', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kGreen,
                          foregroundColor: kWhite,
                        ),
                        onPressed: _acceptRide,
                        child: const Text('Accept', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Cancel Request button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: kCancelRed,
                side: const BorderSide(color: kLightGrey),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _cancelRide,
              child: const Text(
                'Cancel Request',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── DECLINED RIDE RETRY OVERLAY ────────────────────────────
  Widget _buildDeclinedOverlay() {
    return Container(
      color: kOffWhite,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Large warning/declined circular icon
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFDF2F2),
              border: Border.all(color: const Color(0xFFFDE8E8), width: 3),
            ),
            child: const Icon(
              Icons.do_not_disturb_on_rounded,
              color: kCancelRed,
              size: 48,
            ),
          ),
          const SizedBox(height: 28),
          
          // Title
          Text(
            '${_currentBuddy.buddyName} is Busy',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.black,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          
          // Subtitle description
          Text(
            'This buddy is currently offline or unable to accept your ride request right now.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: kTextGrey,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          
          const Spacer(),
          
          // Try Another Buddy button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kGreen,
                foregroundColor: kWhite,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              onPressed: () {
                if (_remaining.isEmpty) {
                  // No other matches available, go back to start
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (context) => const PreSwipeScreen()),
                    (route) => false,
                  );
                } else {
                  // Go back to the match screen with the updated matches list
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MatchScreen(matches: _remaining),
                    ),
                  );
                }
              },
              child: Text(
                _remaining.isEmpty ? 'Search Again' : 'Try Another Buddy',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          
          const SizedBox(height: 12),
          
          // Cancel Ride completely button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: kCancelRed,
                side: const BorderSide(color: kLightGrey),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _cancelRide,
              child: const Text(
                'Cancel Ride',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCancelledOverlay() {
    return Container(
      color: kOffWhite,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Large cancel circular icon
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFDF2F2),
              border: Border.all(color: const Color(0xFFFDE8E8), width: 3),
            ),
            child: const Icon(
              Icons.cancel_rounded,
              color: kCancelRed,
              size: 56,
            ),
          ),
          const SizedBox(height: 28),
          
          // Title
          const Text(
            'Ride Cancelled',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          
          // Subtitle description
          const Text(
            'You have successfully cancelled this ride. No fee has been charged to your account.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: kTextGrey,
              fontSize: 15,
              height: 1.4,
            ),
          ),
          
          const Spacer(),
          
          // Finish & Go Home button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: kGreen,
                foregroundColor: kWhite,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              onPressed: () {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const PreSwipeScreen()),
                  (route) => false,
                );
              },
              child: const Text(
                'Go back to Home',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRatingView() {
    final double price = _calculatePrice(_currentBuddy.distanceKm);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: kLightGrey,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Icon(Icons.check_circle_rounded, color: kGreen, size: 48),
        const SizedBox(height: 10),
        const Text(
          'Trip Completed Safely!',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: kGreen,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Total Fare: ₹${price.round()}',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: kTextGrey,
          ),
        ),
        const SizedBox(height: 20),
        const Divider(height: 1, color: kLightGrey),
        const SizedBox(height: 20),
        CircleAvatar(
          radius: 36,
          backgroundImage: NetworkImage(_getAvatarUrl(_currentBuddy.buddyName)),
          backgroundColor: kLightGrey,
        ),
        const SizedBox(height: 12),
        Text(
          'How was your ride with ${_currentBuddy.buddyName}?',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Your rating is optional and helps us maintain safety.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: kTextGrey,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(5, (index) {
            final starNumber = index + 1;
            final isSelected = starNumber <= _selectedRating;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _selectedRating = starNumber;
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Icon(
                  Icons.star_rounded,
                  color: isSelected ? kGold : kLightGrey.withValues(alpha: 0.5),
                  size: 38,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 52,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: kLightGrey, width: 1.5),
                    foregroundColor: kTextGrey,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (context) => const PreSwipeScreen()),
                      (route) => false,
                    );
                  },
                  child: const Text(
                    'Skip',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: SizedBox(
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _selectedRating > 0 ? kGreen : kLightGrey,
                    foregroundColor: _selectedRating > 0 ? kWhite : kTextGrey,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  onPressed: _selectedRating > 0
                      ? () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Thank you for rating ${_currentBuddy.buddyName} $_selectedRating stars!'),
                              backgroundColor: kGreen,
                            ),
                          );
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(builder: (context) => const PreSwipeScreen()),
                            (route) => false,
                          );
                        }
                      : null,
                  child: const Text(
                    'Submit Rating',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── UBER-STYLE BOTTOM INFO PANEL ───────────────────────────
  Widget _buildUberBottomPanel() {
    final double price = _calculatePrice(_currentBuddy.distanceKm);

    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: kWhite,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 15,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: _state == TrackingState.completed
            ? _buildRatingView()
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status and ETA header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _state == TrackingState.accepted
                          ? 'Buddy is arriving'
                          : _state == TrackingState.arrived
                              ? 'Buddy has arrived!'
                              : _state == TrackingState.inProgress
                                  ? 'Heading to Destination'
                                  : 'Arrived at Destination',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: kGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _state == TrackingState.accepted
                          ? 'Pick-up in ${max(1, (_currentBuddy.etaMinutes * (1 - _simulationStep / _totalSteps)).round())} mins'
                          : _state == TrackingState.arrived
                              ? 'Meet Priya at pickup spot'
                              : _state == TrackingState.inProgress
                                  ? 'Arriving in ${max(1, (10 * (1 - _simulationStep / _totalSteps)).round())} mins'
                                  : 'Trip completed safely',
                      style: const TextStyle(
                        fontSize: 14,
                        color: kTextGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                // Ride progress dots indicator
                Row(
                  children: [
                    _buildProgressDot(_state == TrackingState.accepted || _state == TrackingState.arrived || _state == TrackingState.inProgress || _state == TrackingState.completed),
                    const SizedBox(width: 4),
                    _buildProgressDot(_state == TrackingState.inProgress || _state == TrackingState.completed),
                    const SizedBox(width: 4),
                    _buildProgressDot(_state == TrackingState.completed),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Divider(height: 1, color: kLightGrey),
            const SizedBox(height: 18),

            // Driver detail row
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundImage: NetworkImage(_getAvatarUrl(_currentBuddy.buddyName)),
                  backgroundColor: kLightGrey,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _currentBuddy.buddyName,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: kLightGrey,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.star_rounded, color: kGold, size: 14),
                                const SizedBox(width: 2),
                                Text(
                                  _currentBuddy.ratingAverage.toStringAsFixed(1),
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_currentBuddy.profession}  ·  ${_currentBuddy.age} yrs',
                        style: const TextStyle(fontSize: 15, color: kTextGrey, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _getPhoneNumber(_currentBuddy.buddyName),
                        style: const TextStyle(fontSize: 15, color: kTextGrey, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                // Phone action button
                IconButton(
                  icon: const CircleAvatar(
                    radius: 24,
                    backgroundColor: kLightGrey,
                    child: Icon(Icons.phone_rounded, color: Colors.black, size: 22),
                  ),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Calling ${_currentBuddy.buddyName} at ${_getPhoneNumber(_currentBuddy.buddyName)}...')),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Divider(height: 1, color: kLightGrey),
            const SizedBox(height: 18),

            // Vehicle detail row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      _getVehicleIcon(_currentBuddy.vehicleType),
                      color: kGreen,
                      size: 32,
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getVehicleDescription(_currentBuddy),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFEC99), // yellow plate
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: Colors.black26),
                              ),
                              child: Text(
                                _getLicensePlate(_currentBuddy.buddyName),
                                style: const TextStyle(fontSize: 13, color: Colors.black, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                              ),
                            ),
                            if (_state == TrackingState.accepted || _state == TrackingState.arrived) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: kGreen.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: kGreen.withOpacity(0.3)),
                                ),
                                child: Text(
                                  'PIN: $_otp',
                                  style: const TextStyle(fontSize: 13, color: kGreen, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                // Fare Amount
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${price.round()}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: kGreen),
                    ),
                    const Text(
                      'VibeFare',
                      style: TextStyle(fontSize: 12, color: kTextGrey, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Control Action Button (Cancel or Start)
            Row(
              children: [
                if (_state != TrackingState.completed && _state != TrackingState.inProgress) ...[
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kCancelRed,
                          foregroundColor: kWhite,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        onPressed: _cancelRide,
                        child: const Text('Cancel Ride', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 3,
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kGreen,
                        foregroundColor: kWhite,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                      onPressed: () {
                        if (_state == TrackingState.arrived) {
                          _startRide();
                        } else if (_state == TrackingState.completed) {
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(builder: (context) => const PreSwipeScreen()),
                            (route) => false,
                          );
                        } else {
                          // Simulation fast-forward for accepted/inProgress
                          setState(() {
                            if (_state == TrackingState.accepted) {
                              _state = TrackingState.arrived;
                              _driverLocation = LatLng(widget.pickupCoord.lat, widget.pickupCoord.lng);
                            } else if (_state == TrackingState.inProgress) {
                              _state = TrackingState.completed;
                              _driverLocation = LatLng(widget.destCoord.lat, widget.destCoord.lng);
                            }
                            _trackingTimer?.cancel();
                          });
                        }
                      },
                      child: Text(
                        _state == TrackingState.accepted
                            ? 'Skip to Arrival'
                            : _state == TrackingState.arrived
                                ? 'Start Ride'
                                : _state == TrackingState.inProgress
                                    ? 'Complete Ride'
                                    : 'Finish & Go Home',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressDot(bool active) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? kGreen : kLightGrey,
      ),
    );
  }

  Future<void> _sendParentNotification(String type, String title, String message) async {
    try {
      await FirebaseFirestore.instance.collection('parent_notifications').add({
        'parentId': _guardianId, // linked parent
        'teenId': widget.currentUserId,
        'type': type,
        'title': title,
        'message': message,
        'readStatus': false,
        'createdAt': FieldValue.serverTimestamp(),
        'buddySnapshot': {
          'name': _currentBuddy.buddyName,
          'age': _currentBuddy.age,
          'rating': _currentBuddy.ratingAverage,
          'occupation': _currentBuddy.profession,
          'phone': _getPhoneNumber(_currentBuddy.buddyName),
          'vehicle': _getVehicleDescription(_currentBuddy),
          'plate': _getLicensePlate(_currentBuddy.buddyName),
        },
        'rideSnapshot': {
          'pickup': widget.pickupLabel,
          'destination': widget.destLabel,
          'price': _calculatePrice(_currentBuddy.distanceKm).round(),
        }
      });
      print("Parent notification successfully sent to Firestore: $type");
    } catch (e) {
      print("Error sending parent notification to Firestore: $e");
    }
  }
}
