import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_colors.dart';
import '../constants/app_constants.dart';
import '../constants/app_routes.dart';
import '../constants/app_text_styles.dart';
import '../providers/auth_provider.dart';
import '../providers/history_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/custom_app_bar.dart';

/// Settings screen — dark mode toggle and about section only.
/// Notifications and Language sections removed.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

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
    super.dispose();
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.error.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.logout_rounded,
                  color: AppColors.error, size: 20),
            ),
            const SizedBox(width: 12),
            Text('Sign Out', style: AppTextStyles.headingSmall),
          ],
        ),
        content: Text(
          'Are you sure you want to sign out of EasyDoc?',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel',
                style: AppTextStyles.labelLarge
                    .copyWith(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      context.read<HistoryProvider>().clear();
      await context.read<AuthProvider>().logout();
      if (mounted) {
        Navigator.of(context).pushReplacementNamed(AppRoutes.login);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isStandalone =
        ModalRoute.of(context)?.settings.name == '/settings';
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: isStandalone
          ? CustomAppBar(
              title: 'Settings',
              backgroundColor: theme.scaffoldBackgroundColor,
            )
          : null,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isStandalone) ...[
                  Text(
                    'Settings',
                    style: AppTextStyles.displayMedium.copyWith(
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Customize your EasyDoc experience',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: isDark
                          ? Colors.white54
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                _buildAppearanceSection(isDark),
                const SizedBox(height: 20),
                _buildAboutSection(isDark),
                const SizedBox(height: 20),
                _buildSignOutSection(isDark),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Appearance ───────────────────────────────────────────────────────────

  Widget _buildAppearanceSection(bool isDark) {
    return _buildSection(
      'APPEARANCE',
      isDark,
      [
        Consumer<ThemeProvider>(
          builder: (_, themeProvider, __) => _buildSwitchTile(
            icon: themeProvider.isDarkMode
                ? Icons.dark_mode_rounded
                : Icons.light_mode_rounded,
            iconColor: const Color(0xFF6C63FF),
            title: 'Dark Mode',
            subtitle: themeProvider.isDarkMode
                ? 'Dark theme is on'
                : 'Light theme is on',
            value: themeProvider.isDarkMode,
            isDark: isDark,
            onChanged: (v) => themeProvider.toggleTheme(v),
          ),
        ),
      ],
    );
  }

  // ─── Sign Out ─────────────────────────────────────────────────────────────

  Widget _buildSignOutSection(bool isDark) {
    return _buildSection(
      'ACCOUNT',
      isDark,
      [
        ListTile(
          onTap: _logout,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.error.withOpacity(0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.logout_rounded,
                color: AppColors.error, size: 20),
          ),
          title: Text(
            'Sign Out',
            style: AppTextStyles.labelLarge.copyWith(
              color: AppColors.error,
            ),
          ),
          subtitle: Text(
            'Sign out of your account',
            style: AppTextStyles.bodySmall.copyWith(
              color: isDark ? Colors.white54 : AppColors.textSecondary,
            ),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: AppColors.error.withOpacity(0.5),
          ),
        ),
      ],
    );
  }

  // ─── About ────────────────────────────────────────────────────────────────

  Widget _buildAboutSection(bool isDark) {
    return _buildSection(
      'ABOUT',
      isDark,
      [
        _buildNavTile(
          icon: Icons.privacy_tip_outlined,
          iconColor: const Color(0xFF42A5F5),
          title: 'Privacy Policy',
          subtitle: 'Read our privacy policy',
          isDark: isDark,
          onTap: () => _showInfoSheet(
            context,
            'Privacy Policy',
            'EasyDoc respects your privacy. We do not collect or share your personal data without consent. Documents are stored securely in Firebase Firestore and are only accessible to you.',
          ),
        ),
        _dividerLine(isDark),
        _buildNavTile(
          icon: Icons.help_outline_rounded,
          iconColor: const Color(0xFF00D4AA),
          title: 'Help & Support',
          subtitle: 'Get help with EasyDoc',
          isDark: isDark,
          onTap: () => _showInfoSheet(
            context,
            'Help & Support',
            'For support, contact us at support@easydoc.app. We typically respond within 24 hours.',
          ),
        ),
        _dividerLine(isDark),
        _buildNavTile(
          icon: Icons.info_outline_rounded,
          iconColor: const Color(0xFFFF6B6B),
          title: 'App Version',
          subtitle: 'Version ${AppConstants.appVersion}',
          isDark: isDark,
          onTap: null,
          showArrow: false,
        ),
      ],
    );
  }

  // ─── Shared Builders ──────────────────────────────────────────────────────

  Widget _buildSection(String title, bool isDark, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            title,
            style: AppTextStyles.labelLarge.copyWith(
              color: AppColors.textSecondary,
              fontSize: 12,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E32) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required bool isDark,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: AppTextStyles.labelLarge.copyWith(
          color: isDark ? Colors.white : AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: AppTextStyles.bodySmall.copyWith(
          color: isDark ? Colors.white54 : AppColors.textSecondary,
        ),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: AppColors.primary,
        inactiveThumbColor:
            isDark ? Colors.white54 : Colors.grey.shade400,
        inactiveTrackColor:
            isDark ? Colors.white12 : Colors.grey.shade200,
      ),
    );
  }

  Widget _buildNavTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool isDark,
    required VoidCallback? onTap,
    bool showArrow = true,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: AppTextStyles.labelLarge.copyWith(
          color: isDark ? Colors.white : AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: AppTextStyles.bodySmall.copyWith(
          color: isDark ? Colors.white54 : AppColors.textSecondary,
        ),
      ),
      trailing: showArrow
          ? Icon(
              Icons.chevron_right_rounded,
              color: isDark ? Colors.white38 : AppColors.textHint,
            )
          : null,
    );
  }

  Widget _dividerLine(bool isDark) => Divider(
        height: 1,
        indent: 72,
        endIndent: 16,
        color: isDark ? Colors.white12 : AppColors.border,
      );

  void _showInfoSheet(
      BuildContext context, String title, String content) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E1E32) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: AppTextStyles.headingMedium.copyWith(
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              content,
              style: AppTextStyles.bodyLarge.copyWith(
                color: isDark ? Colors.white70 : AppColors.textSecondary,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text('Got it', style: AppTextStyles.buttonMedium),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
