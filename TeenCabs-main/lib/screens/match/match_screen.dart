import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../services/matching_service.dart';
import '../../services/session_data.dart';
import '../ride/ride_tracking_screen.dart';

class MatchScreen extends StatelessWidget {
  final List<BuddyMatch> matches;

  const MatchScreen({
    super.key,
    required this.matches,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F7), // Soft light grey/green background as in screenshot
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Header(),
            Expanded(child: _Body(matches: matches)),
          ],
        ),
      ),
    );
  }
}

// ── HEADER ────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF024425).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFF024425),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'VIBE MATCHING LIVE',
                      style: TextStyle(
                        color: Color(0xFF024425),
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Meet Your Matches',
            style: TextStyle(
              color: Color(0xFF024425), // Signature Green header text
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'We analyzed your interests to find your perfect travel buddy.',
            style: TextStyle(color: Colors.black54, fontSize: 13, height: 1.45),
          ),
        ],
      ),
    );
  }
}

// ── BODY ──────────────────────────────────────────────────

class _Body extends StatelessWidget {
  final List<BuddyMatch> matches;
  const _Body({required this.matches});

  @override
  Widget build(BuildContext context) {
    if (matches.isEmpty) {
      return const Center(
        child: Text(
          'No buddies available right now.',
          style: TextStyle(color: Colors.black45, fontSize: 14),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      itemCount: matches.length,
      itemBuilder: (context, index) => _BuddyCard(
        match: matches[index],
        rank: index + 1,
        matches: matches,
      ),
    );
  }
}

// ── BUDDY CARD ────────────────────────────────────────────

class _BuddyCard extends StatefulWidget {
  final BuddyMatch match;
  final int rank;
  final List<BuddyMatch> matches;

  const _BuddyCard({
    required this.match,
    required this.rank,
    required this.matches,
  });

  @override
  State<_BuddyCard> createState() => _BuddyCardState();
}

class _BuddyCardState extends State<_BuddyCard> {
  String _getAvatarUrl(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('arjun')) return 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=300';
    if (lower.contains('preethi')) return 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=300';
    if (lower.contains('karthik')) return 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=300';
    if (lower.contains('divya')) return 'https://images.unsplash.com/photo-1544005313-94ddf0286df2?w=300';
    if (lower.contains('suresh')) return 'https://images.unsplash.com/photo-1522075469751-3a6694fb2f61?w=300';
    if (lower.contains('rahul')) return 'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=300';
    if (lower.contains('ananya')) return 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=300';
    if (lower.contains('meera')) return 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=300';

    final femalePics = [
      'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=300',
      'https://images.unsplash.com/photo-1488426862026-3ee34a7d66df?w=300',
      'https://images.unsplash.com/photo-1524504388940-b1c1722653e1?w=300',
      'https://images.unsplash.com/photo-1508214751196-bcfd4ca60f91?w=300',
    ];
    final malePics = [
      'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?w=300',
      'https://images.unsplash.com/photo-1492562080023-ab3db95bfbce?w=300',
      'https://images.unsplash.com/photo-1489980508314-941910ded1f4?w=300',
      'https://images.unsplash.com/photo-1519085360753-af0119f7cbe7?w=300',
    ];

    final isFemale = lower.contains('priya') || lower.contains('ananya') || lower.contains('meera') || lower.contains('preethi') || lower.contains('divya') || lower.contains('female');
    final list = isFemale ? femalePics : malePics;
    return list[name.hashCode.abs() % list.length];
  }

  String _getVibeSlang(int score) {
    if (score >= 85) return 'Twin Flame Status';
    if (score >= 70) return 'Main Character Energy';
    if (score >= 50) return 'Chill Connection';
    return 'Mystery Box';
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.match;
    final slang = _getVibeSlang(m.compatibilityScore);
    final isFirst = widget.rank == 1;

    // Filter connections into word tags
    final sharedTags = m.cardMatches
        .where((cm) {
          final t = cm.teenCard.toLowerCase().replaceAll(RegExp(r'[^\w\s]'), '').trim();
          final b = cm.buddyCard.toLowerCase().replaceAll(RegExp(r'[^\w\s]'), '').trim();
          return t == b;
        })
        .map((cm) => cm.buddyCard)
        .toList();

    final buddyUniqueTags = m.cardMatches.map((cm) => cm.buddyCard).take(5).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: Colors.white, // White Card Background
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isFirst ? const Color(0xFF024425).withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.05),
          width: isFirst ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── PHOTO WITH OVERLAYS (Compatibility pill and Rating pill) ──
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                child: SizedBox(
                  height: 240,
                  width: double.infinity,
                  child: Image.network(
                    _getAvatarUrl(m.buddyName),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              // Floating Slang & Compatibility Pill (Top Left)
              Positioned(
                top: 16,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF024425),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${m.compatibilityScore}% Compatibility',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 12,
                        color: Colors.white30,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      Text(
                        slang,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Floating Rating Pill (Top Right)
              Positioned(
                top: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF024425).withValues(alpha: 0.15), width: 1.5),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        m.ratingAverage.toStringAsFixed(1),
                        style: const TextStyle(
                          color: Color(0xFF024425),
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Text(
                        'Rating',
                        style: TextStyle(
                          color: Colors.black54,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // ── BUDDY DETAILS (Below Photo) ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${m.buddyName}, ${m.age}',
                      style: const TextStyle(
                        color: Color(0xFF024425), // Green name text
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (isFirst) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF024425),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'GOAT Match',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  m.profession,
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          // ── METRIC TILES ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                _buildMetricTile(Icons.location_on_rounded, 'Distance', '${m.distanceKm.toStringAsFixed(1)} km away'),
                const SizedBox(width: 12),
                _buildMetricTile(Icons.access_time_filled_rounded, 'Pickup ETA', '${m.etaMinutes} mins'),
              ],
            ),
          ),

          // ── VIBE HIGHLIGHTS ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Section 1: Shared Vibes
                if (sharedTags.isNotEmpty) ...[
                  const Text(
                    'SHARED VIBES',
                    style: TextStyle(
                      color: Color(0xFF024425),
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: sharedTags.map((tag) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF024425).withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          color: Color(0xFF024425),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )).toList(),
                  ),
                  const SizedBox(height: 16),
                ],

                // Section 2: Buddy Focus
                if (buddyUniqueTags.isNotEmpty) ...[
                  const Text(
                    'BUDDY FOCUS',
                    style: TextStyle(
                      color: Color(0xFF024425),
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: buddyUniqueTags.map((tag) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF024425).withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          color: Color(0xFF024425),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )).toList(),
                  ),
                ],
              ],
            ),
          ),

          // ── ACTION BUTTON (Hop In!) ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF024425), // Solid green button
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Lock In Ride with ${m.buddyName}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.2,
                  ),
                ),
                onPressed: () async {
                  try {
                    final currentTeenId = FirebaseAuth.instance.currentUser?.uid ?? 'mock_teen_user';
                    final pickup = SessionData().pickupLabel ?? 'Loyola College, Chennai';
                    final destination = SessionData().destination ?? 'Marina Beach, Chennai';
                    final pickupLoc = SessionData().manualCoord ?? UserCoord(lat: 13.0623, lng: 80.2341);
                    final destLoc = SessionData().destinationCoord ?? UserCoord(lat: 13.0500, lng: 80.2825);

                    // Create ride in Firestore
                    await FirebaseFirestore.instance.collection('rides').add({
                      'teenId': currentTeenId,
                      'parentId': 'mock_parent_user', // linked parent
                      'buddyId': m.buddyId,
                      'status': 'booked',
                      'pickupLabel': pickup,
                      'destinationLabel': destination,
                      'pickupLocation': GeoPoint(pickupLoc.lat, pickupLoc.lng),
                      'destinationLocation': GeoPoint(destLoc.lat, destLoc.lng),
                      'driverLocation': GeoPoint(pickupLoc.lat, pickupLoc.lng),
                      'statusUpdatedAt': FieldValue.serverTimestamp(),
                    });

                    // Match screen transition completed

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Connecting to your Vibe Buddy...'),
                          backgroundColor: Color(0xFF024425),
                        ),
                      );
                      
                      // Navigate to Uber-style tracking screen
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (context) => RideTrackingScreen(
                            selectedBuddy: m,
                            remainingMatches: widget.matches.where((b) => b.buddyId != m.buddyId).toList(),
                            pickupCoord: pickupLoc,
                            destCoord: destLoc,
                            pickupLabel: pickup,
                            destLabel: destination,
                            currentUserId: currentTeenId,
                          ),
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Failed to book ride: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile(IconData icon, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.black12),
        ),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF024425), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      color: Color(0xFF024425),
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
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
}