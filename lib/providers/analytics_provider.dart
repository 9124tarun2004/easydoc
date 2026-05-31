import 'package:flutter/material.dart';
import '../models/document_model.dart';
import '../services/firestore_service.dart';

/// Computes analytics from the document history list and logs events.
/// Consumed by the Analytics dashboard screen.
class AnalyticsProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  List<DocumentModel> _documents = [];
  String? _currentUserId;

  // ─── Computed Getters ─────────────────────────────────────────────────────

  int get totalDocuments => _documents.length;

  /// Documents generated in the current calendar month
  int get thisMonthCount {
    final now = DateTime.now();
    return _documents
        .where((d) =>
            d.createdAt.month == now.month &&
            d.createdAt.year == now.year)
        .length;
  }

  /// The document type that appears most frequently
  String get mostUsedType {
    if (_documents.isEmpty) return 'None';
    final counts = <String, int>{};
    for (final doc in _documents) {
      counts[doc.documentType] = (counts[doc.documentType] ?? 0) + 1;
    }
    return counts.entries
        .reduce((a, b) => a.value >= b.value ? a : b)
        .key;
  }

  /// Count per document type for the breakdown chart
  Map<String, int> get typeBreakdown {
    final counts = <String, int>{};
    for (final doc in _documents) {
      counts[doc.documentType] = (counts[doc.documentType] ?? 0) + 1;
    }
    // Sort by count descending
    final sorted = Map.fromEntries(
      counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value)),
    );
    return sorted;
  }

  /// Last 5 documents sorted by newest first
  List<DocumentModel> get recentActivity {
    final sorted = List<DocumentModel>.from(_documents)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted.take(5).toList();
  }

  /// Total word count across all documents
  int get totalWordsGenerated =>
      _documents.fold(0, (sum, doc) => sum + doc.wordCount);

  /// Average words per document
  double get averageWordCount {
    if (_documents.isEmpty) return 0;
    return totalWordsGenerated / _documents.length;
  }

  // ─── Update ───────────────────────────────────────────────────────────────

  /// Called by HistoryProvider whenever documents change.
  void updateDocuments(List<DocumentModel> documents, {String? userId}) {
    _documents = documents;
    _currentUserId = userId ?? _currentUserId;
    notifyListeners();
  }

  // ─── Event Logging ────────────────────────────────────────────────────────

  /// Logs a login event to Firestore analytics.
  void logLogin(String userId, {String method = 'email'}) {
    _currentUserId = userId;
    _firestoreService.logEvent(
      userId: userId,
      eventName: 'login',
      params: {'method': method},
    );
  }

  /// Logs a PDF download event.
  void logPdfDownload(String userId, String documentId, String documentType) {
    _firestoreService.logEvent(
      userId: userId,
      eventName: 'pdf_download',
      params: {
        'documentId': documentId,
        'documentType': documentType,
      },
    );
  }

  /// Logs a summarizer usage event.
  void logSummarizerUsed(String userId, int inputWordCount) {
    _firestoreService.logEvent(
      userId: userId,
      eventName: 'summarizer_used',
      params: {'inputWordCount': inputWordCount},
    );
  }

  /// Logs a document view event.
  void logDocumentViewed(String userId, String documentId) {
    _firestoreService.logEvent(
      userId: userId,
      eventName: 'document_viewed',
      params: {'documentId': documentId},
    );
  }
}
