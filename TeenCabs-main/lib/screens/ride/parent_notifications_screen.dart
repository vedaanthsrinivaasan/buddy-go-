import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'ride_simulator_screen.dart';

const Color kGreen = Color(0xFF024425);
const Color kWhite = Color(0xFFFFFFFF);
const Color kLightGrey = Color(0xFFF5F5F5);
const Color kTextGrey = Color(0xFF8A8A8A);
const Color kLightGreen = Color(0xFFE8F5E9);
const Color kGold = Color(0xFFD4A843);

class ParentNotificationsScreen extends StatelessWidget {
  final String parentId;

  const ParentNotificationsScreen({
    super.key,
    required this.parentId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kWhite,
      appBar: AppBar(
        backgroundColor: kWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Parent Dashboard',
          style: TextStyle(
            color: kGreen,
            fontSize: 20,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Ride Simulator',
            icon: const Icon(Icons.tune_rounded, color: kGreen),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => RideSimulatorScreen(
                    currentUserId: parentId,
                    role: 'parent',
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Safety Alerts',
                    style: TextStyle(
                      color: kGreen,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Real-time ride milestone updates for linked teens.',
                    style: TextStyle(
                      color: kGreen.withValues(alpha: 0.7),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('parent_notifications')
                    .where(Filter.or(
                      Filter('parentId', isEqualTo: parentId),
                      Filter('teenId', isEqualTo: parentId),
                    ))
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(color: kGreen),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Error loading alerts: ${snapshot.error}',
                          style: const TextStyle(color: kTextGrey),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  final rawDocs = snapshot.data?.docs ?? [];
                  final docs = List<QueryDocumentSnapshot>.from(rawDocs)
                    ..sort((a, b) {
                      final aTime = (a.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
                      final bTime = (b.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
                      if (aTime == null && bTime == null) return 0;
                      if (aTime == null) return 1;
                      if (bTime == null) return -1;
                      return bTime.compareTo(aTime);
                    });

                  if (docs.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: kLightGrey,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.notifications_none_rounded,
                              color: kTextGrey,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'No safety alerts yet',
                            style: TextStyle(
                              color: kGreen,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 40),
                            child: Text(
                              'Milestone notifications will appear here when a ride starts.',
                              style: TextStyle(color: kTextGrey, fontSize: 13),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final data = doc.data() as Map<String, dynamic>;
                      return _NotificationCard(
                        docId: doc.id,
                        data: data,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;

  const _NotificationCard({
    required this.docId,
    required this.data,
  });

  Color getCardBgColor(bool read) {
    return read ? kWhite : kWhite;
  }

  void _markAsRead() {
    if (data['readStatus'] != true) {
      FirebaseFirestore.instance
          .collection('parent_notifications')
          .doc(docId)
          .update({
        'readStatus': true,
        'readAt': FieldValue.serverTimestamp(),
      }).catchError((e) {
        debugPrint('Error marking notification as read: $e');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final String type = data['type'] ?? '';
    final String title = data['title'] ?? 'Ride Update';
    final String message = data['message'] ?? '';
    final bool read = data['readStatus'] ?? false;
    final Timestamp? createdAt = data['createdAt'] as Timestamp?;
    
    final buddy = data['buddySnapshot'] as Map<String, dynamic>?;
    final ride = data['rideSnapshot'] as Map<String, dynamic>?;

    String timeStr = 'Just now';
    if (createdAt != null) {
      final difference = DateTime.now().difference(createdAt.toDate());
      if (difference.inMinutes < 1) {
        timeStr = 'Just now';
      } else if (difference.inMinutes < 60) {
        timeStr = '${difference.inMinutes}m ago';
      } else if (difference.inHours < 24) {
        timeStr = '${difference.inHours}h ago';
      } else {
        timeStr = '${difference.inDays}d ago';
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: getCardBgColor(read),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: read ? kLightGrey : kGreen.withValues(alpha: 0.15),
          width: read ? 1.0 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: read ? Colors.black.withValues(alpha: 0.02) : kGreen.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left-edge accent bar
              Container(
                width: 6,
                color: read ? kTextGrey.withValues(alpha: 0.4) : kGreen,
              ),
              Expanded(
                child: InkWell(
                  onTap: _markAsRead,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                _SafetyIcon(type: type, active: !read),
                                const SizedBox(width: 8),
                                Text(
                                  title,
                                  style: TextStyle(
                                    color: read ? kTextGrey : kGreen,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              timeStr,
                              style: const TextStyle(
                                color: kTextGrey,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          message,
                          style: TextStyle(
                            color: read ? kTextGrey.withValues(alpha: 0.8) : const Color(0xFF1D211D),
                            fontSize: 13,
                            height: 1.45,
                            fontWeight: read ? FontWeight.w400 : FontWeight.w500,
                          ),
                        ),
                        if (type == 'ride_booked' && buddy != null && ride != null) ...[
                          const SizedBox(height: 14),
                          const Divider(height: 1, color: kLightGrey),
                          const SizedBox(height: 12),
                          _buildBuddyDetailsRow(buddy),
                          const SizedBox(height: 12),
                          _buildRouteDetailsRow(ride),
                        ],
                        if (type == 'buddy_picked_up' && buddy != null) ...[
                          const SizedBox(height: 12),
                          const Divider(height: 1, color: kLightGrey),
                          const SizedBox(height: 10),
                          _buildBuddyContactRow(buddy),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBuddyDetailsRow(Map<String, dynamic> buddy) {
    final String name = buddy['name'] ?? 'Buddy';
    final int age = (buddy['age'] as num? ?? 25).toInt();
    final double rating = (buddy['rating'] as num? ?? 4.8).toDouble();
    final int completedRides = (buddy['completedRides'] as num? ?? 0).toInt();
    final String occupation = buddy['occupation'] ?? '';
    final bool verified = buddy['verifiedSafetyRecord'] ?? false;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: kGreen.withValues(alpha: 0.08),
            shape: BoxShape.circle,
          ),
          child: const Center(
            child: Icon(Icons.person_rounded, color: kGreen, size: 22),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '$name, $age',
                    style: const TextStyle(
                      color: kGreen,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (verified) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.verified_user_rounded,
                      color: kGreen,
                      size: 14,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                occupation,
                style: const TextStyle(color: kTextGrey, fontSize: 11),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.star_rounded, color: kGold, size: 13),
                  const SizedBox(width: 2),
                  Text(
                    rating.toStringAsFixed(1),
                    style: const TextStyle(
                      color: kGreen,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$completedRides completed rides',
                    style: const TextStyle(color: kTextGrey, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRouteDetailsRow(Map<String, dynamic> ride) {
    final String pickup = ride['pickupLabel'] ?? 'Pickup';
    final String dest = ride['destinationLabel'] ?? 'Destination';

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: kLightGrey.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: kGreen,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  pickup,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          Container(
            margin: const EdgeInsets.only(left: 3),
            height: 12,
            width: 1.5,
            color: kTextGrey.withValues(alpha: 0.4),
            alignment: Alignment.centerLeft,
          ),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: kGold,
                  shape: BoxShape.rectangle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  dest,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBuddyContactRow(Map<String, dynamic> buddy) {
    final String name = buddy['name'] ?? 'Buddy';
    final String phone = buddy['phone'] ?? '';

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Icon(Icons.phone_iphone_rounded, color: kTextGrey, size: 14),
            const SizedBox(width: 6),
            Text(
              'Buddy contact: $phone',
              style: const TextStyle(
                color: kTextGrey,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: kGreen,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.call_rounded, color: kWhite, size: 12),
              const SizedBox(width: 4),
              Text(
                'Call $name',
                style: const TextStyle(
                  color: kWhite,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── CUSTOM INLINE DRAWN SAFETY ICONS (REPLACES EMOJIS) ─────────
class _SafetyIcon extends StatelessWidget {
  final String type;
  final bool active;

  const _SafetyIcon({
    required this.type,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    IconData iconData;
    Color iconColor;
    Color bgColor;

    switch (type) {
      case 'ride_booked':
        iconData = Icons.bookmark_added_rounded;
        iconColor = active ? kGreen : kTextGrey;
        bgColor = active ? kGreen.withValues(alpha: 0.08) : kLightGrey;
        break;
      case 'buddy_picked_up':
        iconData = Icons.hail_rounded;
        iconColor = active ? kGreen : kTextGrey;
        bgColor = active ? kGreen.withValues(alpha: 0.08) : kLightGrey;
        break;
      case 'ride_halfway':
        iconData = Icons.trending_flat_rounded;
        iconColor = active ? kGold : kTextGrey;
        bgColor = active ? kGold.withValues(alpha: 0.08) : kLightGrey;
        break;
      case 'ride_completed':
        iconData = Icons.verified_user_rounded;
        iconColor = active ? const Color(0xFF2E7D32) : kTextGrey;
        bgColor = active ? const Color(0xFFE8F5E9) : kLightGrey;
        break;
      case 'ride_cancelled':
        iconData = Icons.cancel_rounded;
        iconColor = active ? const Color(0xFFC62828) : kTextGrey;
        bgColor = active ? const Color(0xFFFFEBEE) : kLightGrey;
        break;
      default:
        iconData = Icons.notifications_rounded;
        iconColor = active ? kGreen : kTextGrey;
        bgColor = active ? kGreen.withValues(alpha: 0.08) : kLightGrey;
    }

    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: bgColor,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Icon(
          iconData,
          color: iconColor,
          size: 18,
        ),
      ),
    );
  }
}
