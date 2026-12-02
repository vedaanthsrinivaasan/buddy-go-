import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'session_data.dart';

class LocationService {
  final String apiKey = "AIzaSyBSu9ssttuSi1ABDqXZkj7pB_9oAxd24i8";

  Future<List<Map<String, dynamic>>> getSuggestions(String input) async {
    if (input.trim().isEmpty) return [];

    // 1. Google Places API Autocomplete Request
    final url = "https://maps.googleapis.com/maps/api/place/autocomplete/json?input=${Uri.encodeComponent(input)}&key=$apiKey";
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK' && data['predictions'] != null) {
          List predictions = data['predictions'];
          if (predictions.isNotEmpty) {
            return predictions.map((p) => {
              'description': p['description'].toString(),
              'place_id': p['place_id'].toString(),
            }).toList();
          }
        }
      }
    } catch (e) {
      debugPrint("Places API autocomplete error: $e");
    }

    // 2. Fallback to Geocoding package for specific streets/locations
    try {
      List<Location> locations = await locationFromAddress(input);
      if (locations.isNotEmpty) {
        return locations.map((loc) {
          final latLngStr = "${loc.latitude},${loc.longitude}";
          return {
            'description': input,
            'place_id': 'geo_$latLngStr',
            'lat': loc.latitude,
            'lng': loc.longitude,
          };
        }).toList();
      }
    } catch (e) {
      debugPrint("Geocoding fallback error: $e");
    }

    return [];
  }

  Future<UserCoord?> getPlacePosition(String placeId, {double? fallbackLat, double? fallbackLng}) async {
    if (placeId.startsWith('geo_')) {
      final parts = placeId.replaceFirst('geo_', '').split(',');
      if (parts.length == 2) {
        final double? lat = double.tryParse(parts[0]);
        final double? lng = double.tryParse(parts[1]);
        if (lat != null && lng != null) {
          return UserCoord(lat: lat, lng: lng);
        }
      }
    }

    if (fallbackLat != null && fallbackLng != null) {
      return UserCoord(lat: fallbackLat, lng: fallbackLng);
    }

    if (placeId.startsWith('loc_')) {
      final double latOffset = ((placeId.hashCode.abs() % 100) / 1000.0) - 0.05;
      final double lngOffset = ((placeId.hashCode.abs() % 100) / 1000.0) - 0.05;
      return UserCoord(lat: 13.0827 + latOffset, lng: 80.2707 + lngOffset);
    }

    final url = "https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&fields=geometry&key=$apiKey";
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['result'] != null &&
            data['result']['geometry'] != null &&
            data['result']['geometry']['location'] != null) {
          final location = data['result']['geometry']['location'];
          return UserCoord(lat: location['lat'].toDouble(), lng: location['lng'].toDouble());
        }
      }
    } catch (e) {
      debugPrint("Error getting place position: $e");
    }
    return null;
  }
}