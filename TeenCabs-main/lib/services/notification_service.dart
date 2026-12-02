import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../main.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal() {
    _initFuture = _doInitialize();
  }

  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  
  StreamSubscription<QuerySnapshot>? _parentSubscription;
  StreamSubscription<QuerySnapshot>? _teenSubscription;
  final Set<String> _processedNotificationIds = {};
  DateTime _listenerStartTime = DateTime.now();
  late Future<void> _initFuture;

  Future<void> initialize() => _initFuture;

  Future<void> _doInitialize() async {
    try {
      // 1. Android Initialization Settings
      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      // 2. iOS Initialization Settings
      const DarwinInitializationSettings initializationSettingsDarwin =
          DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      // 3. Combine Settings
      const InitializationSettings initializationSettings = InitializationSettings(
        android: initializationSettingsAndroid,
        iOS: initializationSettingsDarwin,
      );

      // 4. Initialize Plugin
      await _localNotifications.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: (NotificationResponse details) {
          debugPrint("Notification clicked: ${details.payload}");
        },
      );

      // Create default Android Notification Channel
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'teencabs_safety_alerts', // id
        'TeenCabs Safety Alerts', // name
        description: 'Real-time ride milestone safety notifications for parents and users.',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        showBadge: true,
      );

      final androidImplementation = _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        await androidImplementation.createNotificationChannel(channel);
      }
    } catch (e) {
      debugPrint("Error in NotificationService._doInitialize: $e");
    }
  }

  Future<void> requestPermissions() async {
    try {
      // 1. Request Android 13+ Notification permission
      final androidImplementation = _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        await androidImplementation.requestNotificationsPermission();
      }

      // 2. Request iOS/macOS Notification permission
      final iosImplementation = _localNotifications
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (iosImplementation != null) {
        await iosImplementation.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
      }
    } catch (e) {
      debugPrint("Error in NotificationService.requestPermissions: $e");
    }
  }

  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    // Await initialization to be absolutely sure plugin is ready
    await _initFuture;

    // Display a beautiful in-app floating banner styled like a notification as a reliable fail-safe
    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF024425),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    final BigTextStyleInformation bigTextStyle = BigTextStyleInformation(
      body,
      contentTitle: title,
      summaryText: 'Vibe Ride Details',
    );

    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'teencabs_safety_alerts',
      'TeenCabs Safety Alerts',
      channelDescription: 'Real-time ride milestone safety notifications for parents and users.',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'ticker',
      styleInformation: bigTextStyle,
      playSound: true,
      enableVibration: true,
    );

    const DarwinNotificationDetails darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'default',
    );

    final NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );

    try {
      await _localNotifications.show(
        id,
        title,
        body,
        platformDetails,
        payload: payload,
      );
    } catch (e) {
      debugPrint("Failed to show local OS notification: $e");
    }
  }

  /// Start listening to Firestore notifications for the logged-in parent/user
  void startListening(String userId) {
    // Cancel any existing subscription
    stopListening();
    
    // Track when this listener session started to discard past history
    _listenerStartTime = DateTime.now();

    debugPrint("NotificationService: Starting real-time Firestore listener for $userId at $_listenerStartTime");

    // Use separate listeners to bypass Firestore complex composite index requirement entirely
    _parentSubscription = _db
        .collection('parent_notifications')
        .where('parentId', isEqualTo: userId)
        .snapshots()
        .listen((snapshot) {
      _processSnapshot(snapshot);
    }, onError: (e) {
      debugPrint("NotificationService: Parent stream listener error: $e");
    });

    _teenSubscription = _db
        .collection('parent_notifications')
        .where('teenId', isEqualTo: userId)
        .snapshots()
        .listen((snapshot) {
      _processSnapshot(snapshot);
    }, onError: (e) {
      debugPrint("NotificationService: Teen stream listener error: $e");
    });
  }

  /// Stop listening to Firestore updates
  void stopListening() {
    _parentSubscription?.cancel();
    _parentSubscription = null;
    _teenSubscription?.cancel();
    _teenSubscription = null;
    _processedNotificationIds.clear();
  }

  void _processSnapshot(QuerySnapshot snapshot) {
    // Iterate over docChanges to only process newly added notification documents
    for (var change in snapshot.docChanges) {
      if (change.type == DocumentChangeType.added) {
        final doc = change.doc;
        final docId = doc.id;
        if (_processedNotificationIds.contains(docId)) continue;
        
        // Mark as processed immediately to prevent duplicate triggers
        _processedNotificationIds.add(docId);

        final data = doc.data() as Map<String, dynamic>;
        
        // Prevent showing any historic alerts from earlier rides
        final createdAt = data['createdAt'] as Timestamp?;
        if (createdAt != null) {
          final cutoffTime = _listenerStartTime.subtract(const Duration(seconds: 10));
          if (createdAt.toDate().isBefore(cutoffTime)) {
            // This is a past/historical notification, skip it
            continue;
          }
        }

        final title = data['title'] as String? ?? 'Safety Alert';
        final message = data['message'] as String? ?? '';
        final type = data['type'] as String? ?? '';

        debugPrint("NotificationService: Displaying local notification: $title");
        showNotification(
          id: docId.hashCode,
          title: title,
          body: message,
          payload: type,
        );
      }
    }
  }
}
