import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Current user stream — listen to this in main.dart to
  // decide whether to show login or the main app
  Stream<User?> get userStream => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  // ── SIGN UP ───────────────────────────────────────────────
  // Creates the Firebase Auth account, then immediately creates
  // the Firestore user + user_profile documents.
  // (Once Cloud Functions are deployed, the function will handle
  // document creation automatically — this becomes a fallback.)

  Future<UserCredential?> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;
      if (user == null) return null;

      // Update display name in Firebase Auth
      await user.updateDisplayName(displayName);

      // Create Firestore documents directly from Flutter
      // (Cloud Function will replace this once deployed)
      await _createFirestoreDocs(
        uid: user.uid,
        email: email,
        displayName: displayName,
      );

      return credential;
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    }
  }

  // ── LOG IN ────────────────────────────────────────────────

  Future<UserCredential?> logIn({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    }
  }

  // ── SIGN OUT ──────────────────────────────────────────────

  Future<void> signOut() async {
    await _auth.signOut();
  }

  // ── CREATE FIRESTORE DOCS ─────────────────────────────────
  // Called on sign-up. Creates:
  //   users/{uid}         — basic identity
  //   user_profiles/{uid} — empty interest profile

  Future<void> _createFirestoreDocs({
    required String uid,
    required String email,
    required String displayName,
  }) async {
    final batch = _db.batch();

    // users/{uid}
    batch.set(_db.collection('users').doc(uid), {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'role': 'teen',
      'guardianId': 'mock_parent_user',
      'onboardingCompleted': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // user_profiles/{uid}
    batch.set(_db.collection('user_profiles').doc(uid), {
      'userId': uid,
      'categoryScores': {},
      'completedCategories': [],
      'onboardingCompleted': false,
      'lastUpdatedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  // ── ERROR HANDLER ─────────────────────────────────────────
  // Converts Firebase error codes into human-readable messages
  // that can be displayed directly in the UI

  String _authError(FirebaseAuthException e) {
    print("FirebaseAuthException: code=${e.code}, message=${e.message}");
    switch (e.code) {
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'user-not-found':
      case 'invalid-credential':
        return 'No account found or invalid credentials.';
      case 'wrong-password':
        return 'Incorrect password. Try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      default:
        return 'Something went wrong (${e.code}). Please try again.';
    }
  }
}