# Connecting Neighbors

A calm, verified hyperlocal community platform for residential societies and colonies — redesigned with **Flutter 3.32 (Web + Android)** and backed by a hardened **Node.js + Express + Drizzle ORM + PostgreSQL** API.

---

## Architecture

```text
├── artifacts/
│   ├── connecting_neighbors_flutter/  # Production Flutter Web + Android app (v2.0.0+200)
│   ├── api-server/                    # Hardened Express 5 + TypeScript API (/api)
│   ├── connecting-neighbors/          # Legacy React + Vite web app (kept for zero-downtime cutover)
│   └── neighbors-mobile/              # Legacy Expo React Native app
└── lib/
    ├── api-spec/                      # OpenAPI 3.1 specification
    ├── api-client-react/              # Legacy generated React Query hooks
    ├── api-zod/                       # Shared Zod request/response schemas
    └── db/                            # Drizzle ORM schema & PostgreSQL client
```

---

## Flutter App (`artifacts/connecting_neighbors_flutter`)

- **Platforms:** Android (`com.connectingneighbors.mobile`, `versionCode: 200`) & Responsive Web (Desktop sidebar, Tablet rail, Mobile bottom navigation)
- **Design System:** Calm editorial surfaces, Emerald-Teal accent (`#0D9488` light / `#2DD4BF` dark), Inter typography, 4/8px grid, hairline borders, 48px touch targets, Light/Dark/System themes
- **State & Routing:** Riverpod 3 + GoRouter + Dio + `flutter_secure_storage` + `shared_preferences` offline cache
- **Screens:** Login & APK download card, Colony Onboarding, Home Dashboard, Community Feed (search, categories, bookmarks, edit/delete, comments), Marketplace (responsive grid, INR formatting, sort/filter, bookmarks, seller chat), Events (Upcoming/Going/Past, native date/time pickers, RSVP), Safety Alerts (severity levels, emergency confirmation, resolve/delete), Shared Resources, Hostels & PG Rentals, Colony Hub & Admin Verification Queue, Neighbors Directory, Private Messaging (split-pane on desktop, AppState-aware polling, edit/delete/clear), AI Neighborhood Guide, Notifications Centre, Profile & Settings, Guidelines, and Feedback.

### Commands

```bash
cd artifacts/connecting_neighbors_flutter
flutter pub get
dart analyze
flutter test
flutter build web --release
flutter build apk --release
```

To point at a custom backend URL:

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://your-api.vercel.app
```

### Android Release Signing (Upgrading Existing Installs)

Copy `android/key.properties.example` to `android/key.properties` (git-ignored) and populate it with the signing keystore exported from your EAS project (`eas credentials --platform android`) so existing `1.0.x` users can upgrade in place without uninstalling. Without `android/key.properties`, local builds fall back to the debug key for testing only.

---

## Backend API (`artifacts/api-server`)

Key security and reliability improvements:

- Removed hardcoded administrator passwords across API and legacy web client.
- `/api/auth/promote-admin` now requires `ADMIN_BOOTSTRAP_SECRET` verified with `crypto.timingSafeEqual` (disabled when unset).
- `/api/auth/dev-login` is disabled in production and gated behind `ENABLE_DEV_LOGIN=true`.
- Added allowlisted `web_redirect` support (session token delivered via `#token=` URL fragment) and `connectingneighbors://` deep-link support alongside `neighbors-mobile://`.
- Centralized Express 5 error handler returning structured `400` responses for Zod validation and JSON parse errors.
- Atomic database transactions for post likes, comment counters, and event RSVPs.
- Eliminated N+1 unread-count query in `GET /api/messages/conversations`.
- Fixed colony privilege leak in `POST /api/colonies/join` and cross-colony injection in `POST /api/hostels`.
- Added `PUT /api/posts/:id`, `DELETE /api/events/:id`, `DELETE /api/alerts/:id`, `PATCH /api/resources/:id`, `PATCH/DELETE /api/hostels/:id`.
- Environment-configurable `GET /api/app-version` (`APP_LATEST_VERSION`, `APP_MIN_SUPPORTED_VERSION`, `APP_VERSION_CODE`, `APP_APK_URL`, `APP_RELEASE_NOTES`).
- Updated AI Assistant context currency formatting from `$` to `₹` (INR).

### Required Backend Environment Variables

```env
DATABASE_URL=postgresql://user:password@host/dbname?sslmode=require
GOOGLE_CLIENT_ID=...
GOOGLE_CLIENT_SECRET=...
GEMINI_API_KEY=...
# Optional:
ALLOWED_WEB_REDIRECT_ORIGINS=https://your-flutter-web.vercel.app
ADMIN_BOOTSTRAP_SECRET=...
APP_LATEST_VERSION=2.0.0
APP_VERSION_CODE=200
APP_APK_URL=https://github.com/Sandeepsmile390/ConnectingNeighbours/releases/download/v2.0.0/ConnectingNeighbors-v2.0.0.apk
APP_RELEASE_NOTES=Full Flutter redesign for Android and Web.
```

---

## Deploying Flutter Web on Vercel

A standalone `artifacts/connecting_neighbors_flutter/vercel.json` is included (`outputDirectory: build/web` with SPA rewrites and immutable asset caching). Run `flutter build web --release` inside `artifacts/connecting_neighbors_flutter` and deploy with Vercel when you are ready to cut over from the legacy React site.
