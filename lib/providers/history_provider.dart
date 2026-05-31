import 'dart:async';
import 'package:flutter/material.dart';
import '../models/document_model.dart';
import '../services/firestore_service.dart';

/// Manages the document history state.
/// Fetches, caches, filters, and deletes documents from Firestore.
/// Supports both one-shot fetch and real-time stream.
class HistoryProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  // ─── State ────────────────────────────────────────────────────────────────
  List<DocumentModel> _documents = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _selectedFilter = 'All';
  StreamSubscription<List<DocumentModel>>? _streamSubscription;

  // ─── Getters ──────────────────────────────────────────────────────────────
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get selectedFilter => _selectedFilter;
  List<DocumentModel> get allDocuments => List.unmodifiable(_documents);
  bool get hasDocuments => _documents.isNotEmpty;

  /// Documents filtered by the selected type chip
  List<DocumentModel> get filteredDocuments {
    if (_selectedFilter == 'All') return _documents;
    return _documents
        .where((d) => d.documentType == _selectedFilter)
        .toList();
  }

  // ─── Load (one-shot) ──────────────────────────────────────────────────────

  /// Fetches all documents for the given user from Firestore once.
  Future<void> loadDocuments(String userId) async {
    _setLoading(true);
    _clearError();

    try {
      _documents = await _firestoreService.getUserDocuments(userId);
      notifyListeners();
    } on FirestoreException catch (e) {
      _errorMessage = _friendlyError(e);
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to load history. Please try again.';
      notifyListeners();
    } finally {
      _setLoading(false);
    }
  }

  // ─── Stream (real-time) ───────────────────────────────────────────────────

  /// Subscribes to a real-time stream of documents for the given user.
  /// Automatically updates the list whenever Firestore changes.
  void subscribeToDocuments(String userId) {
    _streamSubscription?.cancel();
    _setLoading(true);
    _clearError();

    _streamSubscription = _firestoreService
        .getUserDocumentsStream(userId)
        .listen(
      (docs) {
        _documents = docs;
        _setLoading(false);
        notifyListeners();
      },
      onError: (e) {
        _errorMessage = e is FirestoreException
            ? _friendlyError(e)
            : 'Failed to load history. Please try again.';
        _setLoading(false);
        notifyListeners();
      },
    );
  }

  /// Cancels the real-time stream subscription.
  void unsubscribe() {
    _streamSubscription?.cancel();
    _streamSubscription = null;
  }

  // ─── Delete ───────────────────────────────────────────────────────────────

  /// Deletes a document from Firestore and removes it from the local list.
  Future<bool> deleteDocument(String documentId, {String userId = ''}) async {
    // Optimistic removal
    final index = _documents.indexWhere((d) => d.id == documentId);
    DocumentModel? removed;
    if (index != -1) {
      removed = _documents[index];
      _documents.removeAt(index);
      notifyListeners();
    }

    try {
      final uid = userId.isNotEmpty
          ? userId
          : (removed?.userId ?? '');
      await _firestoreService.deleteDocument(documentId, uid);
      return true;
    } on FirestoreException catch (e) {
      // Rollback optimistic removal
      if (removed != null && index != -1) {
        _documents.insert(index, removed);
      }
      _errorMessage = _friendlyError(e);
      notifyListeners();
      return false;
    }
  }

  // ─── Add (after generation) ───────────────────────────────────────────────

  /// Inserts a newly generated document at the top of the local list.
  void addDocument(DocumentModel document) {
    // Avoid duplicates if stream already added it
    if (!_documents.any((d) => d.id == document.id)) {
      _documents.insert(0, document);
      notifyListeners();
    }
  }

  // ─── Update (after editing) ───────────────────────────────────────────────

  /// Replaces a document in the local cache with the updated version.
  /// Called after a successful Firestore update from EditDocumentScreen.
  void updateDocument(DocumentModel updated) {
    final index = _documents.indexWhere((d) => d.id == updated.id);
    if (index != -1) {
      _documents[index] = updated;
      notifyListeners();
    }
  }

  // ─── Filter ───────────────────────────────────────────────────────────────

  void setFilter(String filter) {
    if (_selectedFilter == filter) return;
    _selectedFilter = filter;
    notifyListeners();
  }

  // ─── Retry ────────────────────────────────────────────────────────────────

  Future<void> retry(String userId) async {
    _clearError();
    await loadDocuments(userId);
  }

  // ─── Clear (on logout) ────────────────────────────────────────────────────

  void clear() {
    unsubscribe();
    _documents = [];
    _selectedFilter = 'All';
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }

  // ─── Private ──────────────────────────────────────────────────────────────

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }

  String _friendlyError(FirestoreException e) {
    if (e.isPermissionDenied) {
      return 'Access denied. Please log in again.';
    }
    if (e.isUnavailable) {
      return 'Service unavailable. Please check your connection.';
    }
    if (e.isUnauthenticated) {
      return 'Session expired. Please log in again.';
    }
    return e.message;
  }

  @override
  void dispose() {
    unsubscribe();
    super.dispose();
  }
}
