# Connecting Neighbors

A calm, verified hyperlocal community platform for residential societies and colonies — built with **Flutter 3.32** for **Web & Android**.

> **Backend API note:** This branch contains the **Flutter Web + Android app and release APK only**. The app connects by default to `https://connecting-neighbours-apiserver.vercel.app` (override with `--dart-define=API_BASE_URL=...`). The previous Node.js/Express backend remains recoverable from Git history at commit `bb2bade` (hardened API) or `67f4ee9` (original).

---

## Android APK

- **File:** `ConnectingNeighbors-v2.0.0.apk` (at repository root)
- **Application ID:** `com.connectingneighbors.mobile`
- **Version:** `2.0.0` (`versionCode: 200`)
- **Size:** `56.46 MB`
- **SHA-256:** `85DE6638160A646F1BE5FCC8D6F1394CCE874230EE13F679F4BA4675F493AACF`

> **Signing note:** This APK uses a local debug key fallback because no `android/key.properties` keystore was configured. To upgrade existing EAS-signed `1.0.x` installs in place without uninstalling, copy `android/key.properties.example` to `android/key.properties` (git-ignored) with your exported release keystore and rebuild.

---

## Repository Structure

```text
├── lib/
│   ├── core/          # Config, Material 3 theme tokens, Dio client, storage, router, utils
│   ├── shared/        # Typed models, Riverpod 3 providers, adaptive shell & UI components
│   └── features/      # All 16 responsive screens (Auth, Onboarding, Home, Feed, Market,
│                      # Events, Alerts, Resources, Hostels, Colonies, Members, Chat,
│                      # AI Guide, Notifications, Profile, Guidelines, Feedback, More)
├── android/           # Android host (Gradle 8.14.2, JDK 24 compatible, deep links)
├── web/               # Web host (SEO metadata, manifest, icons)
├── assets/images/     # App logo and icons
├── test/              # Unit & widget tests
├── .github/workflows/ # Flutter CI for Web & Android artifacts
├── vercel.json        # Static SPA hosting config for `build/web`
└── ConnectingNeighbors-v2.0.0.apk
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

---

## Deploying Web

`vercel.json` is configured with `outputDirectory: build/web`, SPA rewrites, and immutable caching for `/assets/*`. Build `build/web` locally or download the `connecting-neighbors-web` artifact from GitHub Actions (`.github/workflows/flutter.yml`) to deploy.
