# EasyDoc — Release Notes

## v1.0.0 (Production Release)

### Features
- AI document generation powered by Gemini 1.5 Flash
- 5 document types: Assignment, Report, Resume, Letter, Project Abstract
- 4 template styles: Professional, Academic, Resume, Formal Letter
- Voice input for topic and description fields
- AI Text Summarizer with save-to-history
- PDF generation and sharing via system share sheet
- Firebase Authentication (Email/Password + Google Sign-In)
- Cloud Firestore with offline persistence
- Real-time document history with search, filter, and sort
- Analytics dashboard with document breakdown
- Dark mode with persistence
- Onboarding flow (shown once)

### Technical
- Flutter 3.41 / Dart 3.4
- Firebase Auth + Firestore + Analytics
- Gemini AI (google_generative_ai)
- Provider state management
- ProGuard minification enabled for release
- Split APKs: ~22MB (arm64), ~24MB (arm64-v8a)

### APK Outputs
- `app-release.apk` — Universal (60.9MB)
- `app-arm64-v8a-release.apk` — Modern Android (24.3MB) ← recommended
- `app-armeabi-v7a-release.apk` — Older Android (22.4MB)
- `app-x86_64-release.apk` — Emulator/x86 (25.6MB)

### Before Publishing to Play Store
1. Replace `assets/images/easydoc_logo.png` with your real logo (512x512 PNG)
2. Create a release keystore and update `build.gradle.kts` signingConfigs
3. Set `GEMINI_API_KEY` via environment variable instead of hardcoding
4. Run `dart run flutter_launcher_icons` after replacing the logo
5. Run `dart run flutter_native_splash:create` after replacing the logo
6. Deploy `firestore.rules` to Firebase Console
