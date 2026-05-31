import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import '../models/document_model.dart';
import '../providers/history_provider.dart';
import '../services/firestore_service.dart';
import '../services/preferences_service.dart';
import '../utils/snackbar_helper.dart';

/// Arguments passed to EditDocumentScreen via Navigator.
class EditDocumentArgs {
  final DocumentModel document;
  const EditDocumentArgs(this.document);
}

/// Full-screen document editor with:
/// - Large editable text area
/// - Word / character count
/// - Auto-save draft every 5 seconds
/// - Undo / Redo
/// - Save to Firestore
/// - Discard confirmation
/// - Dark mode support
class EditDocumentScreen extends StatefulWidget {
  const EditDocumentScreen({super.key});

  @override
  State<EditDocumentScreen> createState() => _EditDocumentScreenState();
}

class _EditDocumentScreenState extends State<EditDocumentScreen> {
  // ─── Services ─────────────────────────────────────────────────────────────
  final _firestoreService = FirestoreService();
  final _prefs = PreferencesService();

  // ─── State ────────────────────────────────────────────────────────────────
  late TextEditingController _controller;
  late DocumentModel _originalDoc;

  bool _isSaving = false;
  bool _hasUnsavedChanges = false;
  bool _draftRestored = false;
  String _saveStatus = ''; // '', 'saving', 'saved', 'error'

  // Undo/Redo stacks
  final List<String> _undoStack = [];
  final List<String> _redoStack = [];
  String _lastSnapshot = '';

  // Auto-save timer
  Timer? _autoSaveTimer;
  Timer? _snapshotTimer;

  // ─── Init ─────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    // Document is loaded after first frame (route args not available in initState)
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final args =
        ModalRoute.of(context)?.settings.arguments as EditDocumentArgs?;
    if (args == null) {
      Navigator.of(context).pop();
      return;
    }

    _originalDoc = args.document;

    // Check for unsaved draft
    final draft = await _prefs.getEditDraft(_originalDoc.id);
    if (draft != null && draft != _originalDoc.content && mounted) {
      // Ask user if they want to restore the draft
      final restore = await _showRestoreDraftDialog();
      if (restore == true) {
        _controller.text = draft;
        _draftRestored = true;
        if (mounted) {
          SnackbarHelper.showInfo(context, 'Unsaved draft restored.');
        }
      } else {
        _controller.text = _originalDoc.content;
        await _prefs.clearEditDraft(_originalDoc.id);
      }
    } else {
      _controller.text = _originalDoc.content;
    }

    _lastSnapshot = _controller.text;
    _undoStack.add(_controller.text);

    // Listen for changes
    _controller.addListener(_onTextChanged);

    // Auto-save draft every 5 seconds
    _autoSaveTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_hasUnsavedChanges) {
        _saveDraft();
      }
    });

    // Snapshot for undo every 2 seconds of inactivity
    _snapshotTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      final current = _controller.text;
      if (current != _lastSnapshot) {
        _undoStack.add(current);
        _redoStack.clear();
        _lastSnapshot = current;
        // Keep undo stack max 50 entries
        if (_undoStack.length > 50) _undoStack.removeAt(0);
      }
    });

    if (mounted) setState(() {});
  }

  void _onTextChanged() {
    final changed = _controller.text != _originalDoc.content;
    if (changed != _hasUnsavedChanges) {
      setState(() {
        _hasUnsavedChanges = changed;
        _saveStatus = changed ? '' : 'saved';
      });
    }
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _snapshotTimer?.cancel();
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  // ─── Draft ────────────────────────────────────────────────────────────────

  Future<void> _saveDraft() async {
    if (_originalDoc.id.isEmpty) return;
    await _prefs.saveEditDraft(_originalDoc.id, _controller.text);
  }

  // ─── Undo / Redo ──────────────────────────────────────────────────────────

  void _undo() {
    if (_undoStack.length <= 1) return;
    final current = _undoStack.removeLast();
    _redoStack.add(current);
    final previous = _undoStack.last;
    _controller.value = TextEditingValue(
      text: previous,
      selection: TextSelection.collapsed(offset: previous.length),
    );
    _lastSnapshot = previous;
    HapticFeedback.lightImpact();
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    final next = _redoStack.removeLast();
    _undoStack.add(next);
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _lastSnapshot = next;
    HapticFeedback.lightImpact();
  }

  // ─── Copy ─────────────────────────────────────────────────────────────────

  Future<void> _copyAll() async {
    await Clipboard.setData(ClipboardData(text: _controller.text));
    if (mounted) SnackbarHelper.showSuccess(context, 'Content copied!');
  }

  // ─── Save ─────────────────────────────────────────────────────────────────

  Future<void> _saveChanges() async {
    final newContent = _controller.text.trim();

    if (newContent.isEmpty) {
      SnackbarHelper.showWarning(
          context, 'Content cannot be empty.');
      return;
    }

    if (newContent == _originalDoc.content) {
      SnackbarHelper.showInfo(context, 'No changes to save.');
      Navigator.of(context).pop(null); // no update
      return;
    }

    setState(() {
      _isSaving = true;
      _saveStatus = 'saving';
    });

    try {
      final wordCount =
          newContent.trim().split(RegExp(r'\s+')).length;

      // Update Firestore
      await _firestoreService.updateDocument(
        _originalDoc.id,
        {
          'content': newContent,
          'wordCount': wordCount,
        },
      );

      // Build updated model
      final updatedDoc = _originalDoc.copyWith(
        content: newContent,
        updatedAt: DateTime.now(),
        storedWordCount: wordCount,
      );

      // Update HistoryProvider cache
      if (mounted) {
        context.read<HistoryProvider>().updateDocument(updatedDoc);
      }

      // Clear draft
      await _prefs.clearEditDraft(_originalDoc.id);

      setState(() {
        _saveStatus = 'saved';
        _hasUnsavedChanges = false;
        _isSaving = false;
      });

      if (mounted) {
        SnackbarHelper.showSuccess(context, 'Document updated successfully!');
        // Return updated doc to PreviewScreen
        Navigator.of(context).pop(updatedDoc);
      }
    } on FirestoreException catch (e) {
      setState(() {
        _saveStatus = 'error';
        _isSaving = false;
      });
      if (mounted) {
        SnackbarHelper.showError(context, e.message);
      }
    } catch (e) {
      setState(() {
        _saveStatus = 'error';
        _isSaving = false;
      });
      if (mounted) {
        SnackbarHelper.showError(
            context, 'Failed to save. Please check your connection.');
      }
    }
  }

  // ─── Discard ──────────────────────────────────────────────────────────────

  Future<void> _confirmDiscard() async {
    if (!_hasUnsavedChanges) {
      Navigator.of(context).pop(null);
      return;
    }

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.warning.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.warning_amber_rounded,
                  color: AppColors.warning, size: 20),
            ),
            const SizedBox(width: 12),
            Text('Unsaved Changes',
                style: AppTextStyles.headingSmall),
          ],
        ),
        content: Text(
          'You have unsaved changes. What would you like to do?',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: Text('Keep Editing',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('discard'),
            child: Text('Discard',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.error)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop('save'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (result == 'save') {
      await _saveChanges();
    } else if (result == 'discard') {
      await _prefs.clearEditDraft(_originalDoc.id);
      Navigator.of(context).pop(null);
    }
    // 'cancel' or null → stay on screen
  }

  Future<bool?> _showRestoreDraftDialog() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.info.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.restore_rounded,
                  color: AppColors.info, size: 20),
            ),
            const SizedBox(width: 12),
            Text('Restore Draft', style: AppTextStyles.headingSmall),
          ],
        ),
        content: Text(
          'An unsaved draft was found for this document. Would you like to restore it?',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Discard Draft',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.error)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
  }

  // ─── Computed ─────────────────────────────────────────────────────────────

  int get _wordCount {
    final text = _controller.text.trim();
    if (text.isEmpty) return 0;
    return text.split(RegExp(r'\s+')).length;
  }

  int get _charCount => _controller.text.length;

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return WillPopScope(
      onWillPop: () async {
        await _confirmDiscard();
        return false; // We handle navigation ourselves
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: _buildAppBar(isDark),
        body: Column(
          children: [
            _buildStatusBar(isDark),
            _buildToolbar(isDark),
            Expanded(child: _buildEditor(isDark)),
            _buildBottomBar(isDark),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(bool isDark) {
    return AppBar(
      backgroundColor: isDark ? const Color(0xFF1A1A2E) : Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: IconButton(
        icon: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: isDark ? Colors.white12 : AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDark ? Colors.white12 : AppColors.border,
            ),
          ),
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 16,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        onPressed: _confirmDiscard,
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Edit Document',
            style: AppTextStyles.headingSmall.copyWith(
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          if (_hasUnsavedChanges)
            Text(
              'Unsaved changes',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
      actions: [
        // Save button
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: _isSaving
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.primary,
                  ),
                )
              : TextButton.icon(
                  onPressed: _hasUnsavedChanges ? _saveChanges : null,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Save'),
                  style: TextButton.styleFrom(
                    foregroundColor: _hasUnsavedChanges
                        ? AppColors.primary
                        : AppColors.textHint,
                    backgroundColor: _hasUnsavedChanges
                        ? AppColors.primary.withOpacity(0.1)
                        : Colors.transparent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildStatusBar(bool isDark) {
    if (_saveStatus.isEmpty) return const SizedBox.shrink();

    Color color;
    IconData icon;
    String text;

    switch (_saveStatus) {
      case 'saving':
        color = AppColors.info;
        icon = Icons.cloud_upload_rounded;
        text = 'Saving...';
        break;
      case 'saved':
        color = AppColors.success;
        icon = Icons.cloud_done_rounded;
        text = 'All changes saved';
        break;
      case 'error':
        color = AppColors.error;
        icon = Icons.cloud_off_rounded;
        text = 'Save failed — tap Save to retry';
        break;
      default:
        return const SizedBox.shrink();
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: color.withOpacity(0.1),
      child: Row(
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 6),
          Text(
            text,
            style: AppTextStyles.caption.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar(bool isDark) {
    final cardColor = isDark ? const Color(0xFF1E1E32) : Colors.white;
    final borderColor = isDark ? Colors.white12 : AppColors.border;
    final iconColor = isDark ? Colors.white70 : AppColors.textSecondary;

    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: cardColor,
        border: Border(
          bottom: BorderSide(color: borderColor),
          top: BorderSide(color: borderColor),
        ),
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          // Undo
          _toolbarBtn(
            icon: Icons.undo_rounded,
            tooltip: 'Undo',
            color: iconColor,
            enabled: _undoStack.length > 1,
            onTap: _undo,
          ),
          // Redo
          _toolbarBtn(
            icon: Icons.redo_rounded,
            tooltip: 'Redo',
            color: iconColor,
            enabled: _redoStack.isNotEmpty,
            onTap: _redo,
          ),
          Container(
            width: 1,
            height: 24,
            color: borderColor,
            margin: const EdgeInsets.symmetric(horizontal: 8),
          ),
          // Copy all
          _toolbarBtn(
            icon: Icons.copy_rounded,
            tooltip: 'Copy all',
            color: iconColor,
            onTap: _copyAll,
          ),
          // Select all
          _toolbarBtn(
            icon: Icons.select_all_rounded,
            tooltip: 'Select all',
            color: iconColor,
            onTap: () {
              _controller.selection = TextSelection(
                baseOffset: 0,
                extentOffset: _controller.text.length,
              );
            },
          ),
          Container(
            width: 1,
            height: 24,
            color: borderColor,
            margin: const EdgeInsets.symmetric(horizontal: 8),
          ),
          // Clear all
          _toolbarBtn(
            icon: Icons.delete_sweep_rounded,
            tooltip: 'Clear all',
            color: AppColors.error.withOpacity(0.7),
            onTap: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  title: Text('Clear Content',
                      style: AppTextStyles.headingSmall),
                  content: Text(
                    'This will clear all text. You can undo this action.',
                    style: AppTextStyles.bodyMedium,
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: Text('Clear',
                          style: TextStyle(color: AppColors.error)),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                _undoStack.add(_controller.text);
                _controller.clear();
              }
            },
          ),
          const Spacer(),
          // Word count chip
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$_wordCount words',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolbarBtn({
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onTap,
    bool enabled = true,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            icon,
            size: 20,
            color: enabled ? color : color.withOpacity(0.3),
          ),
        ),
      ),
    );
  }

  Widget _buildEditor(bool isDark) {
    return Container(
      color: isDark ? const Color(0xFF0F0F1A) : const Color(0xFFFAFAFF),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: TextField(
          controller: _controller,
          maxLines: null,
          expands: true,
          textAlignVertical: TextAlignVertical.top,
          keyboardType: TextInputType.multiline,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 13.5,
            height: 1.8,
            color: isDark ? Colors.white.withOpacity(0.87) : AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: 'Start typing your document...',
            hintStyle: TextStyle(
              color: isDark ? Colors.white24 : AppColors.textHint,
              fontFamily: 'monospace',
              fontSize: 13.5,
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(bool isDark) {
    final cardColor = isDark ? const Color(0xFF1E1E32) : Colors.white;
    final borderColor = isDark ? Colors.white12 : AppColors.border;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: cardColor,
        border: Border(top: BorderSide(color: borderColor)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // Stats
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$_wordCount words  •  $_charCount chars',
                  style: AppTextStyles.caption.copyWith(
                    color: isDark ? Colors.white54 : AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (_draftRestored)
                  Text(
                    'Draft restored',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.info,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const Spacer(),
            // Cancel button
            OutlinedButton(
              onPressed: _confirmDiscard,
              style: OutlinedButton.styleFrom(
                foregroundColor:
                    isDark ? Colors.white60 : AppColors.textSecondary,
                side: BorderSide(
                  color: isDark ? Colors.white12 : AppColors.border,
                ),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
              ),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 10),
            // Save button
            ElevatedButton.icon(
              onPressed:
                  (_hasUnsavedChanges && !_isSaving) ? _saveChanges : null,
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded, size: 18),
              label: Text(_isSaving ? 'Saving...' : 'Save Changes'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                disabledBackgroundColor:
                    AppColors.primary.withOpacity(0.4),
                disabledForegroundColor: Colors.white60,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
