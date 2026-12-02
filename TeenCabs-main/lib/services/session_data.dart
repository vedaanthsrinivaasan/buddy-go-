class UserCoord {
  final double lat;
  final double lng;
  UserCoord({required this.lat, required this.lng});
}

class SessionData {
  static final SessionData _instance = SessionData._internal();
  factory SessionData() => _instance;
  SessionData._internal();

  // User Preferences (Set in PreSwipeScreen)
  bool useCurrentLocation = true;
  UserCoord? manualCoord; // pickup coordinates
  String? pickupLabel;
  String? requestedVehicleType;
  String? destination; // destination label
  UserCoord? destinationCoord; // destination coordinates

  // Results (Set in MatchLoader)
  List<String> filteredBuddyIds = [];

  void clear() {
    useCurrentLocation = true;
    manualCoord = null;
    pickupLabel = null;
    requestedVehicleType = null;
    destination = null;
    destinationCoord = null;
    filteredBuddyIds = [];
  }
}