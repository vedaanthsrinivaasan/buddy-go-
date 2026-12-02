import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'screens/ride/parent_notifications_screen.dart';
import 'services/notification_service.dart';

// Internal Imports
import 'firebase_options.dart';
import 'screens/onboarding/pre_swipe_screen.dart';

// ── MAIN APP ──────────────────────────────────────────────
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  
  // Initialize notifications asynchronously so it NEVER blocks app launch!
  NotificationService().initialize().then((_) {
    NotificationService().requestPermissions();
  }).catchError((e) {
    debugPrint("Failed to initialize notifications: $e");
  });

  // Start the global notifications listener automatically on Auth state change!
  FirebaseAuth.instance.authStateChanges().listen((User? user) {
    if (user != null) {
      debugPrint("NotificationService: Auth login state detected for ${user.uid}. Starting global listener.");
      NotificationService().startListening(user.uid);
    } else {
      debugPrint("NotificationService: Auth logout state detected. Stopping global listener.");
      NotificationService().stopListening();
    }
  });
  
  runApp(const TeenCabsApp());
}

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

class TeenCabsApp extends StatelessWidget {
  const TeenCabsApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scaffoldMessengerKey: scaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      title: 'TeenCabs',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF024425)),
        useMaterial3: true,
      ),
      home: const _AuthRouter(),
    );
  }
}

class _AuthRouter extends StatefulWidget {
  const _AuthRouter();

  @override
  State<_AuthRouter> createState() => _AuthRouterState();
}

class _AuthRouterState extends State<_AuthRouter> {
  bool _isAutoLoggingIn = false;
  bool _bypassAuth = false;

  @override
  void initState() {
    super.initState();
    _checkAndAutoLogin();
  }

  Future<void> _checkAndAutoLogin() async {
    if (FirebaseAuth.instance.currentUser != null) return;
    if (_isAutoLoggingIn) return;

    setState(() {
      _isAutoLoggingIn = true;
    });

    try {
      // 1. Try signing in with default teen credentials
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: 'teen@teencabs.com',
        password: 'password123',
      );
      debugPrint("Auto-logged in with default credentials");
    } catch (e) {
      debugPrint("Default email sign-in failed, trying to create new account: $e");
      try {
        // 2. Try registering the default teen account
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: 'teen@teencabs.com',
          password: 'password123',
        );
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
            'uid': user.uid,
            'role': 'teen',
            'guardianId': 'mock_parent_user',
            'onboardingCompleted': false,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
        debugPrint("Successfully registered and logged in default account");
      } catch (e2) {
        debugPrint("User creation failed, trying anonymous sign-in: $e2");
        try {
          // 3. Try anonymous sign-in as fallback
          await FirebaseAuth.instance.signInAnonymously();
          final user = FirebaseAuth.instance.currentUser;
          if (user != null) {
            await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
              'uid': user.uid,
              'role': 'teen',
              'guardianId': 'mock_parent_user',
              'onboardingCompleted': false,
              'createdAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
          }
          debugPrint("Logged in anonymously");
        } catch (e3) {
          debugPrint("All auto-login methods failed, bypassing authentication: $e3");
          if (mounted) {
            setState(() {
              _bypassAuth = true;
            });
          }
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAutoLoggingIn = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnap) {
        if (authSnap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        if (_isAutoLoggingIn) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF024425)),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Setting up secure session...',
                    style: TextStyle(
                      color: Color(0xFF024425),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // If not logged in and not currently signing in, and we are not bypassing, trigger auto login
        if (!authSnap.hasData && !_bypassAuth) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _checkAndAutoLogin();
          });
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        // If logged in or bypassed -> Fetch user document from Firestore to decide role
        final uid = authSnap.data?.uid ?? 'mock_teen_user';
        return FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance.collection('users').doc(uid).get(),
          builder: (context, userSnap) {
            if (userSnap.connectionState == ConnectionState.waiting) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            if (userSnap.hasData && userSnap.data!.exists) {
              final data = userSnap.data!.data() as Map<String, dynamic>?;
              final role = data?['role'] ?? 'teen';
              if (role == 'parent') {
                return FcmTokenRegistrar(
                  uid: uid,
                  child: ParentNotificationsScreen(parentId: uid),
                );
              }
            }
            return FcmTokenRegistrar(
              uid: uid,
              child: const PreSwipeScreen(),
            );
          },
        );
      },
    );
  }
}


class FcmTokenRegistrar extends StatefulWidget {
  final String uid;
  final Widget child;

  const FcmTokenRegistrar({
    super.key,
    required this.uid,
    required this.child,
  });

  @override
  State<FcmTokenRegistrar> createState() => _FcmTokenRegistrarState();
}

class _FcmTokenRegistrarState extends State<FcmTokenRegistrar> {
  @override
  void initState() {
    super.initState();
    _registerToken();
  }

  @override
  void didUpdateWidget(FcmTokenRegistrar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _registerToken();
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _registerToken() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint("Notification permission status: ${settings.authorizationStatus}");
      final token = await messaging.getToken();
      if (token != null) {
        await FirebaseFirestore.instance.collection('users').doc(widget.uid).update({
          'fcmToken': token,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        debugPrint("FCM Device Token registered for ${widget.uid}: $token");
      }
    } catch (e) {
      debugPrint("Failed to register FCM Device Token: $e");
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}