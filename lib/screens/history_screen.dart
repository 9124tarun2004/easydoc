import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import '../constants/app_text_styles.dart';
import '../models/document_model.dart';
import '../providers/auth_provider.dart';
import '../providers/history_provider.dart';
import '../utils/snackbar_helper.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/history_card.dart';
import '../widgets/skeleton_loader.dart';

/// History screen — fully theme-aware (light + dark mode).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  final _searchController = TextEditingController();
  String _searchQuery = '';
  bool _sortNewest = true;

  final List<String> _filters = [
    'All', 'Report', 'Resume', 'Assignment', 'Letter', 'Project Abstract',
  ];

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
  void dispose() {
    _animController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final userId = context.read<AuthProvider>().user?.uid;
    if (userId != null) {
      await context.read<HistoryProvider>().loadDocuments(userId);
    }
  }

  void _confirmDelete(BuildContext ctx, String docId, String title) {
    showDialog(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: Text('Delete Document', style: AppTextStyles.headingSmall),
        content: Text('Delete "$title"? This cannot be undone.',
            style: AppTextStyles.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text('Cancel',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              final userId = context.read<AuthProvider>().user?.uid ?? '';
              final success = await context
                  .read<HistoryProvider>()
                  .deleteDocument(docId, userId: userId);
              if (mounted) {
                success
                    ? SnackbarHelper.showSuccess(context, 'Document deleted.')
                    : SnackbarHelper.showError(
                        context, 'Failed to delete. Try again.');
              }
            },
            child: Text('Delete',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.error)),
          ),
        ],
      ),
    );
  }

  List<DocumentModel> _applySearchAndSort(List<DocumentModel> docs) {
    var result = docs;
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result
          .where((d) =>
              d.title.toLowerCase().contains(q) ||
              d.topic.toLowerCase().contains(q) ||
              d.documentType.toLowerCase().contains(q))
          .toList();
    }
    result = List.from(result)
      ..sort((a, b) => _sortNewest
          ? b.createdAt.compareTo(a.createdAt)
          : a.createdAt.compareTo(b.createdAt));
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      child: FadeTransition(
        opacity: _fadeAnim,
        child: Consumer<HistoryProvider>(
          builder: (_, historyProvider, __) {
            final displayDocs =
                _applySearchAndSort(historyProvider.filteredDocuments);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(historyProvider, isDark),
                _buildSearchBar(isDark),
                _buildFilterRow(historyProvider, isDark),
                Expanded(
                    child: _buildBody(historyProvider, displayDocs, isDark)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(HistoryProvider historyProvider, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'History',
                style: AppTextStyles.displayMedium.copyWith(
                  color: isDark ? Colors.white : AppColors.textPrimary,
                ),
              ),
              Text(
                '${historyProvider.allDocuments.length} documents',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: isDark ? Colors.white54 : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          Row(
            children: [
              GestureDetector(
                onTap: () => setState(() => _sortNewest = !_sortNewest),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _sortNewest
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded,
                        color: AppColors.primary,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _sortNewest ? 'Newest' : 'Oldest',
                        style: AppTextStyles.labelMedium
                            .copyWith(color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _refresh,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.refresh_rounded,
                      color: AppColors.primary, size: 18),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E32) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? Colors.white12 : AppColors.border,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.3 : 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: (v) => setState(() => _searchQuery = v),
          style: AppTextStyles.bodyMedium.copyWith(
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: 'Search by title, topic, or type...',
            hintStyle: AppTextStyles.bodyMedium.copyWith(
              color: isDark ? Colors.white38 : AppColors.textHint,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              color: isDark ? Colors.white38 : AppColors.textHint,
              size: 20,
            ),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: Icon(
                      Icons.clear_rounded,
                      color: isDark ? Colors.white38 : AppColors.textHint,
                      size: 18,
                    ),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterRow(HistoryProvider historyProvider, bool isDark) {
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
        itemCount: _filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final filter = _filters[i];
          final isSelected = historyProvider.selectedFilter == filter;
          return GestureDetector(
            onTap: () => historyProvider.setFilter(filter),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary
                    : (isDark ? const Color(0xFF1E1E32) : Colors.white),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected
                      ? AppColors.primary
                      : (isDark ? Colors.white12 : AppColors.border),
                ),
              ),
              child: Text(
                filter,
                style: AppTextStyles.labelMedium.copyWith(
                  color: isSelected
                      ? Colors.white
                      : (isDark ? Colors.white60 : AppColors.textSecondary),
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody(HistoryProvider historyProvider,
      List<DocumentModel> docs, bool isDark) {
    if (historyProvider.isLoading) {
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 100),
        itemCount: 4,
        itemBuilder: (_, __) => const SkeletonHistoryCard(),
      );
    }

    if (historyProvider.errorMessage != null) {
      return EmptyStateWidget(
        type: EmptyStateType.noInternet,
        customTitle: 'Failed to Load History',
        customSubtitle: historyProvider.errorMessage,
        actionLabel: 'Retry',
        onAction: _refresh,
      );
    }

    if (docs.isEmpty) {
      if (_searchQuery.isNotEmpty) {
        return EmptyStateWidget(
          type: EmptyStateType.noSearchResults,
          onAction: () {
            _searchController.clear();
            setState(() => _searchQuery = '');
          },
          actionLabel: 'Clear Search',
        );
      }
      return EmptyStateWidget(
        type: EmptyStateType.noHistory,
        actionLabel: 'Generate Document',
        onAction: () => Navigator.of(context).pushNamed(AppRoutes.generate),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.primary,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 100),
        itemCount: docs.length,
        itemBuilder: (context, index) {
          final doc = docs[index];
          return HistoryCard(
            document: doc,
            onOpen: () => Navigator.of(context)
                .pushNamed(AppRoutes.preview, arguments: doc),
            onDelete: () => _confirmDelete(context, doc.id, doc.title),
          );
        },
      ),
    );
  }
}
