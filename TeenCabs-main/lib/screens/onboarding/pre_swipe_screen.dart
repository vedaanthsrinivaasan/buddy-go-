import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';

import '../../services/session_data.dart';
import '../../services/location_service.dart';
import 'swipe_screen.dart';


// ── DESIGN TOKENS ──────────────────────────────────────────
const Color kGreen      = Color(0xFF024425);
const Color kWhite      = Color(0xFFFFFFFF);
const Color kLightGrey  = Color(0xFFF3F3F3);
const Color kBorderGrey = Color(0xFFE2E2E2);
const Color kTextGrey   = Color(0xFF7A7A7A);
const Color kLightGreen = Color(0xFFE8F5E9);

class PreSwipeScreen extends StatefulWidget {
  const PreSwipeScreen({super.key});
  @override
  State<PreSwipeScreen> createState() => _PreSwipeScreenState();
}

class _PreSwipeScreenState extends State<PreSwipeScreen> {
  String _selectedVehicle = 'Car';
  bool _useCurrentLocation = false;
  
  final TextEditingController _pickupController      = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  
  final FocusNode _pickupFocusNode      = FocusNode();
  final FocusNode _destinationFocusNode = FocusNode();
  
  List<Map<String, dynamic>> _suggestions = [];
  final LocationService _locationSvc = LocationService();
  
  String _activeField = 'pickup';

  // Comprehensive A-Z local dictionary for instant lookup
  final Map<String, List<Map<String, String>>> _localLandmarks = {
    'a': [
      {'description': 'Adyar, Chennai, Tamil Nadu', 'place_id': 'loc_adyar'},
      {'description': 'Anna Nagar, Chennai, Tamil Nadu', 'place_id': 'loc_annanagar'},
      {'description': 'Alwarpet, Chennai, Tamil Nadu', 'place_id': 'loc_alwarpet'},
      {'description': 'Ambattur, Chennai, Tamil Nadu', 'place_id': 'loc_ambattur'},
      {'description': 'Aminjikarai, Chennai, Tamil Nadu', 'place_id': 'loc_aminjikarai'},
    ],
    'b': [
      {'description': 'Besant Nagar, Chennai, Tamil Nadu', 'place_id': 'loc_besantnagar'},
      {'description': 'Broadway, Chennai, Tamil Nadu', 'place_id': 'loc_broadway'},
      {'description': 'Basin Bridge, Chennai, Tamil Nadu', 'place_id': 'loc_basinbridge'},
      {'description': 'Baby Nagar, Chennai, Tamil Nadu', 'place_id': 'loc_babynagar'},
    ],
    'c': [
      {'description': 'Chennai Central, Chennai, Tamil Nadu', 'place_id': 'loc_central'},
      {'description': 'Chetpet, Chennai, Tamil Nadu', 'place_id': 'loc_chetpet'},
      {'description': 'Chromepet, Chennai, Tamil Nadu', 'place_id': 'loc_chromepet'},
      {'description': 'Choolaimedu, Chennai, Tamil Nadu', 'place_id': 'loc_choolaimedu'},
      {'description': 'Cathedral Road, Chennai, Tamil Nadu', 'place_id': 'loc_cathedral'},
    ],
    'd': [
      {'description': 'DLF IT Park, Chennai, Tamil Nadu', 'place_id': 'loc_dlf'},
      {'description': 'Dhandeeswaram, Chennai, Tamil Nadu', 'place_id': 'loc_dhandeeswaram'},
      {'description': 'Doveton, Chennai, Tamil Nadu', 'place_id': 'loc_doveton'},
    ],
    'e': [
      {'description': 'Egmore, Chennai, Tamil Nadu', 'place_id': 'loc_egmore'},
      {'description': 'Ekkattuthangal, Chennai, Tamil Nadu', 'place_id': 'loc_ekkat'},
      {'description': 'East Coast Road (ECR), Chennai, Tamil Nadu', 'place_id': 'loc_ecr'},
      {'description': 'Ennore, Chennai, Tamil Nadu', 'place_id': 'loc_ennore'},
    ],
    'f': [
      {'description': 'Foreshore Estate, Chennai, Tamil Nadu', 'place_id': 'loc_foreshore'},
      {'description': 'Flower Bazaar, Chennai, Tamil Nadu', 'place_id': 'loc_flowerbazaar'},
      {'description': 'Fort St. George, Chennai, Tamil Nadu', 'place_id': 'loc_fort'},
    ],
    'g': [
      {'description': 'Guindy, Chennai, Tamil Nadu', 'place_id': 'loc_guindy'},
      {'description': 'Gopalapuram, Chennai, Tamil Nadu', 'place_id': 'loc_gopalapuram'},
      {'description': 'G.N. Chetty Road, Chennai, Tamil Nadu', 'place_id': 'loc_gnchetty'},
      {'description': 'Government Estate, Chennai, Tamil Nadu', 'place_id': 'loc_govestate'},
    ],
    'h': [
      {'description': 'Haddows Road, Chennai, Tamil Nadu', 'place_id': 'loc_haddows'},
      {'description': 'Harrington Road, Chennai, Tamil Nadu', 'place_id': 'loc_harrington'},
    ],
    'i': [
      {'description': 'IIT Madras, Chennai, Tamil Nadu', 'place_id': 'loc_iit'},
      {'description': 'Injambakkam, Chennai, Tamil Nadu', 'place_id': 'loc_injambakkam'},
      {'description': 'ICF Colony, Chennai, Tamil Nadu', 'place_id': 'loc_icf'},
      {'description': 'Iyyappanthangal, Chennai, Tamil Nadu', 'place_id': 'loc_iyya'},
    ],
    'j': [
      {'description': 'Jafferkhanpet, Chennai, Tamil Nadu', 'place_id': 'loc_jaffer'},
      {'description': 'Jaganathapuram, Chennai, Tamil Nadu', 'place_id': 'loc_jaganatha'},
    ],
    'k': [
      {'description': 'Kilpauk, Chennai, Tamil Nadu', 'place_id': 'loc_kilpauk'},
      {'description': 'Kodambakkam, Chennai, Tamil Nadu', 'place_id': 'loc_kodambakkam'},
      {'description': 'Kotturpuram, Chennai, Tamil Nadu', 'place_id': 'loc_kotturpuram'},
      {'description': 'Koyambedu, Chennai, Tamil Nadu', 'place_id': 'loc_koyambedu'},
      {'description': 'Karapakkam, Chennai, Tamil Nadu', 'place_id': 'loc_karapakkam'},
    ],
    'l': [
      {'description': 'Luz Corner, Chennai, Tamil Nadu', 'place_id': 'loc_luz'},
      {'description': 'Loyola College, Chennai, Tamil Nadu', 'place_id': 'loc_loyola'},
      {'description': 'Landmark Hotel, Chennai, Tamil Nadu', 'place_id': 'loc_landmark'},
    ],
    'm': [
      {'description': 'Marina Beach, Chennai, Tamil Nadu', 'place_id': 'loc_marina'},
      {'description': 'Mylapore, Chennai, Tamil Nadu', 'place_id': 'loc_mylapore'},
      {'description': 'Madipakkam, Chennai, Tamil Nadu', 'place_id': 'loc_madipakkam'},
      {'description': 'Mogappair, Chennai, Tamil Nadu', 'place_id': 'loc_mogappair'},
      {'description': 'Mount Road, Chennai, Tamil Nadu', 'place_id': 'loc_mountroad'},
    ],
    'n': [
      {'description': 'Nungambakkam, Chennai, Tamil Nadu', 'place_id': 'loc_nungambakkam'},
      {'description': 'Nandanam, Chennai, Tamil Nadu', 'place_id': 'loc_nandanam'},
      {'description': 'Neelankarai, Chennai, Tamil Nadu', 'place_id': 'loc_neelankarai'},
      {'description': 'Nesapakkam, Chennai, Tamil Nadu', 'place_id': 'loc_nesapakkam'},
    ],
    'o': [
      {'description': 'Old Mahabalipuram Road (OMR), Chennai, Tamil Nadu', 'place_id': 'loc_omr'},
      {'description': 'Otteri, Chennai, Tamil Nadu', 'place_id': 'loc_otteri'},
      {'description': 'One IT Park, Chennai, Tamil Nadu', 'place_id': 'loc_oneit'},
    ],
    'p': [
      {'description': 'Porur, Chennai, Tamil Nadu', 'place_id': 'loc_porur'},
      {'description': 'Pallavaram, Chennai, Tamil Nadu', 'place_id': 'loc_pallavaram'},
      {'description': 'Pattalam, Chennai, Tamil Nadu', 'place_id': 'loc_pattalam'},
      {'description': 'Poonamallee, Chennai, Tamil Nadu', 'place_id': 'loc_poonamallee'},
      {'description': 'Perambur, Chennai, Tamil Nadu', 'place_id': 'loc_perambur'},
      {'description': 'Purasawalkam, Chennai, Tamil Nadu', 'place_id': 'loc_purasai'},
    ],
    'q': [
      {'description': 'Quality Inn Chennai, Chennai, Tamil Nadu', 'place_id': 'loc_quality'},
      {'description': 'Queen Marys College, Chennai, Tamil Nadu', 'place_id': 'loc_queenmarys'},
      {'description': 'Quibble Island, Chennai, Tamil Nadu', 'place_id': 'loc_quibble'},
    ],
    'r': [
      {'description': 'Royapettah, Chennai, Tamil Nadu', 'place_id': 'loc_royapettah'},
      {'description': 'Royapuram, Chennai, Tamil Nadu', 'place_id': 'loc_royapuram'},
      {'description': 'Radhakrishnan Salai, Chennai, Tamil Nadu', 'place_id': 'loc_rksalai'},
      {'description': 'R.A. Puram, Chennai, Tamil Nadu', 'place_id': 'loc_rapuram'},
    ],
    's': [
      {'description': 'Saidapet, Chennai, Tamil Nadu', 'place_id': 'loc_saidapet'},
      {'description': 'Sowcarpet, Chennai, Tamil Nadu', 'place_id': 'loc_sowcarpet'},
      {'description': 'Santhome, Chennai, Tamil Nadu', 'place_id': 'loc_santhome'},
      {'description': 'Sholinganallur, Chennai, Tamil Nadu', 'place_id': 'loc_sholinganallur'},
      {'description': 'Selaiyur, Chennai, Tamil Nadu', 'place_id': 'loc_selaiyur'},
    ],
    't': [
      {'description': 'T. Nagar, Chennai, Tamil Nadu', 'place_id': 'loc_tnagar'},
      {'description': 'Thiruvanmiyur, Chennai, Tamil Nadu', 'place_id': 'loc_thiruvanmiyur'},
      {'description': 'Tambaram, Chennai, Tamil Nadu', 'place_id': 'loc_tambaram'},
      {'description': 'Triplicane, Chennai, Tamil Nadu', 'place_id': 'loc_triplicane'},
      {'description': 'Teynampet, Chennai, Tamil Nadu', 'place_id': 'loc_teynampet'},
    ],
    'u': [
      {'description': 'Ullagaram, Chennai, Tamil Nadu', 'place_id': 'loc_ullagaram'},
      {'description': 'Urapakkam, Chennai, Tamil Nadu', 'place_id': 'loc_urapakkam'},
    ],
    'v': [
      {'description': 'Velachery, Chennai, Tamil Nadu', 'place_id': 'loc_velachery'},
      {'description': 'Vadapalani, Chennai, Tamil Nadu', 'place_id': 'loc_vadapalani'},
      {'description': 'Vandalur, Chennai, Tamil Nadu', 'place_id': 'loc_vandalur'},
      {'description': 'Valasaravakkam, Chennai, Tamil Nadu', 'place_id': 'loc_valasaravakkam'},
      {'description': 'Vyasarpadi, Chennai, Tamil Nadu', 'place_id': 'loc_vyasarpadi'},
    ],
    'w': [
      {'description': 'West Mambalam, Chennai, Tamil Nadu', 'place_id': 'loc_westmambalam'},
      {'description': 'Washermanpet, Chennai, Tamil Nadu', 'place_id': 'loc_washermanpet'},
    ],
    'x': [
      {'description': 'Xavier Institute, Chennai, Tamil Nadu', 'place_id': 'loc_xavier'},
      {'description': 'X-Road Junction Chennai, Chennai, Tamil Nadu', 'place_id': 'loc_xroad'},
    ],
    'y': [
      {'description': 'YMCA Ground Nandanam, Chennai, Tamil Nadu', 'place_id': 'loc_ymca'},
      {'description': 'Yercaud Express Stop Chennai, Chennai, Tamil Nadu', 'place_id': 'loc_yercaud'},
    ],
    'z': [
      {'description': 'Zoo Road Vandalur, Chennai, Tamil Nadu', 'place_id': 'loc_zooroad'},
      {'description': 'Zero Point Chennai, Chennai, Tamil Nadu', 'place_id': 'loc_zeropoint'},
    ],
  };

  StreamSubscription<Position>? _positionSubscription;

  Future<void> _initLocationService() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint("Location services are disabled on startup.");
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        debugPrint("Location permission granted on startup.");
      }
    } catch (e) {
      debugPrint("Startup location initialization failed: $e");
    }
  }

  @override
  void initState() {
    super.initState();
    _initLocationService();
    
    _pickupFocusNode.addListener(() {
      if (_pickupFocusNode.hasFocus) {
        setState(() {
          _activeField = 'pickup';
          _suggestions = [];
        });
      }
    });
    
    _destinationFocusNode.addListener(() {
      if (_destinationFocusNode.hasFocus) {
        setState(() {
          _activeField = 'destination';
          _suggestions = [];
        });
      }
    });
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _pickupController.dispose();
    _destinationController.dispose();
    _pickupFocusNode.dispose();
    _destinationFocusNode.dispose();
    super.dispose();
  }

  void _onTextChanged(String value, String field) async {
    if (value.isEmpty) {
      setState(() => _suggestions = []);
      return;
    }
    
    // 1. Check local lookup for instant autocomplete starting letter suggestions
    final queryLetter = value.toLowerCase().trim();
    if (queryLetter.length == 1 && _localLandmarks.containsKey(queryLetter)) {
      setState(() {
        _suggestions = _localLandmarks[queryLetter]!;
      });
      return;
    }

    // 2. Query live Google Places Autocomplete API
    final results = await _locationSvc.getSuggestions(value);
    if (results.isNotEmpty) {
      setState(() => _suggestions = results);
    } else {
      // Offline/fallback suggestions search matching starting letters
      final matchedList = <Map<String, dynamic>>[];
      for (var list in _localLandmarks.values) {
        for (var item in list) {
          if (item['description']!.toLowerCase().contains(value.toLowerCase())) {
            matchedList.add(item);
          }
        }
      }
      setState(() => _suggestions = matchedList);
    }
  }

  void _selectSuggestion(Map<String, dynamic> suggestion) async {
    final description = suggestion['description'];
    final placeId = suggestion['place_id'];
    
    if (_activeField == 'pickup') {
      final coord = await _locationSvc.getPlacePosition(placeId);
      setState(() {
        _pickupController.text = description;
        _useCurrentLocation = false;
        SessionData().manualCoord = coord;
        SessionData().pickupLabel = description;
        _suggestions = [];
      });
      _cancelPositionSubscription();
      _destinationFocusNode.requestFocus();
    } else {
      final coord = await _locationSvc.getPlacePosition(placeId);
      setState(() {
        _destinationController.text = description;
        SessionData().destination = description;
        SessionData().destinationCoord = coord;
        _suggestions = [];
      });
      if (mounted) {
        FocusScope.of(context).unfocus();
      }
    }
  }

  void _cancelPositionSubscription() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
  }

  Future<void> _updateLocationFromPosition(Position pos) async {
    String address = "";
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        pos.latitude,
        pos.longitude,
      ).timeout(const Duration(seconds: 3));

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks.first;
        if (place.subLocality != null && place.subLocality!.isNotEmpty) {
          address = place.subLocality!;
        }
        if (place.locality != null && place.locality!.isNotEmpty) {
          if (address.isNotEmpty) {
            address += ", ";
          }
          address += place.locality!;
        }
      }
    } catch (e) {
      debugPrint("Geocoding failed: $e");
    }

    if (address.isEmpty) {
      address = "${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}";
    }

    if (mounted) {
      setState(() {
        _pickupController.text = address;
        SessionData().manualCoord = UserCoord(
          lat: pos.latitude,
          lng: pos.longitude,
        );
        SessionData().pickupLabel = address;
      });
    }
  }

  // Toggles GPS Current Location (no database writes)
  Future<void> _toggleCurrentLocation() async {
    print("========== CURRENT LOCATION ==========");

    if (_useCurrentLocation) {
      setState(() {
        _useCurrentLocation = false;
        _pickupController.clear();
        SessionData().manualCoord = null;
        SessionData().pickupLabel = null;
      });
      _cancelPositionSubscription();
      return;
    }

    setState(() {
      _pickupController.text = "Fetching location...";
    });

    try {
      print("STEP 1 : Checking Location Service");
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      print("Location Service = $serviceEnabled");

      if (!serviceEnabled) {
        throw Exception("Location Service OFF");
      }

      print("STEP 2 : Checking Permission");
      LocationPermission permission = await Geolocator.checkPermission();
      print("Permission = $permission");

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        print("Permission After Request = $permission");
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception("Permission Denied");
      }

      print("STEP 3 : Starting Position Stream & Fetching Last Known Position");
      
      setState(() {
        _useCurrentLocation = true;
      });

      // Try getting the last known position first for quick responsiveness
      Position? lastPos = await Geolocator.getLastKnownPosition();
      if (lastPos != null) {
        await _updateLocationFromPosition(lastPos);
      }

      // Start listening to stream updates
      _cancelPositionSubscription();
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      ).listen(
        (Position pos) {
          debugPrint("Location stream update: ${pos.latitude}, ${pos.longitude}");
          _updateLocationFromPosition(pos);
        },
        onError: (err) {
          debugPrint("Location stream error: $err");
        },
      );
    } catch (e, stack) {
      print("ERROR = $e");
      print(stack);

      setState(() {
        _pickupController.text = "Chennai Central";
        _useCurrentLocation = false;

        SessionData().manualCoord = UserCoord(
          lat: 13.0827,
          lng: 80.2707,
        );
        SessionData().pickupLabel = "Chennai Central";
      });
      _cancelPositionSubscription();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
          ),
        );
      }
    }
  }

  // Opens interactive Map Selector (no database writes)
  void _openMapSelector({bool? isPickup}) {
    final bool forPickup = isPickup ?? (_activeField == 'pickup');
    final UserCoord startCoord = forPickup
        ? (SessionData().manualCoord ?? UserCoord(lat: 13.0827, lng: 80.2707))
        : (SessionData().destinationCoord ?? UserCoord(lat: 13.0827, lng: 80.2707));

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MapSelectionPage(
          initialLocation: startCoord,
          isPickup: forPickup,
          onLocationSelected: (coord, address) {
            setState(() {
              if (forPickup) {
                _pickupController.text = address;
                _useCurrentLocation = false;
                SessionData().manualCoord = coord;
                SessionData().pickupLabel = address;
              } else {
                _destinationController.text = address;
                SessionData().destinationCoord = coord;
                SessionData().destination = address;
              }
              _suggestions = [];
            });
            if (forPickup) {
              _cancelPositionSubscription();
              _destinationFocusNode.requestFocus();
            }
          },
        ),
      ),
    );
  }

  void _handleProceed() async {
    final pickupText = _pickupController.text.trim();
    final destText = _destinationController.text.trim();

    if (destText.isEmpty) {
      _showErrorSnackBar("Please enter your destination.");
      return;
    }

    if (pickupText.isEmpty && !_useCurrentLocation) {
      _showErrorSnackBar("Please enter your pickup location.");
      return;
    }

    // Validate Pickup Location if entered manually
    if (!_useCurrentLocation && (SessionData().manualCoord == null || SessionData().pickupLabel != pickupText)) {
      final coord = await _validateAndGeocode(pickupText);
      if (coord == null) {
        _showErrorSnackBar("Couldn't find the address");
        return;
      }
      SessionData().manualCoord = coord;
      SessionData().pickupLabel = pickupText;
    }

    // Validate Destination Location
    if (SessionData().destinationCoord == null || SessionData().destination != destText) {
      final coord = await _validateAndGeocode(destText);
      if (coord == null) {
        _showErrorSnackBar("Couldn't find the address");
        return;
      }
      SessionData().destinationCoord = coord;
      SessionData().destination = destText;
    }

    SessionData().useCurrentLocation   = _useCurrentLocation;
    SessionData().requestedVehicleType = _selectedVehicle;

    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const SwipeScreen()),
      );
    }
  }

  Future<UserCoord?> _validateAndGeocode(String text) async {
    if (text.trim().isEmpty) return null;
    final input = text.trim();

    // 1. Check local landmark dictionary
    final lower = input.toLowerCase();
    for (var list in _localLandmarks.values) {
      for (var item in list) {
        if (item['description']!.toLowerCase() == lower || item['description']!.toLowerCase().contains(lower)) {
          final placeId = item['place_id']!;
          return await _locationSvc.getPlacePosition(placeId);
        }
      }
    }

    // 2. Query Google Places API
    try {
      final suggestions = await _locationSvc.getSuggestions(input);
      if (suggestions.isNotEmpty) {
        final placeId = suggestions.first['place_id'];
        final coord = await _locationSvc.getPlacePosition(placeId);
        if (coord != null) return coord;
      }
    } catch (e) {
      debugPrint("Places validation error: $e");
    }

    // 3. Query Native Geocoding
    try {
      List<Location> locations = await locationFromAddress(input);
      if (locations.isNotEmpty) {
        return UserCoord(lat: locations.first.latitude, lng: locations.first.longitude);
      }
    } catch (e) {
      debugPrint("Geocoding validation error: $e");
    }

    return null;
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.black87,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }


  Map<String, String> _splitDescription(String description) {
    int commaIndex = description.indexOf(',');
    if (commaIndex != -1) {
      return {
        'title': description.substring(0, commaIndex).trim(),
        'subtitle': description.substring(commaIndex + 1).trim(),
      };
    }
    return {'title': description, 'subtitle': ''};
  }

  // ── BUILD ─────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kWhite,
      body: SafeArea(
        child: Column(
          children: [
            _buildCustomHeader(),
            const SizedBox(height: 12),
            _buildInputsOutlineBox(),
            const SizedBox(height: 14),
            _buildActionButtonsRow(),
            const SizedBox(height: 10),
            Expanded(
              child: _suggestions.isNotEmpty
                  ? _buildSuggestionsList()
                  : _buildEmptyStateView(),
            ),
            _buildBottomArea(),
          ],
        ),
      ),
    );
  }

  // ── CUSTOM APPBAR HEADER (SIGNOUT DIRECT REDIRECT) ─────────

  Widget _buildCustomHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black, size: 20),
            onPressed: () {},
          ),
          const Text(
            'Plan your trip',
            style: TextStyle(
              color: Colors.black,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 38),
        ],
      ),
    );
  }

  // ── INPUTS BLACK OUTLINE BOX ───────────────────────────────

  Widget _buildInputsOutlineBox() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        decoration: BoxDecoration(
          color: kWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.black, width: 2.0),
        ),
        child: Row(
          children: [
            Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: kWhite,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.black, width: 2.5),
                  ),
                ),
                Container(
                  width: 2.0,
                  height: 38,
                  color: Colors.black,
                ),
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    shape: BoxShape.rectangle,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                children: [
                  TextField(
                    controller: _pickupController,
                    focusNode: _pickupFocusNode,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (val) {
                      if (val.isNotEmpty) {
                        setState(() {
                          _pickupController.text = val;
                          _useCurrentLocation = false;
                          _suggestions = [];
                        });
                        _cancelPositionSubscription();
                        SessionData().manualCoord = UserCoord(lat: 13.0827, lng: 80.2707); // Default to Chennai Central coordinates
                      }
                      _destinationFocusNode.requestFocus();
                    },
                    onChanged: (val) {
                      setState(() {
                        _useCurrentLocation = false;
                      });
                      _cancelPositionSubscription();
                      _onTextChanged(val, 'pickup');
                    },
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Enter pick-up location',
                      hintStyle: const TextStyle(
                        color: kTextGrey,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      suffixIcon: _pickupController.text.isNotEmpty && _activeField == 'pickup'
                          ? IconButton(
                              icon: const Icon(Icons.cancel_rounded, color: kTextGrey, size: 18),
                              onPressed: () {
                                _pickupController.clear();
                                _cancelPositionSubscription();
                                setState(() {
                                  _useCurrentLocation = false;
                                  _suggestions = [];
                                });
                              },
                            )
                          : null,
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFE5E5E5), thickness: 1),
                  TextField(
                    controller: _destinationController,
                    focusNode: _destinationFocusNode,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (val) {
                      if (val.isNotEmpty) {
                        setState(() {
                          _destinationController.text = val;
                          _suggestions = [];
                        });
                      }
                      FocusScope.of(context).unfocus();
                    },
                    onChanged: (val) {
                      _onTextChanged(val, 'destination');
                    },
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Where to?',
                      hintStyle: const TextStyle(
                        color: kTextGrey,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      suffixIcon: _destinationController.text.isNotEmpty && _activeField == 'destination'
                          ? IconButton(
                              icon: const Icon(Icons.cancel_rounded, color: kTextGrey, size: 18),
                              onPressed: () {
                                _destinationController.clear();
                                setState(() {
                                  _suggestions = [];
                                });
                              },
                            )
                          : null,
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

  // ── ACTION BUTTONS ROW ─────────────────────────────────────

  Widget _buildActionButtonsRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: _toggleCurrentLocation,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: _useCurrentLocation ? kGreen : const Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.my_location_rounded,
                      color: _useCurrentLocation ? kWhite : Colors.black,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Current location',
                      style: TextStyle(
                        color: _useCurrentLocation ? kWhite : Colors.black,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: _openMapSelector,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.map_rounded, color: Colors.black, size: 16),
                    SizedBox(width: 8),
                    Text(
                      'Set location on map',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── SUGGESTIONS LIST ──────────────────────────────────────

  Widget _buildSuggestionsList() {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      itemCount: _suggestions.length,
      separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF0F0F0)),
      itemBuilder: (ctx, i) {
        final sugg = _suggestions[i];
        final parts = _splitDescription(sugg['description']);
        return InkWell(
          onTap: () => _selectSuggestion(sugg),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF5F5F5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.location_on_rounded, color: Colors.black, size: 18),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        parts['title']!,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        parts['subtitle']!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: kTextGrey,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyStateView() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 40),
        child: Text(
          'Start typing to search for pickup and destination addresses.',
          textAlign: TextAlign.center,
          style: TextStyle(color: kTextGrey, fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }

  // ── BOTTOM VEHICLE SELECTOR & CTA AREA ────────────────────

  Widget _buildBottomArea() {
    return Container(
      decoration: const BoxDecoration(
        color: kWhite,
        border: Border(top: BorderSide(color: Color(0xFFEEEEEE), width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Select Ride Type',
              style: TextStyle(
                color: Colors.black,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.1,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _buildVehicleSelectorRow(),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _handleProceed,
              style: ElevatedButton.styleFrom(
                backgroundColor: kGreen,
                foregroundColor: kWhite,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Search for Travel Buddies',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 0.2),
                  ),
                  SizedBox(width: 8),
                  Icon(Icons.arrow_forward_rounded, size: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVehicleSelectorRow() {
    const vehicles = [
      {'type': 'Bike', 'icon': Icons.two_wheeler_rounded,      'desc': 'Bike · 1 occupant'},
      {'type': 'Auto', 'icon': Icons.local_taxi_rounded,       'desc': 'Auto · 3 occupants'},
      {'type': 'Car',  'icon': Icons.directions_car_rounded,  'desc': 'Car · 4 occupants'},
    ];

    return Row(
      children: vehicles.map((v) {
        final isSelected = _selectedVehicle == v['type'];
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _selectedVehicle = v['type'] as String),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: isSelected ? kGreen : const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? kGreen : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    v['icon'] as IconData,
                    color: isSelected ? kWhite : Colors.black,
                    size: 22,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    v['type'] as String,
                    style: TextStyle(
                      color: isSelected ? kWhite : Colors.black,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    v['desc'] as String,
                    style: TextStyle(
                      color: isSelected ? kWhite.withValues(alpha: 0.7) : kTextGrey,
                      fontSize: 9,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ── INTERACTIVE GOOGLE MAP SELECTION PAGE (MATCHES REFERENCE DESIGN) ──

class MapSelectionPage extends StatefulWidget {
  final UserCoord initialLocation;
  final bool isPickup;
  final Function(UserCoord coord, String address) onLocationSelected;

  const MapSelectionPage({
    super.key,
    required this.initialLocation,
    this.isPickup = true,
    required this.onLocationSelected,
  });

  @override
  State<MapSelectionPage> createState() => _MapSelectionPageState();
}

class _MapSelectionPageState extends State<MapSelectionPage> {
  GoogleMapController? _mapController;
  late LatLng _currentCenter;
  bool _isLocating = false;
  String _currentAddress = "";

  @override
  void initState() {
    super.initState();
    _currentCenter = LatLng(widget.initialLocation.lat, widget.initialLocation.lng);
    _initCurrentLocation();
  }

  Future<void> _initCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      Position? pos = await Geolocator.getLastKnownPosition();
      pos ??= await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      ).timeout(const Duration(seconds: 3));

      final newCenter = LatLng(pos.latitude, pos.longitude);
      _currentCenter = newCenter;
      _mapController?.animateCamera(CameraUpdate.newLatLngZoom(newCenter, 16.5));
    } catch (e) {
      debugPrint("Could not fetch current position for map: $e");
    } finally {
      await _reverseGeocode(_currentCenter);
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _reverseGeocode(LatLng target) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
        target.latitude,
        target.longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks.first;
        String address = "";

        if (place.street != null && place.street!.isNotEmpty && !place.street!.contains('+')) {
          address = place.street!;
        }
        if (place.subLocality != null && place.subLocality!.isNotEmpty) {
          if (address.isNotEmpty) address += ", ";
          address += place.subLocality!;
        }
        if (place.locality != null && place.locality!.isNotEmpty) {
          if (address.isNotEmpty) address += ", ";
          address += place.locality!;
        }

        if (mounted) {
          setState(() {
            _currentAddress = address.isNotEmpty ? address : "${target.latitude.toStringAsFixed(4)}, ${target.longitude.toStringAsFixed(4)}";
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _currentAddress = "${target.latitude.toStringAsFixed(4)}, ${target.longitude.toStringAsFixed(4)}";
        });
      }
    }
  }

  void _openSearchOverlay() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _MapSearchModal(
        isPickup: widget.isPickup,
        onPlaceSelected: (coord, address) {
          final target = LatLng(coord.lat, coord.lng);
          setState(() {
            _currentCenter = target;
            _currentAddress = address;
          });
          _mapController?.animateCamera(CameraUpdate.newLatLngZoom(target, 17.0));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const double bottomSheetHeight = 220.0;

    return Scaffold(
      body: Stack(
        children: [
          // Real Fullscreen Google Map with bottom padding for viewport centering
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _currentCenter,
              zoom: 16.5,
            ),
            minMaxZoomPreference: const MinMaxZoomPreference(3.0, 20.0),
            padding: const EdgeInsets.only(bottom: bottomSheetHeight),
            mapType: MapType.normal,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            zoomGesturesEnabled: true,
            scrollGesturesEnabled: true,
            rotateGesturesEnabled: true,
            tiltGesturesEnabled: true,
            compassEnabled: false,
            onMapCreated: (controller) {
              _mapController = controller;
            },
            onCameraMove: (position) {
              _currentCenter = position.target;
            },
            onCameraIdle: () {
              _reverseGeocode(_currentCenter);
            },
          ),

          // 📍 Center Pin Overlay (Calibrated precisely to focal center)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: bottomSheetHeight + 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: const BoxDecoration(
                      color: Colors.black,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 3.5,
                    height: 20,
                    color: Colors.black,
                  ),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Colors.black,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Top-Left Circular Back Button
          Positioned(
            top: 14 + MediaQuery.of(context).padding.top,
            left: 16,
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 4,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.pop(context),
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.arrow_back, color: Colors.black, size: 22),
                ),
              ),
            ),
          ),

          // Top-Right Floating Zoom In, Zoom Out & GPS My Location Buttons
          Positioned(
            top: 14 + MediaQuery.of(context).padding.top,
            right: 16,
            child: Column(
              children: [
                Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  elevation: 4,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _mapController?.animateCamera(CameraUpdate.zoomIn()),
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Icon(Icons.add_rounded, color: Colors.black, size: 22),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  elevation: 4,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _mapController?.animateCamera(CameraUpdate.zoomOut()),
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Icon(Icons.remove_rounded, color: Colors.black, size: 22),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  elevation: 4,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _initCurrentLocation,
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Icon(Icons.my_location_rounded, color: Colors.black, size: 22),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom Sheet Card (Exact match to reference design)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 20,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0E0E0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  Text(
                    widget.isPickup ? 'Set your pick-up location' : 'Set your destination',
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Drag the map to move the pin',
                    style: TextStyle(
                      color: Color(0xFF6E6E6E),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Search Bar Pill Box
                  GestureDetector(
                    onTap: _openSearchOverlay,
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEEEEE),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              color: Colors.black,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              _isLocating
                                  ? 'Locating address...'
                                  : (_currentAddress.isNotEmpty ? _currentAddress : 'Search'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _currentAddress.isNotEmpty ? Colors.black87 : const Color(0xFF757575),
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(Icons.search, color: Colors.black, size: 20),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Search / Confirm Black Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _isLocating
                          ? null
                          : () {
                              widget.onLocationSelected(
                                UserCoord(lat: _currentCenter.latitude, lng: _currentCenter.longitude),
                                _currentAddress,
                              );
                              Navigator.pop(context);
                            },
                      child: Text(
                        widget.isPickup ? 'Confirm pick-up location' : 'Confirm destination',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── IN-MAP PLACES AUTOCOMPLETE SEARCH MODAL ──────────────────

class _MapSearchModal extends StatefulWidget {
  final bool isPickup;
  final Function(UserCoord coord, String address) onPlaceSelected;

  const _MapSearchModal({
    required this.isPickup,
    required this.onPlaceSelected,
  });

  @override
  State<_MapSearchModal> createState() => _MapSearchModalState();
}

class _MapSearchModalState extends State<_MapSearchModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _predictions = [];
  final LocationService _locationSvc = LocationService();
  bool _searching = false;

  void _onSearchChanged(String input) async {
    if (input.trim().isEmpty) {
      setState(() => _predictions = []);
      return;
    }
    setState(() => _searching = true);
    final results = await _locationSvc.getSuggestions(input);
    if (mounted) {
      setState(() {
        _predictions = results;
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: 16,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        children: [
          Container(
            width: 38,
            height: 4,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFE0E0E0),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          TextField(
            controller: _searchCtrl,
            autofocus: true,
            onChanged: _onSearchChanged,
            style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.black),
            decoration: InputDecoration(
              hintText: widget.isPickup ? 'Search pick-up location...' : 'Search destination...',
              prefixIcon: const Icon(Icons.search, color: Colors.black),
              filled: true,
              fillColor: const Color(0xFFF3F3F3),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_searching)
            const Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: Colors.black),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: _predictions.length,
                separatorBuilder: (ctx, i) => const Divider(height: 1, color: Color(0xFFF0F0F0)),
                itemBuilder: (ctx, i) {
                  final item = _predictions[i];
                  return ListTile(
                    leading: const Icon(Icons.location_on_rounded, color: Colors.black),
                    title: Text(
                      item['description'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    onTap: () async {
                      final String placeId = (item['place_id'] ?? '').toString();
                      final double? lat = item['lat'];
                      final double? lng = item['lng'];
                      final nav = Navigator.of(context);

                      UserCoord? coord;
                      if (lat != null && lng != null) {
                        coord = UserCoord(lat: lat, lng: lng);
                      } else {
                        coord = await _locationSvc.getPlacePosition(placeId);
                      }

                      if (coord != null && mounted) {
                        widget.onPlaceSelected(coord, (item['description'] ?? '').toString());
                        nav.pop();
                      }
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}