import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import '../services/gemini_service.dart';

/// Horizontal scrollable template selector for the Generate screen.
/// Each chip represents a DocumentTemplate that changes the AI prompt style.
class TemplateSelector extends StatelessWidget {
  final DocumentTemplate selectedTemplate;
  final ValueChanged<DocumentTemplate> onSelected;

  const TemplateSelector({
    super.key,
    required this.selectedTemplate,
    required this.onSelected,
  });

  static const _templates = [
    (DocumentTemplate.professional, Icons.business_center_rounded, 'Professional'),
    (DocumentTemplate.academic, Icons.school_rounded, 'Academic'),
    (DocumentTemplate.resume, Icons.person_rounded, 'Resume'),
    (DocumentTemplate.formalLetter, Icons.mail_rounded, 'Formal Letter'),
    (DocumentTemplate.projectAbstract, Icons.science_rounded, 'Project Abstract'),
  ];

  static const _colors = [
    AppColors.primary,
    AppColors.secondary,
    AppColors.resumeColor,
    AppColors.letterColor,
    AppColors.abstractColor,
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Template Style', style: AppTextStyles.labelLarge),
        const SizedBox(height: 10),
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _templates.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final (template, icon, label) = _templates[i];
              final color = _colors[i];
              final isSelected = selectedTemplate == template;

              return GestureDetector(
                onTap: () => onSelected(template),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected ? color : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected ? color : AppColors.border,
                      width: isSelected ? 2 : 1,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: color.withOpacity(0.25),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            )
                          ]
                        : [],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icon,
                        size: 18,
                        color: isSelected ? Colors.white : color,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        label,
                        style: AppTextStyles.labelMedium.copyWith(
                          color: isSelected
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
