import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';

/// Authentication state and logic for EasyDoc.
/// Wraps FirebaseAuth + GoogleSignIn and syncs user profiles to Firestore.
class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirestoreService _firestoreService = FirestoreService();

  // ─── State ────────────────────────────────────────────────────────────────
  User? _user;
  bool _isLoading = false;
  bool _isGoogleLoading = false;

  // ─── Getters ──────────────────────────────────────────────────────────────
  User? get user => _user;
  bool get isLoading => _isLoading;
  bool get isGoogleLoading => _isGoogleLoading;
  bool get isLoggedIn => _user != null;

  /// Display name: Firebase displayName → email prefix → 'User'
  String get displayName {
    if (_user?.displayName != null && _user!.displayName!.isNotEmpty) {
      return _user!.displayName!;
    }
    return _user?.email?.split('@').first ?? 'User';
  }

  String get email => _user?.email ?? '';
  String? get photoUrl => _user?.photoURL;
  String get uid => _user?.uid ?? '';

  AuthProvider() {
    // Listen to Firebase auth state changes for persistent login
    _auth.authStateChanges().listen((user) {
      _user = user;
      if (user != null) {
        // Update last login timestamp non-blocking
        _firestoreService.updateUserStats(user.uid);
      }
      notifyListeners();
    });
  }

  // ─── Sign Up ──────────────────────────────────────────────────────────────

  /// Creates a new account with email/password and saves profile to Firestore.
  /// Returns null on success, or an error message on failure.
  Future<String?> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    _setLoading(true);

    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      await credential.user?.updateDisplayName(name.trim());
      await credential.user?.reload();
      _user = _auth.currentUser;

      // Save user profile to Firestore
      if (_user != null) {
        await _upsertUserProfile(_user!, displayName: name.trim());
      }

      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      return _handleAuthError(e);
    } catch (e) {
      return 'An unexpected error occurred. Please try again.';
    } finally {
      _setLoading(false);
    }
  }

  // ─── Login ────────────────────────────────────────────────────────────────

  /// Signs in with email/password and updates Firestore last login.
  /// Returns null on success, or an error message on failure.
  Future<String?> login({
    required String email,
    required String password,
  }) async {
    _setLoading(true);

    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      // Upsert user profile (updates lastLoginAt)
      if (credential.user != null) {
        await _upsertUserProfile(credential.user!);
      }

      return null;
    } on FirebaseAuthException catch (e) {
      return _handleAuthError(e);
    } catch (e) {
      return 'An unexpected error occurred. Please try again.';
    } finally {
      _setLoading(false);
    }
  }

  // ─── Google Sign-In ───────────────────────────────────────────────────────

  /// Signs in with Google via Firebase Auth and saves profile to Firestore.
  /// Returns null on success, or an error message on failure.
  Future<String?> signInWithGoogle() async {
    _setGoogleLoading(true);

    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null; // user cancelled

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      _user = userCredential.user;

      // Upsert user profile to Firestore
      if (_user != null) {
        await _upsertUserProfile(_user!);
      }

      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      return _handleAuthError(e);
    } catch (e) {
      return 'Google Sign-In failed. Please try again.';
    } finally {
      _setGoogleLoading(false);
    }
  }

  // ─── Logout ───────────────────────────────────────────────────────────────

  /// Signs out from both Firebase and Google.
  Future<void> logout() async {
    if (await _googleSignIn.isSignedIn()) {
      await _googleSignIn.signOut();
    }
    await _auth.signOut();
    _user = null;
    notifyListeners();
  }

  // ─── Password Reset ───────────────────────────────────────────────────────

  /// Sends a password reset email.
  Future<String?> sendPasswordReset(String email) async {
    _setLoading(true);
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return null;
    } on FirebaseAuthException catch (e) {
      return _handleAuthError(e);
    } finally {
      _setLoading(false);
    }
  }

  // ─── Private Helpers ──────────────────────────────────────────────────────

  /// Creates or updates the user's Firestore profile.
  Future<void> _upsertUserProfile(User user, {String? displayName}) async {
    final userModel = UserModel(
      uid: user.uid,
      displayName: displayName ?? user.displayName ?? '',
      email: user.email ?? '',
      photoUrl: user.photoURL,
      createdAt: user.metadata.creationTime ?? DateTime.now(),
      lastLoginAt: DateTime.now(),
    );
    await _firestoreService.upsertUser(userModel);
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setGoogleLoading(bool value) {
    _isGoogleLoading = value;
    notifyListeners();
  }

  /// Maps FirebaseAuthException codes to user-friendly messages.
  String _handleAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No account found with this email address.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'user-disabled':
        return 'This account has been disabled. Contact support.';
      case 'too-many-requests':
        return 'Too many failed attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      case 'invalid-credential':
        return 'Invalid email or password. Please try again.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with a different sign-in method.';
      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }
}
