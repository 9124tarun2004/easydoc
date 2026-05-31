import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import 'gradient_button.dart';

/// Enum for the different empty state types in EasyDoc.
enum EmptyStateType {
  noHistory,
  noInternet,
  aiError,
  noSearchResults,
  noSummaries,
}

/// A polished, reusable empty state widget with icon illustration,
/// title, subtitle, and optional action button.
class EmptyStateWidget extends StatefulWidget {
  final EmptyStateType type;
  final String? customTitle;
  final String? customSubtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateWidget({
    super.key,
    required this.type,
    this.customTitle,
    this.customSubtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  State<EmptyStateWidget> createState() => _EmptyStateWidgetState();
}

class _EmptyStateWidgetState extends State<EmptyStateWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim =
        CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  _EmptyStateConfig get _config {
    switch (widget.type) {
      case EmptyStateType.noHistory:
        return _EmptyStateConfig(
          icon: Icons.history_edu_rounded,
          color: AppColors.primary,
          title: 'No Documents Yet',
          subtitle:
              'Your generated documents will appear here.\nTap + to create your first document.',
        );
      case EmptyStateType.noInternet:
        return _EmptyStateConfig(
          icon: Icons.wifi_off_rounded,
          color: AppColors.warning,
          title: 'No Internet Connection',
          subtitle:
              'Please check your network settings and try again.',
        );
      case EmptyStateType.aiError:
        return _EmptyStateConfig(
          icon: Icons.smart_toy_outlined,
          color: AppColors.error,
          title: 'AI Generation Failed',
          subtitle:
              'The AI service is temporarily unavailable.\nPlease check your API key or try again later.',
        );
      case EmptyStateType.noSearchResults:
        return _EmptyStateConfig(
          icon: Icons.search_off_rounded,
          color: AppColors.secondary,
          title: 'No Results Found',
          subtitle:
              'No documents match your search.\nTry different keywords or clear the filter.',
        );
      case EmptyStateType.noSummaries:
        return _EmptyStateConfig(
          icon: Icons.summarize_outlined,
          color: AppColors.abstractColor,
          title: 'No Summaries Yet',
          subtitle:
              'Paste any long text above and tap\n"Summarize with AI" to get started.',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    final title = widget.customTitle ?? config.title;
    final subtitle = widget.customSubtitle ?? config.subtitle;

    return FadeTransition(
      opacity: _fadeAnim,
      child: SlideTransition(
        position: _slideAnim,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Layered circle illustration
                Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    color: config.color.withOpacity(0.06),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        color: config.color.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        config.icon,
                        size: 44,
                        color: config.color,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  title,
                  style: AppTextStyles.headingMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  subtitle,
                  style: AppTextStyles.bodyMedium.copyWith(height: 1.6),
                  textAlign: TextAlign.center,
                ),
                if (widget.onAction != null && widget.actionLabel != null) ...[
                  const SizedBox(height: 28),
                  GradientButton(
                    text: widget.actionLabel!,
                    onPressed: widget.onAction!,
                    width: 200,
                    height: 46,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyStateConfig {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _EmptyStateConfig({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });
}
