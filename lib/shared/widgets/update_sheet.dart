import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/app_update_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

Future<void> showUpdateDialogSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _UpdateBottomSheet(),
  );
}

class _UpdateBottomSheet extends ConsumerStatefulWidget {
  const _UpdateBottomSheet();

  @override
  ConsumerState<_UpdateBottomSheet> createState() => _UpdateBottomSheetState();
}

class _UpdateBottomSheetState extends ConsumerState<_UpdateBottomSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final current = ref.read(appUpdateProvider);
      if (current.stage != AppUpdateStage.downloading &&
          current.stage != AppUpdateStage.readyToInstall) {
        ref.read(appUpdateProvider.notifier).checkForUpdates();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final update = ref.watch(appUpdateProvider);
    final notifier = ref.read(appUpdateProvider.notifier);

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 6, 22, 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  'assets/images/logo.png',
                  width: 52,
                  height: 52,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      switch (update.stage) {
                        AppUpdateStage.checking => 'Checking for updates...',
                        AppUpdateStage.upToDate => 'You are up to date',
                        AppUpdateStage.available =>
                          'Version ${update.info?.latestVersion ?? ''} available',
                        AppUpdateStage.downloading => 'Downloading update...',
                        AppUpdateStage.readyToInstall => 'Ready to install',
                        AppUpdateStage.error => 'Update issue',
                        AppUpdateStage.idle => 'App Updates',
                      },
                      style: theme.textTheme.titleLarge,
                    ),
                    Text(
                      'Installed: v${update.installedVersion} (build ${update.installedBuildNumber})',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (update.stage == AppUpdateStage.checking) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            ),
          ] else if (update.stage == AppUpdateStage.upToDate) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.successSoft,
                borderRadius: AppSpacing.controlRadius,
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: c.success),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Connecting Neighbors v${update.installedVersion} is the latest release.',
                      style: TextStyle(
                        color: c.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ] else if (update.stage == AppUpdateStage.downloading) ...[
            ClipRRect(
              borderRadius: AppSpacing.pillRadius,
              child: LinearProgressIndicator(
                value: update.totalBytes > 0 ? update.progress : null,
                minHeight: 8,
                backgroundColor: c.surfaceMuted,
                valueColor: AlwaysStoppedAnimation<Color>(c.primary),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  update.totalBytes > 0
                      ? '${formatBytes(update.receivedBytes)} / ${formatBytes(update.totalBytes)}'
                      : formatBytes(update.receivedBytes),
                  style: theme.textTheme.bodySmall,
                ),
                const Spacer(),
                Text(
                  update.totalBytes > 0
                      ? '${(update.progress * 100).round()}%'
                      : 'Downloading...',
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: c.primary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'You can close this sheet or switch apps — downloading continues in the background with notification progress.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                OutlinedButton(
                  onPressed: notifier.cancelDownload,
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Continue in background'),
                  ),
                ),
              ],
            ),
          ] else if (update.stage == AppUpdateStage.readyToInstall) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: AppSpacing.controlRadius,
              ),
              child: Row(
                children: [
                  Icon(Icons.install_mobile_rounded, color: c.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      update.errorMessage ??
                          'Download complete. Tap below to install v${update.info?.latestVersion}.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: c.foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => notifier.installDownloadedApk(),
              icon: const Icon(Icons.system_update_rounded, size: 18),
              label: const Text('Install now'),
            ),
          ] else ...[
            if (update.info?.releaseNotes != null &&
                update.info!.releaseNotes.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.surfaceMuted,
                  borderRadius: AppSpacing.controlRadius,
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("What's new", style: theme.textTheme.labelMedium),
                    const SizedBox(height: 6),
                    Text(
                      update.info!.releaseNotes,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (update.errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.dangerSoft,
                  borderRadius: AppSpacing.controlRadius,
                ),
                child: Text(
                  update.errorMessage!,
                  style: TextStyle(color: c.danger, fontSize: 13),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Row(
              children: [
                if (update.info != null)
                  TextButton(
                    onPressed: () {
                      notifier.postponeCurrent();
                      Navigator.of(context).pop();
                    },
                    child: const Text('Later'),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: update.info != null
                        ? () => notifier.startDownloadAndInstall()
                        : () => notifier.checkForUpdates(),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      update.info != null
                          ? 'Download & install'
                          : 'Retry check',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

