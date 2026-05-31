# EasyDoc – Automated AI Report and Document Generator

A fully functional Flutter app powered by **Gemini AI**, **Firebase Auth**, **Cloud Firestore**, and **Provider** state management.

---

## Quick Setup (5 Steps)

### Step 1 — Scaffold the Flutter project

```bash
cd e:\Easydoc
flutter create . --project-name easydoc --org com.example
```

This generates `android/`, `ios/`, `web/` etc. without overwriting your `lib/`.

### Step 2 — Install dependencies

```bash
flutter pub get
```

### Step 3 — Configure Firebase

Install the FlutterFire CLI and configure your project:

```bash
dart pub global activate flutterfire_cli
firebase login
flutterfire configure
```

This replaces `lib/firebase_options.dart` with your real credentials.

Then in the **Firebase Console**:
- Enable **Email/Password** authentication
- Create a **Cloud Firestore** database (start in test mode, then apply `firestore.rules`)

### Step 4 — Add your Gemini API key

Open `lib/services/gemini_service.dart` and replace:

```dart
static const String _apiKey = 'YOUR_GEMINI_API_KEY_HERE';
```

Get a free key at: https://aistudio.google.com/app/apikey

### Step 5 — Run the app

```bash
flutter run
```

---

## Project Structure

```
lib/
├── constants/
│   ├── app_colors.dart          # Color palette & gradients
│   ├── app_constants.dart       # Spacing, durations, document types
│   ├── app_routes.dart          # Named route strings
│   └── app_text_styles.dart     # Poppins + Inter typography
│
├── models/
│   ├── document_model.dart      # DocumentModel + Firestore serialization
│   ├── document_type_model.dart # Dashboard card data
│   └── onboarding_model.dart    # Onboarding page data
│
├── providers/
│   ├── auth_provider.dart       # Firebase Auth state (login/signup/logout)
│   ├── document_provider.dart   # Gemini AI generation + Firestore save
│   ├── history_provider.dart    # Firestore history fetch/delete/filter
│   └── theme_provider.dart      # Dark/light mode with SharedPreferences
│
├── screens/
│   ├── splash_screen.dart       # Auth-aware routing (home vs login vs onboarding)
│   ├── onboarding_screen.dart   # 3-page onboarding (marks done in prefs)
│   ├── login_screen.dart        # Firebase email/password login
│   ├── signup_screen.dart       # Firebase account creation
│   ├── home_screen.dart         # Dashboard with real user name
│   ├── generate_screen.dart     # Gemini AI form + live preview card
│   ├── preview_screen.dart      # Full document view + PDF download
│   ├── history_screen.dart      # Firestore history with skeleton loading
│   ├── profile_screen.dart      # Real Firebase user data + logout
│   └── settings_screen.dart     # Dark mode + language + notifications
│
├── services/
│   ├── gemini_service.dart      # Gemini 1.5 Flash API integration
│   ├── firestore_service.dart   # Firestore CRUD operations
│   ├── pdf_service.dart         # PDF generation + share/print
│   └── preferences_service.dart # SharedPreferences wrapper
│
├── utils/
│   ├── app_theme.dart           # Light + Dark Material 3 themes
│   ├── page_transitions.dart    # Custom route transitions
│   └── snackbar_helper.dart     # Consistent success/error/info snackbars
│
├── widgets/
│   ├── gradient_button.dart     # Animated gradient button
│   ├── custom_text_field.dart   # Styled text field + dropdown
│   ├── document_type_card.dart  # Dashboard type card with press animation
│   ├── custom_app_bar.dart      # Reusable app bar
│   ├── bottom_nav_widget.dart   # Animated bottom navigation
│   ├── history_card.dart        # Document history card
│   └── skeleton_loader.dart     # Shimmer skeleton for loading states
│
├── firebase_options.dart        # ⚠️ Replace with `flutterfire configure` output
└── main.dart                    # Firebase init + MultiProvider + MaterialApp
```

---

## App Flow

```
Splash Screen
  ├── Already logged in  →  Home Dashboard
  ├── First time user    →  Onboarding → Login
  └── Returning user     →  Login
         ↓
    Home Dashboard
         ↓
    Generate Document  →  Gemini AI  →  Firestore Save
         ↓
    Preview Screen  →  Copy / Edit / Download PDF
         ↓
    History Screen  →  Firestore fetch, filter, delete
```

---

## Key Features

| Feature | Implementation |
|---------|---------------|
| AI Generation | Gemini 1.5 Flash via `google_generative_ai` |
| Authentication | Firebase Auth (email/password) |
| Document Storage | Cloud Firestore |
| State Management | Provider (4 providers) |
| PDF Export | `pdf` + `printing` packages |
| Dark Mode | ThemeProvider + SharedPreferences |
| Persistent Login | Firebase `authStateChanges()` stream |
| Skeleton Loading | Custom shimmer animation |
| Error Handling | Typed exceptions + SnackbarHelper |

---

## Firestore Security Rules

Deploy `firestore.rules` to protect user data:

```bash
firebase deploy --only firestore:rules
```

---

## Packages

| Package | Version | Purpose |
|---------|---------|---------|
| `firebase_core` | ^3.3.0 | Firebase initialization |
| `firebase_auth` | ^5.1.4 | Authentication |
| `cloud_firestore` | ^5.2.1 | Document database |
| `provider` | ^6.1.2 | State management |
| `google_generative_ai` | ^0.4.3 | Gemini AI |
| `pdf` | ^3.11.1 | PDF generation |
| `printing` | ^5.13.1 | PDF share/print |
| `shared_preferences` | ^2.3.1 | Local settings |
| `google_fonts` | ^6.1.0 | Poppins + Inter |
| `smooth_page_indicator` | ^1.1.0 | Onboarding dots |
| `intl` | ^0.19.0 | Date formatting |
