import 'package:flutter/material.dart';

/// Model for onboarding page data
class OnboardingModel {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const OnboardingModel({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}

/// Static onboarding pages data
class OnboardingData {
  static const List<OnboardingModel> pages = [
    OnboardingModel(
      title: 'AI Document Generation',
      subtitle:
          'Generate professional reports, assignments, resumes, and more in seconds using the power of artificial intelligence.',
      icon: Icons.auto_awesome_rounded,
      color: Color(0xFF6C63FF),
    ),
    OnboardingModel(
      title: 'Fast PDF Creation',
      subtitle:
          'Instantly export your AI-generated documents as polished, ready-to-share PDF files with a single tap.',
      icon: Icons.picture_as_pdf_rounded,
      color: Color(0xFF00D4AA),
    ),
    OnboardingModel(
      title: 'Save Time with Automation',
      subtitle:
          'Stop spending hours writing documents manually. Let EasyDoc handle the heavy lifting so you can focus on what matters.',
      icon: Icons.rocket_launch_rounded,
      color: Color(0xFFFF6B6B),
    ),
  ];
}
