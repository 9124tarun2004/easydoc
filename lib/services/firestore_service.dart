import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/document_model.dart';
import '../models/user_model.dart';

/// Central Firestore service for EasyDoc.
///
/// Collections used:
///   users/       — user profiles
///   documents/   — AI-generated documents
///   summaries/   — AI summaries
///   analytics/   — per-user analytics events
class FirestoreService {
  static final FirestoreService _instance = FirestoreService._internal();
  factory FirestoreService() => _instance;
  FirestoreService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ─── Collection References ────────────────────────────────────────────────

  CollectionReference<Map<String, dynamic>> get _usersRef =>
      _db.collection('users');

  CollectionReference<Map<String, dynamic>> get _documentsRef =>
      _db.collection('documents');

  CollectionReference<Map<String, dynamic>> get _summariesRef =>
      _db.collection('summaries');

  CollectionReference<Map<String, dynamic>> get _analyticsRef =>
      _db.collection('analytics');

  // ═══════════════════════════════════════════════════════════════════════════
  // USERS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Creates or updates a user profile in Firestore.
  /// Called on every login/signup to keep data fresh.
  Future<void> upsertUser(UserModel user) async {
    try {
      await _usersRef.doc(user.uid).set(
        user.toMap(),
        SetOptions(merge: true), // merge so we don't overwrite existing fields
      );
    } on FirebaseException catch (e) {
      throw FirestoreException(_mapFirebaseError(e), code: e.code);
    }
  }

  /// Fetches a user profile by UID. Returns null if not found.
  Future<UserModel?> getUser(String uid) async {
    try {
      final doc = await _usersRef.doc(uid).get();
      if (!doc.exists) return null;
      return UserModel.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw FirestoreException(_mapFirebaseError(e), code: e.code);
    }
  }

  /// Updates the user's last login timestamp and document count.
  Future<void> updateUserStats(String uid, {int? totalDocuments}) async {
    try {
      final updates = <String, dynamic>{
        'lastLoginAt': FieldValue.serverTimestamp(),
      };
      if (totalDocuments != null) {
        updates['totalDocuments'] = totalDocuments;
      }
      await _usersRef.doc(uid).update(updates);
    } on FirebaseException catch (e) {
      // Non-critical — swallow silently
      debugFirestoreError('updateUserStats', e);
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // DOCUMENTS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Saves a generated document to Firestore.
  /// Returns the Firestore document ID on success.
  Future<String> saveDocument(DocumentModel document) async {
    try {
      final docRef = await _documentsRef.add(document.toMap());
      // Increment user's document count
      _usersRef.doc(document.userId).update({
        'totalDocuments': FieldValue.increment(1),
      }).catchError((_) {}); // non-critical
      return docRef.id;
    } on FirebaseException catch (e) {
      throw FirestoreException(_mapFirebaseError(e), code: e.code);
    }
  }

  /// Fetches all documents for a specific user, sorted by newest first.
  /// Sorting is done in Dart to avoid requiring a Firestore composite index.
  Future<List<DocumentModel>> getUserDocuments(String userId) async {
    try {
      final snapshot = await _documentsRef
          .where('userId', isEqualTo: userId)
          .get();

      final docs = snapshot.docs
          .map((doc) => DocumentModel.fromFirestore(doc))
          .toList();

      // Sort newest first in Dart — no composite index needed
      docs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return docs;
    } on FirebaseException catch (e) {
      throw FirestoreException(_mapFirebaseError(e), code: e.code);
    }
  }

  /// Returns a real-time stream of documents for a user.
  /// Sorting is done in Dart to avoid requiring a Firestore composite index.
  Stream<List<DocumentModel>> getUserDocumentsStream(String userId) {
    return _documentsRef
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final docs = snapshot.docs
              .map((doc) => DocumentModel.fromFirestore(doc))
              .toList();
          // Sort newest first in Dart
          docs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return docs;
        })
        .handleError((e) {
          throw FirestoreException(
            e is FirebaseException ? _mapFirebaseError(e) : e.toString(),
          );
        });
  }

  /// Fetches documents filtered by type for a user.
  Future<List<DocumentModel>> getUserDocumentsByType(
    String userId,
    String documentType,
  ) async {
    try {
      final snapshot = await _documentsRef
          .where('userId', isEqualTo: userId)
          .where('documentType', isEqualTo: documentType)
          .get();

      final docs = snapshot.docs
          .map((doc) => DocumentModel.fromFirestore(doc))
          .toList();
      docs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return docs;
    } on FirebaseException catch (e) {
      throw FirestoreException(_mapFirebaseError(e), code: e.code);
    }
  }

  /// Deletes a document by its Firestore ID.
  Future<void> deleteDocument(String documentId, String userId) async {
    try {
      await _documentsRef.doc(documentId).delete();
      // Decrement user's document count
      _usersRef.doc(userId).update({
        'totalDocuments': FieldValue.increment(-1),
      }).catchError((_) {}); // non-critical
    } on FirebaseException catch (e) {
      throw FirestoreException(_mapFirebaseError(e), code: e.code);
    }
  }

  /// Fetches a single document by ID.
  Future<DocumentModel?> getDocument(String documentId) async {
    try {
      final doc = await _documentsRef.doc(documentId).get();
      if (!doc.exists) return null;
      return DocumentModel.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw FirestoreException(_mapFirebaseError(e), code: e.code);
    }
  }

  /// Updates a document's content and sets updatedAt to now.
  Future<void> updateDocument(
    String documentId,
    Map<String, dynamic> updates,
  ) async {
    try {
      await _documentsRef.doc(documentId).update({
        ...updates,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw FirestoreException(_mapFirebaseError(e), code: e.code);
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SUMMARIES
  // ═══════════════════════════════════════════════════════════════════════════

  /// Saves an AI summary to the summaries collection.
  Future<String> saveSummary({
    required String userId,
    required String originalText,
    required String summary,
    required String title,
  }) async {
    try {
      final docRef = await _summariesRef.add({
        'userId': userId,
        'title': title,
        'originalText': originalText,
        'summary': summary,
        'wordCount': summary.trim().split(RegExp(r'\s+')).length,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return docRef.id;
    } on FirebaseException catch (e) {
      throw FirestoreException(_mapFirebaseError(e), code: e.code);
    }
  }

  /// Fetches all summaries for a user.
  Future<List<Map<String, dynamic>>> getUserSummaries(String userId) async {
    try {
      final snapshot = await _summariesRef
          .where('userId', isEqualTo: userId)
          .get();

      final docs = snapshot.docs
          .map((doc) => {'id': doc.id, ...doc.data()})
          .toList();

      // Sort by createdAt descending in Dart
      docs.sort((a, b) {
        final aTime = a['createdAt'];
        final bTime = b['createdAt'];
        if (aTime == null || bTime == null) return 0;
        return (bTime as dynamic).compareTo(aTime);
      });
      return docs;
    } on FirebaseException catch (e) {
      throw FirestoreException(_mapFirebaseError(e), code: e.code);
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // ANALYTICS EVENTS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Logs an analytics event to Firestore.
  /// Non-critical — errors are swallowed.
  Future<void> logEvent({
    required String userId,
    required String eventName,
    Map<String, dynamic>? params,
  }) async {
    try {
      await _analyticsRef.add({
        'userId': userId,
        'event': eventName,
        'params': params ?? {},
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Analytics logging is non-critical — never throw
    }
  }
  // ═══════════════════════════════════════════════════════════════════════════
  // ERROR HELPERS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Maps Firebase error codes to user-friendly messages.
  String _mapFirebaseError(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'You do not have permission to perform this action.';
      case 'not-found':
        return 'The requested data was not found.';
      case 'unavailable':
        return 'Service temporarily unavailable. Please try again.';
      case 'deadline-exceeded':
        return 'Request timed out. Please check your connection.';
      case 'resource-exhausted':
        return 'Too many requests. Please wait a moment and try again.';
      case 'unauthenticated':
        return 'You must be logged in to perform this action.';
      case 'cancelled':
        return 'Operation was cancelled.';
      default:
        return e.message ?? 'An unexpected database error occurred.';
    }
  }

  /// Logs a non-critical Firestore error without throwing.
  void debugFirestoreError(String operation, FirebaseException e) {
    // In production, replace with a proper logging service
    assert(() {
      // ignore: avoid_print
      print('[Firestore] $operation failed: ${e.code} — ${e.message}');
      return true;
    }());
  }
}

/// Custom exception for Firestore errors with optional error code.
class FirestoreException implements Exception {
  final String message;
  final String? code;

  const FirestoreException(this.message, {this.code});

  bool get isPermissionDenied => code == 'permission-denied';
  bool get isNotFound => code == 'not-found';
  bool get isUnavailable => code == 'unavailable';
  bool get isUnauthenticated => code == 'unauthenticated';

  @override
  String toString() => 'FirestoreException[$code]: $message';
}
