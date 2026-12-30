import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../config/app_config.dart';
import '../network/api_endpoints.dart';
import '../utils/formatters.dart';
import '../utils/url_utils.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import 'notification_service.dart';

enum AppUpdateStage {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  readyToInstall,
  error,
}

class AppUpdateState {
  const AppUpdateState({
    this.stage = AppUpdateStage.idle,
    this.installedVersion = AppConfig.appVersion,
    this.installedBuildNumber = AppConfig.androidVersionCode,
    this.info,
    this.progress = 0,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.downloadedPath,
    this.errorMessage,
    this.dismissedBanner = false,
  });

  final AppUpdateStage stage;
  final String installedVersion;
  final int installedBuildNumber;
  final AppVersionInfo? info;
  final double progress;
  final int receivedBytes;
  final int totalBytes;
  final String? downloadedPath;
  final String? errorMessage;
  final bool dismissedBanner;

  bool get isBusy =>
      stage == AppUpdateStage.checking || stage == AppUpdateStage.downloading;

  bool get hasUpdate =>
      info != null &&
      (stage == AppUpdateStage.available ||
          stage == AppUpdateStage.downloading ||
          stage == AppUpdateStage.readyToInstall ||
          (stage == AppUpdateStage.error && info != null));

  AppUpdateState copyWith({
    AppUpdateStage? stage,
    String? installedVersion,
    int? installedBuildNumber,
    AppVersionInfo? info,
    double? progress,
    int? receivedBytes,
    int? totalBytes,
    String? downloadedPath,
    String? errorMessage,
    bool clearError = false,
    bool? dismissedBanner,
  }) {
    return AppUpdateState(
      stage: stage ?? this.stage,
      installedVersion: installedVersion ?? this.installedVersion,
      installedBuildNumber: installedBuildNumber ?? this.installedBuildNumber,
      info: info ?? this.info,
      progress: progress ?? this.progress,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      downloadedPath: downloadedPath ?? this.downloadedPath,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      dismissedBanner: dismissedBanner ?? this.dismissedBanner,
    );
  }
}

/// Checks if [info] represents a strictly newer version than the installed app.
bool shouldOfferUpdate({
  required AppVersionInfo info,
  required String installedVersion,
  required int installedBuildNumber,
}) {
  if (isNewerVersion(info.latestVersion, installedVersion)) return true;
  if (info.latestVersion == installedVersion &&
      info.androidVersionCode != null &&
      info.androidVersionCode! > installedBuildNumber) {
    return true;
  }
  return false;
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Root-scoped updater so APK downloads continue smoothly in the background
/// even when the user closes the modal sheet or navigates across screens.
class AppUpdateNotifier extends Notifier<AppUpdateState> {
  CancelToken? _cancelToken;
  int _lastNotifPercent = -1;
  DateTime _lastNotifAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  AppUpdateState build() {
    ref.onDispose(() => _cancelToken?.cancel('disposed'));
    _loadInstalledInfo();
    return const AppUpdateState();
  }

  Future<void> _loadInstalledInfo() async {
    try {
      final pkg = await PackageInfo.fromPlatform();
      final build = int.tryParse(pkg.buildNumber) ?? AppConfig.androidVersionCode;
      state = state.copyWith(
        installedVersion:
            pkg.version.isNotEmpty ? pkg.version : AppConfig.appVersion,
        installedBuildNumber: build,
      );
    } catch (_) {
      // Keep AppConfig fallback values on platforms without package metadata
    }
  }

  Future<AppUpdateState> checkForUpdates({bool silent = false}) async {
    if (state.stage == AppUpdateStage.downloading) return state;

    if (!silent) {
      state = state.copyWith(
        stage: AppUpdateStage.checking,
        clearError: true,
      );
    }

    try {
      await _loadInstalledInfo();
      final api = ref.read(apiClientProvider);
      final data = await api.get<Map<String, dynamic>>(ApiEndpoints.appVersion);
      final info = AppVersionInfo.fromJson(data);
      final hasNewer = shouldOfferUpdate(
        info: info,
        installedVersion: state.installedVersion,
        installedBuildNumber: state.installedBuildNumber,
      );

      final postponed =
          await ref.read(prefsStorageProvider).getPostponedVersion();

      if (hasNewer) {
        state = state.copyWith(
          stage: AppUpdateStage.available,
          info: info,
          dismissedBanner: silent && postponed == info.latestVersion,
          clearError: true,
        );
      } else {
        state = state.copyWith(
          stage: AppUpdateStage.upToDate,
          info: info,
          dismissedBanner: true,
          clearError: true,
        );
      }
    } catch (e) {
      if (!silent) {
        state = state.copyWith(
          stage: AppUpdateStage.error,
          errorMessage: 'Unable to check for updates. Check your connection.',
        );
      }
    }
    return state;
  }

  Future<void> postponeCurrent() async {
    final version = state.info?.latestVersion;
    if (version != null) {
      await ref.read(prefsStorageProvider).setPostponedVersion(version);
    }
    state = state.copyWith(dismissedBanner: true);
  }

  Future<void> startDownloadAndInstall() async {
    final info = state.info;
    if (info == null || info.apkUrl.isEmpty) return;

    // On Web, open the APK link directly in the browser.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      await openExternalUrl(info.apkUrl);
      return;
    }

    if (state.stage == AppUpdateStage.downloading) return;

    await NotificationService.instance.requestPermission();

    _cancelToken?.cancel('restart');
    _cancelToken = CancelToken();
    _lastNotifPercent = -1;

    state = state.copyWith(
      stage: AppUpdateStage.downloading,
      progress: 0,
      receivedBytes: 0,
      totalBytes: 0,
      clearError: true,
      dismissedBanner: false,
    );

    try {
      final dir = await getTemporaryDirectory();
      final safeVer = info.latestVersion.replaceAll(RegExp(r'[^0-9.]'), '');
      final targetPath = '${dir.path}/ConnectingNeighbors-v$safeVer.apk';
      final file = File(targetPath);
      if (await file.exists()) {
        await file.delete();
      }

      await NotificationService.instance.showUpdateProgress(
        percent: 0,
        subtitle: 'Starting download...',
        indeterminate: true,
      );

      final dio = Dio(
        BaseOptions(
          followRedirects: true,
          maxRedirects: 8,
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(minutes: 10),
        ),
      );

      await dio.download(
        info.apkUrl,
        targetPath,
        cancelToken: _cancelToken,
        onReceiveProgress: (received, total) {
          final hasTotal = total > 0;
          final pct = hasTotal ? (received / total).clamp(0.0, 1.0) : 0.0;
          final pctInt = (pct * 100).round();

          state = state.copyWith(
            stage: AppUpdateStage.downloading,
            progress: pct,
            receivedBytes: received,
            totalBytes: total > 0 ? total : 0,
          );

          final now = DateTime.now();
          if (pctInt != _lastNotifPercent &&
              (pctInt >= _lastNotifPercent + 2 ||
                  now.difference(_lastNotifAt).inMilliseconds > 450 ||
                  pctInt == 100)) {
            _lastNotifPercent = pctInt;
            _lastNotifAt = now;
            final label = hasTotal
                ? '${formatBytes(received)} / ${formatBytes(total)} ($pctInt%)'
                : formatBytes(received);
            NotificationService.instance.showUpdateProgress(
              percent: pctInt,
              subtitle: label,
              indeterminate: !hasTotal,
            );
          }
        },
      );

      // Basic integrity check: confirm file is a real ZIP/APK archive (> 1 MB, PK header)
      final size = await file.length();
      final header = await file.openRead(0, 4).first;
      final isZip = header.length >= 2 && header[0] == 0x50 && header[1] == 0x4B;
      if (size < 1024 * 1024 || !isZip) {
        await file.delete();
        throw Exception('Downloaded file is not a valid Android APK package.');
      }

      state = state.copyWith(
        stage: AppUpdateStage.readyToInstall,
        progress: 1.0,
        downloadedPath: targetPath,
        clearError: true,
      );

      await NotificationService.instance.showUpdateReady(
        version: info.latestVersion,
        filePath: targetPath,
      );

      await installDownloadedApk(targetPath);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        await NotificationService.instance.cancelUpdateNotification();
        state = state.copyWith(
          stage: AppUpdateStage.available,
          progress: 0,
          receivedBytes: 0,
          clearError: true,
        );
        return;
      }
      const msg = 'Download interrupted. Please check your connection and retry.';
      await NotificationService.instance.showUpdateFailed(msg);
      state = state.copyWith(
        stage: AppUpdateStage.error,
        errorMessage: msg,
      );
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      await NotificationService.instance.showUpdateFailed(msg);
      state = state.copyWith(
        stage: AppUpdateStage.error,
        errorMessage: msg,
      );
    }
  }

  void cancelDownload() {
    _cancelToken?.cancel('user_cancelled');
  }

  Future<void> installDownloadedApk([String? overridePath]) async {
    final path = overridePath ?? state.downloadedPath;
    if (path == null || path.isEmpty) return;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final installPerm = await Permission.requestInstallPackages.status;
      if (!installPerm.isGranted) {
        await Permission.requestInstallPackages.request();
      }
    }

    final result = await OpenFilex.open(
      path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      state = state.copyWith(
        stage: AppUpdateStage.readyToInstall,
        errorMessage: result.message.isNotEmpty
            ? result.message
            : 'Allow "Install unknown apps" for Connecting Neighbors and tap Install again.',
      );
    }
  }
}

final appUpdateProvider =
    NotifierProvider<AppUpdateNotifier, AppUpdateState>(AppUpdateNotifier.new);

