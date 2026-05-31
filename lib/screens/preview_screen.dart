import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import '../models/document_model.dart';
import '../providers/analytics_provider.dart';
import '../providers/auth_provider.dart';
import '../screens/edit_document_screen.dart';
import '../services/pdf_service.dart';
import '../utils/snackbar_helper.dart';
import '../widgets/gradient_button.dart';

/// Full document preview screen — shows AI-generated content with
/// copy, edit, share, and PDF download actions.
class PreviewScreen extends StatefulWidget {
  const PreviewScreen({super.key});

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  bool _copied = false;
  bool _isPdfLoading = false;

  // The document — may be updated after editing
  DocumentModel? _doc;

  final PdfService _pdfService = PdfService();

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim =
        CurvedAnimation(parent: _animController, curve: Curves.easeIn);
    _animController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Load document from route args on first build
    _doc ??=
        ModalRoute.of(context)?.settings.arguments as DocumentModel?;
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  // ─── Actions ──────────────────────────────────────────────────────────────

  Future<void> _copyContent(String content) async {
    await Clipboard.setData(ClipboardData(text: content));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
    if (mounted) {
      SnackbarHelper.showSuccess(context, 'Document copied to clipboard!');
    }
  }

  /// Opens EditDocumentScreen and refreshes content if the user saved changes.
  Future<void> _openEditor(DocumentModel doc) async {
    final updated = await Navigator.of(context).push<DocumentModel?>(
      PageRouteBuilder(
        pageBuilder: (ctx, _, __) => const EditDocumentScreen(),
        settings: RouteSettings(
          name: '/edit-document',
          arguments: EditDocumentArgs(doc),
        ),
        transitionsBuilder: (ctx, animation, _, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            ),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );

    if (!mounted) return;

    if (updated != null) {
      // Refresh the displayed document with the updated content
      setState(() => _doc = updated);
      SnackbarHelper.showSuccess(context, 'Document updated successfully!');
    }
  }

  Future<void> _downloadPdf(DocumentModel doc) async {
    setState(() => _isPdfLoading = true);
    try {
      await _pdfService.generateAndSharePdf(doc);
      if (mounted) {
        final userId = context.read<AuthProvider>().user?.uid ?? '';
        if (userId.isNotEmpty) {
          context.read<AnalyticsProvider>().logPdfDownload(
                userId, doc.id, doc.documentType);
        }
      }
    } catch (e) {
      if (mounted) {
        SnackbarHelper.showError(
            context, 'Failed to generate PDF. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _isPdfLoading = false);
    }
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_doc == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Preview')),
        body: const Center(child: Text('No document to display.')),
      );
    }

    final doc = _doc!;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: CustomScrollView(
          slivers: [
            _buildSliverAppBar(context, doc),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDocumentMeta(doc, isDark),
                    const SizedBox(height: 20),
                    _buildActionButtons(doc, isDark),
                    const SizedBox(height: 24),
                    _buildDocumentContent(doc, isDark),
                    const SizedBox(height: 32),
                    _buildDownloadButton(doc),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverAppBar(BuildContext context, DocumentModel doc) {
    return SliverAppBar(
      expandedHeight: 160,
      pinned: true,
      backgroundColor: AppColors.primary,
      leading: IconButton(
        icon: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 16, color: Colors.white),
        ),
        onPressed: () => Navigator.of(context).pop(),
      ),
      actions: [
        IconButton(
          icon: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.share_rounded,
                size: 18, color: Colors.white),
          ),
          onPressed: () => _downloadPdf(doc),
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration:
              const BoxDecoration(gradient: AppColors.bannerGradient),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 60, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      doc.documentType,
                      style: AppTextStyles.caption.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    doc.title,
                    style:
                        AppTextStyles.headingWhite.copyWith(fontSize: 20),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDocumentMeta(DocumentModel doc, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E32) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white12 : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          _metaItem(Icons.calendar_today_rounded, 'Date',
              doc.formattedDate, isDark),
          _verticalDivider(isDark),
          _metaItem(
              Icons.category_rounded, 'Type', doc.documentType, isDark),
          _verticalDivider(isDark),
          _metaItem(Icons.article_rounded, 'Words',
              '~${doc.wordCount}', isDark),
        ],
      ),
    );
  }

  Widget _metaItem(
      IconData icon, String label, String value, bool isDark) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 18),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: isDark ? Colors.white54 : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTextStyles.labelMedium.copyWith(
              color: isDark ? Colors.white : AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _verticalDivider(bool isDark) => Container(
        width: 1,
        height: 40,
        color: isDark ? Colors.white12 : AppColors.border,
      );

  Widget _buildActionButtons(DocumentModel doc, bool isDark) {
    return Row(
      children: [
        Expanded(
          child: _actionButton(
            icon: _copied
                ? Icons.check_circle_rounded
                : Icons.copy_rounded,
            label: _copied ? 'Copied!' : 'Copy',
            color: _copied ? AppColors.success : AppColors.primary,
            isDark: isDark,
            onTap: () => _copyContent(doc.content),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _actionButton(
            icon: Icons.edit_rounded,
            label: 'Edit',
            color: AppColors.warning,
            isDark: isDark,
            onTap: () => _openEditor(doc),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _actionButton(
            icon: _isPdfLoading
                ? Icons.hourglass_top_rounded
                : Icons.picture_as_pdf_rounded,
            label: _isPdfLoading ? 'Loading...' : 'PDF',
            color: AppColors.error,
            isDark: isDark,
            onTap: _isPdfLoading ? () {} : () => _downloadPdf(doc),
          ),
        ),
      ],
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color.withOpacity(isDark ? 0.15 : 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: AppTextStyles.caption.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentContent(DocumentModel doc, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E32) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.article_rounded,
                      color: AppColors.primary, size: 18),
                  const SizedBox(width: 8),
                  Text('Document Content',
                      style: AppTextStyles.headingSmall.copyWith(
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      )),
                ],
              ),
              // Quick edit shortcut
              GestureDetector(
                onTap: () => _openEditor(doc),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: AppColors.warning.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.edit_rounded,
                          color: AppColors.warning, size: 13),
                      const SizedBox(width: 4),
                      Text(
                        'Edit',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.warning,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Divider(
            height: 24,
            color: isDark ? Colors.white12 : AppColors.border,
          ),
          SelectableText(
            doc.content,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              color: isDark ? Colors.white.withOpacity(0.87) : AppColors.textPrimary,
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadButton(DocumentModel doc) {
    return GradientButton(
      text: _isPdfLoading ? 'Generating PDF...' : 'Download as PDF',
      onPressed: _isPdfLoading ? () {} : () => _downloadPdf(doc),
      isLoading: _isPdfLoading,
      icon: _isPdfLoading ? null : Icons.download_rounded,
      gradientColors: const [Color(0xFFEF4444), Color(0xFFFF6B6B)],
    );
  }
}
