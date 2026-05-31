import 'package:flutter/material.dart';
import '../constants/app_text_styles.dart';
import '../models/document_type_model.dart';

/// Reusable card widget for document type selection on the dashboard
class DocumentTypeCard extends StatefulWidget {
  final DocumentTypeModel model;
  final VoidCallback onTap;

  const DocumentTypeCard({
    super.key,
    required this.model,
    required this.onTap,
  });

  @override
  State<DocumentTypeCard> createState() => _DocumentTypeCardState();
}

class _DocumentTypeCardState extends State<DocumentTypeCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      lowerBound: 0.94,
      upperBound: 1.0,
    )..value = 1.0;
    _scaleAnim = _controller;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTapDown: (_) => _controller.reverse(),
      onTapUp: (_) {
        _controller.forward();
        widget.onTap();
      },
      onTapCancel: () => _controller.forward(),
      child: ScaleTransition(
        scale: _scaleAnim,
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E32) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: isDark
                ? Border.all(color: Colors.white12)
                : null,
            boxShadow: [
              BoxShadow(
                color: widget.model.color.withOpacity(isDark ? 0.05 : 0.10),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon container
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: widget.model.lightColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    widget.model.icon,
                    color: widget.model.color,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.model.title,
                  style: AppTextStyles.headingSmall.copyWith(
                    color: isDark ? Colors.white : null,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  widget.model.description,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: isDark ? Colors.white54 : null,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
