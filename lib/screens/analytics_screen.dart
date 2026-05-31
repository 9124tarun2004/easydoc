import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import '../providers/analytics_provider.dart';
import '../providers/history_provider.dart';
import '../widgets/custom_app_bar.dart';

/// Analytics dashboard — shows document stats, type breakdown,
/// and recent activity. Data is derived from HistoryProvider.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim =
        CurvedAnimation(parent: _animController, curve: Curves.easeIn);
    _animController.forward();

    // Sync analytics with current history
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final docs = context.read<HistoryProvider>().allDocuments;
      context.read<AnalyticsProvider>().updateDocuments(docs);
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppBar(
        title: 'Analytics',
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      ),
      body: Consumer<AnalyticsProvider>(
        builder: (_, analytics, __) {
          return FadeTransition(
            opacity: _fadeAnim,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSummaryCards(analytics),
                  const SizedBox(height: 28),
                  _buildTypeBreakdown(analytics, isDark),
                  const SizedBox(height: 28),
                  _buildRecentActivity(analytics, isDark),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ─── Summary Cards ────────────────────────────────────────────────────────

  Widget _buildSummaryCards(AnalyticsProvider analytics) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Overview', style: AppTextStyles.headingMedium.copyWith(
          color: isDark ? Colors.white : AppColors.textPrimary,
        )),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _statCard(
                icon: Icons.description_rounded,
                label: 'Total Documents',
                value: analytics.totalDocuments.toString(),
                color: AppColors.primary,
                gradient: AppColors.primaryGradient,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _statCard(
                icon: Icons.calendar_today_rounded,
                label: 'This Month',
                value: analytics.thisMonthCount.toString(),
                color: AppColors.secondary,
                gradient: const LinearGradient(
                  colors: [Color(0xFF00D4AA), Color(0xFF00A882)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _statCard(
                icon: Icons.star_rounded,
                label: 'Most Used',
                value: analytics.mostUsedType,
                color: AppColors.warning,
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFA726), Color(0xFFFF8F00)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                smallText: true,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _statCard(
                icon: Icons.article_rounded,
                label: 'Words Generated',
                value: _formatNumber(analytics.totalWordsGenerated),
                color: AppColors.abstractColor,
                gradient: const LinearGradient(
                  colors: [Color(0xFF42A5F5), Color(0xFF1E88E5)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    required LinearGradient gradient,
    bool smallText = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: smallText
                ? AppTextStyles.headingSmall.copyWith(color: Colors.white)
                : AppTextStyles.headingLarge.copyWith(color: Colors.white),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: Colors.white.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Type Breakdown ───────────────────────────────────────────────────────

  Widget _buildTypeBreakdown(AnalyticsProvider analytics, bool isDark) {
    final breakdown = analytics.typeBreakdown;
    final total = analytics.totalDocuments;

    if (breakdown.isEmpty) {
      return const SizedBox.shrink();
    }

    final typeColors = {
      'Assignment': AppColors.assignmentColor,
      'Report': AppColors.reportColor,
      'Resume': AppColors.resumeColor,
      'Letter': AppColors.letterColor,
      'Project Abstract': AppColors.abstractColor,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Document Breakdown', style: AppTextStyles.headingMedium.copyWith(
          color: isDark ? Colors.white : AppColors.textPrimary,
        )),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E32) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.3 : 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: breakdown.entries.map((entry) {
              final color =
                  typeColors[entry.key] ?? AppColors.primary;
              final pct = total > 0 ? entry.value / total : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(entry.key,
                            style: AppTextStyles.labelMedium.copyWith(
                                color: isDark ? Colors.white : AppColors.textPrimary)),
                        Text(
                          '${entry.value} (${(pct * 100).toStringAsFixed(0)}%)',
                          style: AppTextStyles.caption.copyWith(
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : AppColors.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: pct,
                        backgroundColor: color.withOpacity(0.12),
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                        minHeight: 8,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ─── Recent Activity ──────────────────────────────────────────────────────

  Widget _buildRecentActivity(AnalyticsProvider analytics, bool isDark) {
    final recent = analytics.recentActivity;
    if (recent.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Recent Activity', style: AppTextStyles.headingMedium.copyWith(
          color: isDark ? Colors.white : AppColors.textPrimary,
        )),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E32) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.3 : 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: recent.asMap().entries.map((entry) {
              final i = entry.key;
              final doc = entry.value;
              return Column(
                children: [
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 4),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.description_rounded,
                          color: AppColors.primary, size: 20),
                    ),
                    title: Text(
                      doc.title,
                      style: AppTextStyles.labelLarge.copyWith(
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${doc.documentType} • ${doc.formattedDate}',
                      style: AppTextStyles.caption.copyWith(
                        color: isDark ? Colors.white54 : AppColors.textSecondary,
                      ),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.success.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '~${doc.wordCount}w',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  if (i < recent.length - 1)
                    Divider(
                      height: 1,
                      indent: 72,
                      endIndent: 16,
                      color: isDark ? Colors.white12 : AppColors.border,
                    ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  String _formatNumber(int n) {
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
    return n.toString();
  }
}
