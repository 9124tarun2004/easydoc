/// General app-wide constants for EasyDoc
class AppConstants {
  AppConstants._();

  // App info
  static const String appName = 'EasyDoc';
  static const String appTagline = 'Automated AI Report and Document Generator';
  static const String appVersion = '1.0.0';

  // Spacing
  static const double spacingXS = 4.0;
  static const double spacingSM = 8.0;
  static const double spacingMD = 16.0;
  static const double spacingLG = 24.0;
  static const double spacingXL = 32.0;
  static const double spacingXXL = 48.0;

  // Border radius
  static const double radiusSM = 8.0;
  static const double radiusMD = 12.0;
  static const double radiusLG = 16.0;
  static const double radiusXL = 24.0;
  static const double radiusRound = 50.0;

  // Card elevation
  static const double elevationSM = 2.0;
  static const double elevationMD = 4.0;
  static const double elevationLG = 8.0;

  // Animation durations (milliseconds)
  static const int animFast = 200;
  static const int animNormal = 350;
  static const int animSlow = 600;
  static const int splashDuration = 3000;

  // Document types
  static const String typeAssignment = 'Assignment';
  static const String typeReport = 'Report';
  static const String typeResume = 'Resume';
  static const String typeLetter = 'Letter';
  static const String typeAbstract = 'Project Abstract';

  static const List<String> documentTypes = [
    typeAssignment,
    typeReport,
    typeResume,
    typeLetter,
    typeAbstract,
  ];
}
