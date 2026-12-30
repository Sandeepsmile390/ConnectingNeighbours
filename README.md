# Connecting Neighbors

A calm, verified hyperlocal community platform for residential societies and colonies — built with **Flutter 3.32** for **Web & Android**.

> **Backend API note:** This `main` branch contains the **Flutter Web + Android app**. The hardened Node.js/Express/Drizzle API lives on the `backend` branch and is deployed at `https://connecting-neighbours-apiserver.vercel.app` (override with `--dart-define=API_BASE_URL=...`).

---

## Android APK (v2.1.1)

- **Download:** [ConnectingNeighbors-v2.1.1.apk](https://raw.githubusercontent.com/Sandeepsmile390/Apk/main/ConnectingNeighbors-v2.1.1.apk)
- **APK Repository:** `https://github.com/Sandeepsmile390/Apk`
- **Application ID:** `com.connectingneighbors.mobile`
- **Version:** `2.1.1` (`versionCode: 211`)
- **Size:** `57.77 MB` (`60580228` bytes)
- **SHA-256:** `3981EB839C2D116A10256F8FA4A848FD7054E666B93CEFE03367312479C73973`

> **Signing note:** This APK uses a local debug key fallback because no `android/key.properties` keystore is stored in the workspace. To upgrade existing EAS-signed `1.0.x` installs in place without uninstalling, copy `android/key.properties.example` to `android/key.properties` (git-ignored) with your exported release keystore and rebuild.

### What's New in v2.1.1
- Fixed floating pill bottom navigation bar glitches (removed BackdropFilter artifact & unclipped ripple bleed; replaced with a smooth GPU-composited sliding emerald-teal capsule indicator).
- Removed Android zoom-in/zoom-out route transition animations so opening pages and pressing Back are calm and instant (`NoTransitionPage` + `_NoZoomPageTransitionsBuilder`).
- Harmonized light (`#006C66`) & dark (`#4FD1B8`) color tokens with the interlocked-home logo, unified `ChoiceChip`/`FilterChip`/`SegmentedButton` styles, and switched splash factory to `InkRipple`.
- Removed redundant mobile FABs on Marketplace, Feed, and Events that peeked behind the floating pill bar; aligned Marketplace sort button (`48×48`) and More screen tile/badge spacing.

### What's New in v2.1.0
- New interlocked-home app logo, Android adaptive launcher icon, splash screen, and Web PWA icons.
- Floating frosted pill-shaped bottom navigation bar with smooth expanding active pill animation and haptics.
- Shimmer skeleton loading placeholders (respecting reduced-motion preferences).
- Hierarchical system Back button support (steps back screen-by-screen to the Home dashboard, then exits; closes open Chat thread first on mobile).
- Pull-to-refresh across scrollable community screens.
- Android system notification channels (`cn_messages`, `cn_alerts`, `cn_community`, `cn_updates`), runtime permission prompts, channel toggles, and Notification Center filters.
- Upgraded Chat (conversation search, in-thread search, date separators, read receipts, edit, copy, soft-delete, failed-send queue with retry, quick-reply chips, multiline composer, scroll-to-bottom FAB).
- In-app background APK updater triggered from Home banner or Profile -> Check for updates (continues downloading in the background with notification progress and verifies package integrity before installing).

---

## Repository Structure

```text
├── lib/
│   ├── core/          # Config, services (notifications, in-app updater), theme, Dio client, storage, router, utils
│   ├── shared/        # Typed models, Riverpod 3 providers, adaptive shell, pill nav, shimmer skeletons & UI components
│   └── features/      # All 16 responsive screens (Auth, Onboarding, Home, Feed, Market,
│                      # Events, Alerts, Resources, Hostels, Colonies, Members, Chat,
│                      # AI Guide, Notifications, Profile, Guidelines, Feedback, More)
├── android/           # Android host (Gradle 8.14.2, SDK 36, NDK 27, desugaring, FileProvider, adaptive icons)
├── web/               # Web host (SEO metadata, manifest, favicon & PWA icons)
├── assets/images/     # App logo and launcher artwork
├── test/              # Unit & widget tests
├── .github/workflows/ # Flutter CI for Web & Android artifacts
└── vercel.json        # Static SPA hosting config for `build/web`
```

---

## Local Development & Builds

```bash
flutter pub get
dart analyze
flutter test
flutter build web --release
flutter build apk --release
```

Custom backend URL:

```bash
flutter build web --release --dart-define=API_BASE_URL=https://your-api.example.com
flutter build apk --release --dart-define=API_BASE_URL=https://your-api.example.com
```
