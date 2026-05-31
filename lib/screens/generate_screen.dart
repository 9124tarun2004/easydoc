import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_colors.dart';
import '../constants/app_routes.dart';
import '../constants/app_text_styles.dart';
import '../providers/auth_provider.dart';
import '../providers/document_provider.dart';
import '../providers/history_provider.dart';
import '../services/gemini_service.dart';
import '../utils/connectivity_helper.dart';
import '../utils/snackbar_helper.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/gradient_button.dart';

// ─────────────────────────────────────────────────────────────────────────────
// FIELD DEFINITION MODEL
// ─────────────────────────────────────────────────────────────────────────────

enum _FieldType { text, multiline, dropdown }

class _FieldDef {
  final String key;
  final String hint;
  final IconData icon;
  final _FieldType type;
  final bool required;
  final List<String>? options; // for dropdown
  final int maxLines;

  const _FieldDef({
    required this.key,
    required this.hint,
    required this.icon,
    this.type = _FieldType.text,
    this.required = true,
    this.options,
    this.maxLines = 1,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// TEMPLATE FIELD DEFINITIONS
// ─────────────────────────────────────────────────────────────────────────────

class _TemplateFields {
  static List<_FieldDef> forTemplate(
      DocumentTemplate t, String letterType) {
    switch (t) {
      case DocumentTemplate.professional:
        return const [
          _FieldDef(key: 'Document Title', hint: 'e.g. Q3 Sales Performance Report', icon: Icons.title_rounded),
          _FieldDef(key: 'Topic', hint: 'e.g. Sales Growth Analysis', icon: Icons.topic_rounded),
          _FieldDef(key: 'Description', hint: 'Describe the document purpose and scope...', icon: Icons.description_outlined, type: _FieldType.multiline, maxLines: 3),
          _FieldDef(key: 'Objective', hint: 'e.g. Analyze Q3 performance and identify growth areas', icon: Icons.flag_rounded),
          _FieldDef(key: 'Target Audience', hint: 'e.g. Senior Management, Board of Directors', icon: Icons.people_rounded),
          _FieldDef(key: 'Keywords', hint: 'e.g. revenue, growth, KPIs, strategy', icon: Icons.label_rounded, required: false),
        ];

      case DocumentTemplate.academic:
        return const [
          _FieldDef(key: 'Assignment Title', hint: 'e.g. Impact of AI on Modern Education', icon: Icons.title_rounded),
          _FieldDef(key: 'Subject', hint: 'e.g. Computer Science / Data Structures', icon: Icons.book_rounded),
          _FieldDef(key: 'Department', hint: 'e.g. Department of Computer Engineering', icon: Icons.account_balance_rounded),
          _FieldDef(key: 'Student Name', hint: 'e.g. John Smith', icon: Icons.person_rounded),
          _FieldDef(key: 'Roll Number', hint: 'e.g. CS2021045', icon: Icons.badge_rounded),
          _FieldDef(key: 'Faculty Name', hint: 'e.g. Prof. Dr. Sarah Johnson', icon: Icons.school_rounded),
          _FieldDef(key: 'Description', hint: 'Describe what the assignment should cover...', icon: Icons.description_outlined, type: _FieldType.multiline, maxLines: 3),
        ];

      case DocumentTemplate.resume:
        return const [
          _FieldDef(key: 'Full Name', hint: 'e.g. John Smith', icon: Icons.person_rounded),
          _FieldDef(key: 'Email', hint: 'e.g. john.smith@email.com', icon: Icons.email_rounded),
          _FieldDef(key: 'Phone Number', hint: 'e.g. +1 (555) 123-4567', icon: Icons.phone_rounded),
          _FieldDef(key: 'Address', hint: 'e.g. New York, NY, USA', icon: Icons.location_on_rounded),
          _FieldDef(key: 'Career Objective', hint: 'e.g. Seeking a software engineering role to leverage my 3 years of Flutter experience...', icon: Icons.flag_rounded, type: _FieldType.multiline, maxLines: 3),
          _FieldDef(key: 'Skills', hint: 'e.g. Flutter, Dart, Firebase, REST APIs, Git', icon: Icons.star_rounded, type: _FieldType.multiline, maxLines: 2),
          _FieldDef(key: 'Education', hint: 'e.g. B.Tech Computer Science, XYZ University, 2020-2024', icon: Icons.school_rounded, type: _FieldType.multiline, maxLines: 2),
          _FieldDef(key: 'Experience', hint: 'e.g. Flutter Developer at ABC Corp (2022-2024): Built 3 production apps...', icon: Icons.work_rounded, type: _FieldType.multiline, maxLines: 3, required: false),
          _FieldDef(key: 'Certifications', hint: 'e.g. Google Associate Android Developer, AWS Cloud Practitioner', icon: Icons.verified_rounded, required: false),
          _FieldDef(key: 'Projects', hint: 'e.g. EasyDoc - AI document generator app with 1000+ downloads', icon: Icons.folder_rounded, type: _FieldType.multiline, maxLines: 2, required: false),
        ];

      case DocumentTemplate.formalLetter:
        if (letterType == 'Informal') {
          return const [
            _FieldDef(key: 'Letter Type', hint: '', icon: Icons.mail_rounded, type: _FieldType.dropdown, options: ['Formal', 'Informal']),
            _FieldDef(key: 'Sender Name', hint: 'e.g. Alex Johnson', icon: Icons.person_rounded),
            _FieldDef(key: 'Receiver Name', hint: 'e.g. Sarah Williams', icon: Icons.person_outline_rounded),
            _FieldDef(key: 'Relationship', hint: 'e.g. Best friend, Cousin, Colleague', icon: Icons.people_rounded),
            _FieldDef(key: 'Topic', hint: 'e.g. Invitation to birthday party', icon: Icons.topic_rounded),
            _FieldDef(key: 'Message Purpose', hint: 'Describe what you want to say in the letter...', icon: Icons.message_rounded, type: _FieldType.multiline, maxLines: 3),
          ];
        }
        return const [
          _FieldDef(key: 'Letter Type', hint: '', icon: Icons.mail_rounded, type: _FieldType.dropdown, options: ['Formal', 'Informal']),
          _FieldDef(key: 'From Name', hint: 'e.g. John Smith', icon: Icons.person_rounded),
          _FieldDef(key: 'From Address', hint: 'e.g. 123 Main St, New York, NY 10001', icon: Icons.location_on_rounded),
          _FieldDef(key: 'To Name', hint: 'e.g. Dr. Emily Brown', icon: Icons.person_outline_rounded),
          _FieldDef(key: 'To Organization', hint: 'e.g. Harvard University, Admissions Office', icon: Icons.business_rounded),
          _FieldDef(key: 'Subject', hint: 'e.g. Application for Research Fellowship', icon: Icons.subject_rounded),
          _FieldDef(key: 'Purpose', hint: 'Describe the purpose and key points of the letter...', icon: Icons.description_outlined, type: _FieldType.multiline, maxLines: 3),
          _FieldDef(key: 'Closing Message', hint: 'e.g. I look forward to your positive response.', icon: Icons.message_rounded, required: false),
        ];

      case DocumentTemplate.projectAbstract:
        return const [
          _FieldDef(key: 'Project Title', hint: 'e.g. Smart Traffic Management Using AI', icon: Icons.title_rounded),
          _FieldDef(key: 'Domain', hint: 'e.g. Artificial Intelligence / IoT / Web Development', icon: Icons.category_rounded),
          _FieldDef(key: 'Problem Statement', hint: 'Describe the problem your project solves...', icon: Icons.report_problem_rounded, type: _FieldType.multiline, maxLines: 3),
          _FieldDef(key: 'Objectives', hint: 'e.g. Reduce traffic congestion by 40%, Improve signal timing...', icon: Icons.flag_rounded, type: _FieldType.multiline, maxLines: 2),
          _FieldDef(key: 'Technologies Used', hint: 'e.g. Python, TensorFlow, Raspberry Pi, OpenCV', icon: Icons.code_rounded),
          _FieldDef(key: 'Expected Outcome', hint: 'e.g. A real-time traffic management system that reduces wait times by 30%...', icon: Icons.emoji_events_rounded, type: _FieldType.multiline, maxLines: 2),
        ];
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TEMPLATE CONFIG (icon, color, subtitle per template)
// ─────────────────────────────────────────────────────────────────────────────

class _TemplateConfig {
  final DocumentTemplate template;
  final IconData icon;
  final Color color;
  final String subtitle;

  const _TemplateConfig({
    required this.template,
    required this.icon,
    required this.color,
    required this.subtitle,
  });
}

const _templateConfigs = [
  _TemplateConfig(
    template: DocumentTemplate.professional,
    icon: Icons.business_center_rounded,
    color: AppColors.primary,
    subtitle: 'Reports & Business Docs',
  ),
  _TemplateConfig(
    template: DocumentTemplate.academic,
    icon: Icons.school_rounded,
    color: AppColors.secondary,
    subtitle: 'Assignments & Papers',
  ),
  _TemplateConfig(
    template: DocumentTemplate.resume,
    icon: Icons.person_rounded,
    color: AppColors.resumeColor,
    subtitle: 'CV & Resume Builder',
  ),
  _TemplateConfig(
    template: DocumentTemplate.formalLetter,
    icon: Icons.mail_rounded,
    color: AppColors.letterColor,
    subtitle: 'Formal & Informal Letters',
  ),
  _TemplateConfig(
    template: DocumentTemplate.projectAbstract,
    icon: Icons.science_rounded,
    color: AppColors.abstractColor,
    subtitle: 'Research & Project Docs',
  ),
];

// ─────────────────────────────────────────────────────────────────────────────
// GENERATE SCREEN
// ─────────────────────────────────────────────────────────────────────────────

class GenerateScreen extends StatefulWidget {
  const GenerateScreen({super.key});

  @override
  State<GenerateScreen> createState() => _GenerateScreenState();
}

class _GenerateScreenState extends State<GenerateScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  DocumentTemplate _selectedTemplate = DocumentTemplate.professional;
  String _letterType = 'Formal'; // only used for formalLetter template

  // Controllers keyed by field name
  final Map<String, TextEditingController> _controllers = {};

  // Preview animation
  late AnimationController _previewAnimController;
  late Animation<double> _previewFade;
  late Animation<Offset> _previewSlide;

  @override
  void initState() {
    super.initState();
    _previewAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _previewFade =
        CurvedAnimation(parent: _previewAnimController, curve: Curves.easeIn);
    _previewSlide = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
        parent: _previewAnimController, curve: Curves.easeOutCubic));

    _initControllers();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final arg = ModalRoute.of(context)?.settings.arguments;
      if (arg is String) {
        final match = _templateConfigs.where(
            (c) => c.template.documentType == arg || c.template.label == arg);
        if (match.isNotEmpty) {
          setState(() => _selectedTemplate = match.first.template);
          _initControllers();
        }
      }
    });
  }

  void _initControllers() {
    // Dispose old controllers
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();

    final fields = _TemplateFields.forTemplate(_selectedTemplate, _letterType);
    for (final f in fields) {
      if (f.type != _FieldType.dropdown) {
        _controllers[f.key] = TextEditingController();
      }
    }
    // Pre-fill Letter Type dropdown value
    if (_selectedTemplate == DocumentTemplate.formalLetter) {
      _controllers['Letter Type'] = TextEditingController(text: _letterType);
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _previewAnimController.dispose();
    super.dispose();
  }

  void _onTemplateChanged(DocumentTemplate t) {
    if (_selectedTemplate == t) return;
    setState(() {
      _selectedTemplate = t;
      _letterType = 'Formal';
    });
    _initControllers();
    _previewAnimController.reset();
    context.read<DocumentProvider>().clearDocument();
  }

  void _onLetterTypeChanged(String type) {
    if (_letterType == type) return;
    setState(() => _letterType = type);
    _initControllers();
  }

  Map<String, String> _collectFields() {
    final fields = _TemplateFields.forTemplate(_selectedTemplate, _letterType);
    final result = <String, String>{};
    for (final f in fields) {
      if (f.type == _FieldType.dropdown) {
        result[f.key] = f.key == 'Letter Type' ? _letterType : '';
      } else {
        result[f.key] = _controllers[f.key]?.text.trim() ?? '';
      }
    }
    return result;
  }

  Future<void> _generate() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final connected = await ConnectivityHelper.isConnected();
    if (!connected && mounted) {
      SnackbarHelper.showError(
          context, 'No internet connection. Please check your network.');
      return;
    }

    final docProvider = context.read<DocumentProvider>();
    final authProvider = context.read<AuthProvider>();
    final historyProvider = context.read<HistoryProvider>();
    final userId = authProvider.user?.uid ?? 'anonymous';

    final success = await docProvider.generateFromFields(
      template: _selectedTemplate,
      fields: _collectFields(),
      userId: userId,
    );

    if (!mounted) return;

    if (success && docProvider.currentDocument != null) {
      historyProvider.addDocument(docProvider.currentDocument!);
      _previewAnimController.forward();
      SnackbarHelper.showSuccess(context, 'Document generated and saved!');
    } else {
      if (docProvider.isQuotaError) {
        _showQuotaErrorDialog();
      } else {
        SnackbarHelper.showError(context,
            docProvider.errorMessage ?? 'Generation failed. Please try again.');
      }
    }
  }

  void _clearFields() {
    for (final c in _controllers.values) {
      c.clear();
    }
    setState(() => _letterType = 'Formal');
    _previewAnimController.reset();
    context.read<DocumentProvider>().clearDocument();
  }

  void _openFullPreview() {
    final doc = context.read<DocumentProvider>().currentDocument;
    if (doc != null) {
      Navigator.of(context).pushNamed(AppRoutes.preview, arguments: doc);
    }
  }

  void _showQuotaErrorDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: AppColors.warning.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.hourglass_top_rounded,
                color: AppColors.warning, size: 20),
          ),
          const SizedBox(width: 12),
          const Text('AI Rate Limit Reached'),
        ]),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('The AI rate limit has been reached.',
              style: AppTextStyles.bodyMedium),
          const SizedBox(height: 10),
          Text('• Wait a few seconds and retry\n• The app will try a different model',
              style: AppTextStyles.bodySmall),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.textSecondary)),
          ),
          ElevatedButton.icon(
            onPressed: () { Navigator.of(ctx).pop(); _generate(); },
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry Now'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  // ─── BUILD ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomAppBar(
        title: 'Generate Document',
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        actions: [
          IconButton(
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.summarizer),
            icon: const Icon(Icons.summarize_rounded, color: AppColors.primary),
            tooltip: 'AI Summarizer',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(isDark),
              const SizedBox(height: 20),
              _buildTemplateSelector(isDark),
              const SizedBox(height: 20),
              _buildDynamicForm(isDark),
              const SizedBox(height: 24),
              _buildButtons(),
              Consumer<DocumentProvider>(
                builder: (_, dp, __) {
                  if (dp.isGenerating) return _buildGeneratingState(isDark);
                  if (!dp.hasDocument) return const SizedBox.shrink();
                  return Column(children: [
                    const SizedBox(height: 28),
                    _buildPreviewCard(dp, isDark),
                  ]);
                },
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  // ─── HEADER ─────────────────────────────────────────────────────────────

  Widget _buildHeader(bool isDark) {
    final cfg = _templateConfigs
        .firstWhere((c) => c.template == _selectedTemplate);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            cfg.color.withOpacity(isDark ? 0.18 : 0.09),
            cfg.color.withOpacity(isDark ? 0.08 : 0.04),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cfg.color.withOpacity(0.25)),
      ),
      child: Row(children: [
        Container(
          width: 46, height: 46,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [cfg.color, cfg.color.withOpacity(0.7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(cfg.icon, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${cfg.template.label} Generator',
                style: AppTextStyles.headingSmall.copyWith(
                  color: isDark ? Colors.white : AppColors.textPrimary,
                )),
            Text(cfg.subtitle,
                style: AppTextStyles.bodySmall.copyWith(
                  color: isDark ? Colors.white54 : AppColors.textSecondary,
                )),
          ],
        )),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: cfg.color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text('AI', style: AppTextStyles.caption.copyWith(
            color: cfg.color, fontWeight: FontWeight.w800,
          )),
        ),
      ]),
    );
  }

  // ─── TEMPLATE SELECTOR ──────────────────────────────────────────────────

  Widget _buildTemplateSelector(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Select Template',
            style: AppTextStyles.labelLarge.copyWith(
              color: isDark ? Colors.white : AppColors.textPrimary,
            )),
        const SizedBox(height: 10),
        SizedBox(
          height: 80,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _templateConfigs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final cfg = _templateConfigs[i];
              final isSelected = _selectedTemplate == cfg.template;
              return GestureDetector(
                onTap: () => _onTemplateChanged(cfg.template),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 110,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? cfg.color
                        : (isDark ? const Color(0xFF1E1E32) : Colors.white),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected
                          ? cfg.color
                          : (isDark ? Colors.white12 : AppColors.border),
                      width: isSelected ? 2 : 1,
                    ),
                    boxShadow: isSelected
                        ? [BoxShadow(
                            color: cfg.color.withOpacity(0.3),
                            blurRadius: 8, offset: const Offset(0, 3))]
                        : [],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(cfg.icon, size: 22,
                          color: isSelected
                              ? Colors.white
                              : cfg.color),
                      const SizedBox(height: 5),
                      Text(cfg.template.label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: AppTextStyles.caption.copyWith(
                            color: isSelected
                                ? Colors.white
                                : (isDark
                                    ? Colors.white70
                                    : AppColors.textPrimary),
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            fontSize: 10,
                          )),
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

  // ─── DYNAMIC FORM ────────────────────────────────────────────────────────

  Widget _buildDynamicForm(bool isDark) {
    final fields =
        _TemplateFields.forTemplate(_selectedTemplate, _letterType);
    final cfg =
        _templateConfigs.firstWhere((c) => c.template == _selectedTemplate);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      child: Container(
        key: ValueKey(_selectedTemplate.label + _letterType),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF8F8FF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? Colors.white12 : AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Form section header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                Container(
                  width: 6, height: 6,
                  decoration: BoxDecoration(
                    color: cfg.color, shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text('${cfg.template.label} Details',
                    style: AppTextStyles.labelLarge.copyWith(
                      color: cfg.color,
                    )),
              ]),
            ),
            const SizedBox(height: 4),
            // Fields
            ...fields.asMap().entries.map((entry) {
              final i = entry.key;
              final f = entry.value;
              return _buildField(f, isDark, cfg.color, i, fields.length);
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildField(
      _FieldDef f, bool isDark, Color accentColor, int index, int total) {
    final isLast = index == total - 1;
    final fieldFill = isDark ? const Color(0xFF1E1E32) : Colors.white;
    final fieldBorder = isDark ? Colors.white12 : AppColors.border;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 10, 12, isLast ? 14 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Label row
          Row(children: [
            Icon(f.icon, size: 14,
                color: isDark ? Colors.white54 : AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(f.key,
                style: AppTextStyles.labelMedium.copyWith(
                  color: isDark ? Colors.white70 : AppColors.textPrimary,
                )),
            if (!f.required)
              Text(' (optional)',
                  style: AppTextStyles.caption.copyWith(
                    color: isDark ? Colors.white38 : AppColors.textHint,
                  )),
          ]),
          const SizedBox(height: 6),

          // Dropdown field
          if (f.type == _FieldType.dropdown && f.key == 'Letter Type')
            _buildLetterTypeToggle(isDark, accentColor)

          // Text / Multiline field
          else
            TextFormField(
              controller: _controllers[f.key],
              maxLines: f.maxLines,
              style: AppTextStyles.bodyMedium.copyWith(
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
              validator: f.required
                  ? (v) => (v == null || v.trim().isEmpty)
                      ? '${f.key} is required'
                      : null
                  : null,
              decoration: InputDecoration(
                hintText: f.hint,
                hintStyle: AppTextStyles.bodySmall.copyWith(
                  color: isDark ? Colors.white30 : AppColors.textHint,
                ),
                filled: true,
                fillColor: fieldFill,
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: fieldBorder)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: fieldBorder)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: accentColor, width: 2)),
                errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                        color: AppColors.error, width: 1.5)),
                focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                        color: AppColors.error, width: 2)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLetterTypeToggle(bool isDark, Color accentColor) {
    return Row(children: ['Formal', 'Informal'].map((type) {
      final isSelected = _letterType == type;
      return Padding(
        padding: const EdgeInsets.only(right: 10),
        child: GestureDetector(
          onTap: () => _onLetterTypeChanged(type),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected
                  ? accentColor
                  : (isDark ? const Color(0xFF1E1E32) : Colors.white),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isSelected
                    ? accentColor
                    : (isDark ? Colors.white12 : AppColors.border),
              ),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(
                type == 'Formal'
                    ? Icons.business_rounded
                    : Icons.chat_bubble_outline_rounded,
                size: 15,
                color: isSelected
                    ? Colors.white
                    : (isDark ? Colors.white54 : AppColors.textSecondary),
              ),
              const SizedBox(width: 6),
              Text(type,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: isSelected
                        ? Colors.white
                        : (isDark ? Colors.white70 : AppColors.textPrimary),
                    fontWeight: isSelected
                        ? FontWeight.w700
                        : FontWeight.w500,
                  )),
            ]),
          ),
        ),
      );
    }).toList());
  }

  // ─── BUTTONS ────────────────────────────────────────────────────────────

  Widget _buildButtons() {
    final cfg =
        _templateConfigs.firstWhere((c) => c.template == _selectedTemplate);
    return Consumer<DocumentProvider>(
      builder: (_, dp, __) => Column(children: [
        GradientButton(
          text: dp.isGenerating
              ? 'Generating with AI...'
              : 'Generate ${_selectedTemplate.label}',
          onPressed: _generate,
          isLoading: dp.isGenerating,
          icon: dp.isGenerating ? null : Icons.auto_awesome_rounded,
          gradientColors: [cfg.color, cfg.color.withOpacity(0.75)],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: dp.isGenerating ? null : _clearFields,
            icon: const Icon(Icons.clear_rounded, size: 16),
            label: const Text('Clear All Fields'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ]),
    );
  }

  // ─── GENERATING STATE ────────────────────────────────────────────────────

  Widget _buildGeneratingState(bool isDark) {
    final cfg =
        _templateConfigs.firstWhere((c) => c.template == _selectedTemplate);
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E32) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cfg.color.withOpacity(0.2)),
          boxShadow: [
            BoxShadow(
              color: cfg.color.withOpacity(isDark ? 0.1 : 0.06),
              blurRadius: 12, offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(children: [
          SizedBox(
            width: 56, height: 56,
            child: Stack(alignment: Alignment.center, children: [
              CircularProgressIndicator(
                color: cfg.color,
                strokeWidth: 3,
                backgroundColor: cfg.color.withOpacity(0.12),
              ),
              Icon(cfg.icon, color: cfg.color, size: 22),
            ]),
          ),
          const SizedBox(height: 16),
          Text('AI is crafting your ${_selectedTemplate.label}...',
              style: AppTextStyles.headingSmall.copyWith(
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
              textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(cfg.subtitle,
              style: AppTextStyles.bodySmall.copyWith(
                color: isDark ? Colors.white54 : AppColors.textSecondary,
              ),
              textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _stepDot(Icons.wifi_rounded, 'Connecting', cfg.color, isDark),
            _stepLine(isDark),
            _stepDot(Icons.auto_awesome_rounded, 'Generating', cfg.color, isDark),
            _stepLine(isDark),
            _stepDot(Icons.cloud_upload_rounded, 'Saving', cfg.color, isDark),
          ]),
          const SizedBox(height: 14),
          Text('This may take 10–30 seconds.\nDo not close the screen.',
              style: AppTextStyles.caption.copyWith(
                color: isDark ? Colors.white38 : AppColors.textHint,
                height: 1.5,
              ),
              textAlign: TextAlign.center),
        ]),
      ),
    );
  }

  Widget _stepDot(IconData icon, String label, Color color, bool isDark) {
    return Column(children: [
      Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: color.withOpacity(0.12), shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 15),
      ),
      const SizedBox(height: 4),
      Text(label, style: AppTextStyles.caption.copyWith(
        color: color, fontWeight: FontWeight.w600,
      )),
    ]);
  }

  Widget _stepLine(bool isDark) => Container(
        width: 24, height: 1,
        color: isDark ? Colors.white12 : AppColors.border,
      );

  // ─── PREVIEW CARD ────────────────────────────────────────────────────────

  Widget _buildPreviewCard(DocumentProvider dp, bool isDark) {
    final doc = dp.currentDocument!;
    final cfg =
        _templateConfigs.firstWhere((c) => c.template == _selectedTemplate);
    final cardColor = isDark ? const Color(0xFF1E1E32) : Colors.white;

    return FadeTransition(
      opacity: _previewFade,
      child: SlideTransition(
        position: _previewSlide,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.preview_rounded, color: cfg.color, size: 20),
            const SizedBox(width: 8),
            Text('AI Generated Preview',
                style: AppTextStyles.headingSmall.copyWith(
                  color: isDark ? Colors.white : AppColors.textPrimary,
                )),
          ]),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cfg.color.withOpacity(0.2)),
              boxShadow: [
                BoxShadow(
                  color: cfg.color.withOpacity(isDark ? 0.1 : 0.08),
                  blurRadius: 12, offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  _badge('✨ AI Generated', cfg.color),
                  const SizedBox(width: 8),
                  _badge(cfg.template.label, cfg.color.withOpacity(0.7)),
                ]),
                const SizedBox(height: 14),
                Text(doc.title,
                    style: AppTextStyles.headingMedium.copyWith(
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    )),
                const SizedBox(height: 4),
                Text(doc.topic,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: cfg.color, fontWeight: FontWeight.w500,
                    )),
                Divider(height: 24,
                    color: isDark ? Colors.white12 : AppColors.border),
                Text(
                  doc.content.length > 350
                      ? '${doc.content.substring(0, 350)}...'
                      : doc.content,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: isDark ? Colors.white70 : AppColors.textPrimary,
                  ),
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 16),
                Row(children: [
                  _statChip(Icons.article_rounded,
                      '~${doc.wordCount} words', isDark),
                  const SizedBox(width: 8),
                  _statChip(Icons.check_circle_outline_rounded,
                      'Saved', isDark),
                ]),
                const SizedBox(height: 16),
                GradientButton(
                  text: 'View Full Document',
                  onPressed: _openFullPreview,
                  height: 46,
                  icon: Icons.open_in_new_rounded,
                  gradientColors: [cfg.color, cfg.color.withOpacity(0.75)],
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(text,
          style: AppTextStyles.caption.copyWith(
            color: color, fontWeight: FontWeight.w700,
          )),
    );
  }

  Widget _statChip(IconData icon, String label, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? Colors.white12 : AppColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
            color: isDark ? Colors.white12 : AppColors.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13,
            color: isDark ? Colors.white54 : AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(label,
            style: AppTextStyles.caption.copyWith(
              color: isDark ? Colors.white54 : AppColors.textSecondary,
            )),
      ]),
    );
  }
}
