import 'package:flutter/material.dart';

/// Model for document type cards on the home dashboard
class DocumentTypeModel {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final Color lightColor;

  const DocumentTypeModel({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.lightColor,
  });
}

/// Static list of document types shown on the dashboard
class DocumentTypes {
  static const List<DocumentTypeModel> types = [
    DocumentTypeModel(
      title: 'Assignment',
      description: 'Academic assignments & homework',
      icon: Icons.assignment_rounded,
      color: Color(0xFF6C63FF),
      lightColor: Color(0xFFEEEDFF),
    ),
    DocumentTypeModel(
      title: 'Report',
      description: 'Professional reports & analysis',
      icon: Icons.bar_chart_rounded,
      color: Color(0xFF00D4AA),
      lightColor: Color(0xFFE0FAF5),
    ),
    DocumentTypeModel(
      title: 'Resume',
      description: 'Modern CV & resume builder',
      icon: Icons.person_rounded,
      color: Color(0xFFFF6B6B),
      lightColor: Color(0xFFFFEEEE),
    ),
    DocumentTypeModel(
      title: 'Letter',
      description: 'Cover letters & formal letters',
      icon: Icons.mail_rounded,
      color: Color(0xFFFFA726),
      lightColor: Color(0xFFFFF3E0),
    ),
    DocumentTypeModel(
      title: 'Project Abstract',
      description: 'Research & project summaries',
      icon: Icons.science_rounded,
      color: Color(0xFF42A5F5),
      lightColor: Color(0xFFE3F2FD),
    ),
  ];
}
