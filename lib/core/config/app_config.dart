import 'package:flutter/foundation.dart';

/// Environment-aware runtime configuration for Connecting Neighbors.
///
/// Override at build time with:
///   --dart-define=API_BASE_URL=https://your-api.example.com
class AppConfig {
  AppConfig._();

  static const String appName = 'Connecting Neighbors';
  static const String appVersion = '2.0.0';
  static const int androidVersionCode = 200;

  static const String defaultApiBaseUrl =
      'https://connecting-neighbours-apiserver.vercel.app';

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: defaultApiBaseUrl,
  );

  static String get normalizedApiBaseUrl {
    final trimmed = apiBaseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Custom scheme registered in AndroidManifest.xml (kept backward-compatible
  /// with the existing backend OIDC callback allowlist).
  static const String mobileRedirectUri = 'neighbors-mobile://auth-callback';

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 25);

  /// Polling intervals kept conservative to save battery and API quota.
  static const Duration activityPollInterval = Duration(seconds: 45);
  static const Duration chatPollInterval = Duration(seconds: 8);
  static const Duration conversationsPollInterval = Duration(seconds: 20);

  /// Fallback APK page only used when the API is unreachable on login screen.
  static const String fallbackApkUrl =
      'https://raw.githubusercontent.com/Sandeepsmile390/ConnectingNeighbours/main/ConnectingNeighbors-v2.0.0.apk';

  static bool get isWeb => kIsWeb;
}

