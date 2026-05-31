import 'package:flutter/material.dart';
import '../models/document_model.dart';
import '../services/firestore_service.dart';
import '../services/gemini_service.dart';

/// Manages the document generation state and workflow.
/// Coordinates between GeminiService (AI) and FirestoreService (storage).
class DocumentProvider extends ChangeNotifier {
  final GeminiService _geminiService = GeminiService();
  final FirestoreService _firestoreService = FirestoreService();

  // ─── State ────────────────────────────────────────────────────────────────
  bool _isGenerating = false;
  String? _errorMessage;
  bool _isQuotaError = false;
  bool _isRetrying = false;
  int _retryCount = 0;
  DocumentModel? _currentDocument;

  // ─── Getters ──────────────────────────────────────────────────────────────
  bool get isGenerating => _isGenerating;
  String? get errorMessage => _errorMessage;
  bool get isQuotaError => _isQuotaError;
  bool get isRetrying => _isRetrying;
  int get retryCount => _retryCount;
  DocumentModel? get currentDocument => _currentDocument;
  bool get hasDocument => _currentDocument != null;

  // ─── Generate Document ────────────────────────────────────────────────────

  /// Calls Gemini AI to generate a document, then saves it to Firestore.
  /// Returns true on success (including fallback), false on hard failure.
  /// Guards against duplicate requests with a lock flag.
  Future<bool> generateDocument({
    required String title,
    required String topic,
    required String description,
    required String documentType,
    required String userId,
    DocumentTemplate template = DocumentTemplate.professional,
  }) async {
    // ── Request lock — prevent double-taps / duplicate calls ──────────────
    if (_isGenerating) return false;

    _setGenerating(true);
    _clearError();
    _retryCount = 0;

    try {
      // Step 1: Generate content with Gemini AI (retries internally)
      final content = await _geminiService.generateDocument(
        title: title,
        topic: topic,
        description: description,
        documentType: documentType,
        template: template,
      );

      // Step 2: Build the document model
      final now = DateTime.now();
      final document = DocumentModel(
        id: '',
        title: title,
        topic: topic,
        description: description,
        documentType: documentType,
        content: content,
        createdAt: now,
        updatedAt: now,
        userId: userId,
      );

      // Step 3: Save to Firestore
      final firestoreId = await _firestoreService.saveDocument(document);
      _currentDocument = document.copyWith(id: firestoreId);
      notifyListeners();

      // Step 4: Log analytics (non-blocking)
      _firestoreService.logEvent(
        userId: userId,
        eventName: 'document_generated',
        params: {
          'documentType': documentType,
          'template': template.label,
          'wordCount': _currentDocument!.wordCount,
        },
      );

      return true;
    } on GeminiException catch (e) {
      _errorMessage = e.message;
      _isQuotaError = e.isQuotaError;
      notifyListeners();
      return false;
    } on FirestoreException catch (e) {
      if (e.isPermissionDenied) {
        _errorMessage = 'Permission denied. Please log in again.';
        notifyListeners();
        return false;
      }
      // Document generated but save failed — still show preview
      _errorMessage = 'Document generated but could not be saved: ${e.message}';
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage =
          'Something went wrong. Please check your connection and try again.';
      notifyListeners();
      return false;
    } finally {
      _setGenerating(false);
      _isRetrying = false;
    }
  }

  /// Generates a document from template-specific fields map.
  /// Used by the dynamic form system in GenerateScreen.
  Future<bool> generateFromFields({
    required DocumentTemplate template,
    required Map<String, String> fields,
    required String userId,
  }) async {
    if (_isGenerating) return false;

    _setGenerating(true);
    _clearError();

    // Derive title and topic from the fields map
    final title = fields['Document Title'] ??
        fields['Assignment Title'] ??
        fields['Project Title'] ??
        fields['Full Name'] ??
        fields['From Name'] ??
        fields['Sender Name'] ??
        template.label;

    final topic = fields['Topic'] ??
        fields['Subject'] ??
        fields['Domain'] ??
        fields['Career Objective'] ??
        fields['Purpose'] ??
        fields['Message Purpose'] ??
        title;

    final description = fields['Description'] ??
        fields['Problem Statement'] ??
        fields['Message Purpose'] ??
        fields['Purpose'] ??
        '';

    try {
      final content = await _geminiService.generateFromFields(
        template: template,
        fields: fields,
      );

      final now = DateTime.now();
      final document = DocumentModel(
        id: '',
        title: title,
        topic: topic,
        description: description,
        documentType: template.documentType,
        content: content,
        createdAt: now,
        updatedAt: now,
        userId: userId,
      );

      final firestoreId = await _firestoreService.saveDocument(document);
      _currentDocument = document.copyWith(id: firestoreId);
      notifyListeners();

      _firestoreService.logEvent(
        userId: userId,
        eventName: 'document_generated',
        params: {
          'documentType': template.documentType,
          'template': template.label,
          'wordCount': _currentDocument!.wordCount,
        },
      );

      return true;
    } on GeminiException catch (e) {
      _errorMessage = e.message;
      _isQuotaError = e.isQuotaError;
      notifyListeners();
      return false;
    } on FirestoreException catch (e) {
      if (e.isPermissionDenied) {
        _errorMessage = 'Permission denied. Please log in again.';
        notifyListeners();
        return false;
      }
      _errorMessage = 'Document generated but could not be saved: ${e.message}';
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage =
          'Something went wrong. Please check your connection and try again.';
      notifyListeners();
      return false;
    } finally {
      _setGenerating(false);
      _isRetrying = false;
    }
  }

  void setCurrentDocument(DocumentModel document) {
    _currentDocument = document;
    notifyListeners();
  }

  void clearDocument() {
    _currentDocument = null;
    _errorMessage = null;
    _isQuotaError = false;
    _isRetrying = false;
    _retryCount = 0;
    notifyListeners();
  }

  // ─── Private ──────────────────────────────────────────────────────────────

  void _setGenerating(bool value) {
    _isGenerating = value;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
    _isQuotaError = false;
  }
}
