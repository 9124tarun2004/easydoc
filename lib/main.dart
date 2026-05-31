import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'constants/app_routes.dart';
import 'firebase_options.dart';
import 'providers/analytics_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/document_provider.dart';
import 'providers/history_provider.dart';
import 'providers/locale_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/analytics_screen.dart';
import 'screens/edit_document_screen.dart';
import 'screens/generate_screen.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/preview_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/summarizer_screen.dart';
import 'utils/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Enable Firestore offline persistence
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => DocumentProvider()),
        ChangeNotifierProvider(create: (_) => HistoryProvider()),
        ChangeNotifierProvider(create: (_) => AnalyticsProvider()),
      ],
      child: const EasyDocApp(),
    ),
  );
}

class EasyDocApp extends StatelessWidget {
  const EasyDocApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Listen to BOTH theme and locale providers
    return Consumer2<ThemeProvider, LocaleProvider>(
      builder: (_, themeProvider, localeProvider, __) {
        return MaterialApp(
          title: 'EasyDoc',
          debugShowCheckedModeBanner: false,

          // ── Theme ──────────────────────────────────────────────────────
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeProvider.themeMode,

          // ── Locale ─────────────────────────────────────────────────────
          locale: localeProvider.locale,
          // Required delegates — provide MaterialLocalizations,
          // CupertinoLocalizations, and WidgetsLocalizations for all locales
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('en'),
            Locale('es'),
            Locale('fr'),
            Locale('de'),
            Locale('ar'),
            Locale('hi'),
          ],
          localeResolutionCallback: (deviceLocale, supportedLocales) {
            // Use the user-selected locale; fall back to English
            for (final supported in supportedLocales) {
              if (supported.languageCode ==
                  localeProvider.locale.languageCode) {
                return supported;
              }
            }
            return const Locale('en');
          },

          initialRoute: AppRoutes.splash,

          routes: {
            AppRoutes.splash: (_) => const SplashScreen(),
            AppRoutes.onboarding: (_) => const OnboardingScreen(),
            AppRoutes.login: (_) => const LoginScreen(),
            AppRoutes.signup: (_) => const SignupScreen(),
            AppRoutes.home: (_) => const HomeScreen(),
            AppRoutes.generate: (_) => const GenerateScreen(),
            AppRoutes.preview: (_) => const PreviewScreen(),
            AppRoutes.history: (_) => const HistoryScreen(),
            AppRoutes.profile: (_) => const ProfileScreen(),
            AppRoutes.settings: (_) => const SettingsScreen(),
            AppRoutes.summarizer: (_) => const SummarizerScreen(),
            AppRoutes.analytics: (_) => const AnalyticsScreen(),
            AppRoutes.editDocument: (_) => const EditDocumentScreen(),
          },

          onGenerateRoute: (settings) {
            final builders = <String, WidgetBuilder>{
              AppRoutes.splash: (_) => const SplashScreen(),
              AppRoutes.onboarding: (_) => const OnboardingScreen(),
              AppRoutes.login: (_) => const LoginScreen(),
              AppRoutes.signup: (_) => const SignupScreen(),
              AppRoutes.home: (_) => const HomeScreen(),
              AppRoutes.generate: (_) => const GenerateScreen(),
              AppRoutes.preview: (_) => const PreviewScreen(),
              AppRoutes.history: (_) => const HistoryScreen(),
              AppRoutes.profile: (_) => const ProfileScreen(),
              AppRoutes.settings: (_) => const SettingsScreen(),
              AppRoutes.summarizer: (_) => const SummarizerScreen(),
              AppRoutes.analytics: (_) => const AnalyticsScreen(),
            };

            final builder = builders[settings.name];
            if (builder == null) return null;

            return PageRouteBuilder(
              settings: settings,
              pageBuilder: (ctx, _, __) => builder(ctx),
              transitionsBuilder: (ctx, animation, _, child) {
                const begin = Offset(0.0, 0.04);
                const end = Offset.zero;
                final tween = Tween(begin: begin, end: end)
                    .chain(CurveTween(curve: Curves.easeOutCubic));
                return SlideTransition(
                  position: animation.drive(tween),
                  child: FadeTransition(
                    opacity: CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeIn,
                    ),
                    child: child,
                  ),
                );
              },
              transitionDuration: const Duration(milliseconds: 350),
            );
          },
        );
      },
    );
  }
}
