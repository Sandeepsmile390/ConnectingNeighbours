import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/app_update_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/update_sheet.dart';
import '../auth/auth_provider.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refreshAll(WidgetRef ref) async {
    ref.invalidate(feedStatsProvider);
    ref.invalidate(recentActivityProvider);
    ref.invalidate(eventsProvider);
    ref.invalidate(alertsProvider);
    ref.invalidate(coloniesProvider);
    await Future.wait([
      ref.read(feedStatsProvider.future).catchError((_) => const FeedStats()),
      ref
          .read(recentActivityProvider.future)
          .catchError((_) => const <ActivityItem>[]),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final user = ref.watch(authProvider).user;

    final colonies = ref.watch(coloniesProvider).value ?? const [];
    final currentColony = colonies
        .where((col) => col.id == user?.colonyId)
        .cast<Colony?>()
        .firstOrNull;

    final statsAsync = ref.watch(feedStatsProvider);
    final activityAsync = ref.watch(recentActivityProvider);
    final events = ref.watch(eventsProvider).value ?? const [];
    final alerts = ref.watch(alertsProvider).value ?? const [];
    final updateState = ref.watch(appUpdateProvider);
    final showUpdateBanner =
        updateState.hasUpdate && !updateState.dismissedBanner;

    final activeUrgentAlerts = alerts
        .where((a) =>
            !a.isResolved &&
            (a.severity == 'emergency' || a.severity == 'high'))
        .toList();

    final upcomingEvents = events.where((e) => !e.isPast).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              titleSpacing: 16,
              title: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 28,
                      height: 28,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text('Neighbors'),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Notifications',
                  onPressed: () => context.go('/notifications'),
                  icon: const Icon(Icons.notifications_outlined),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: InkWell(
                    borderRadius: AppSpacing.pillRadius,
                    onTap: () => context.go('/profile'),
                    child: AppAvatar(
                      name: user?.name ?? 'N',
                      imageUrl: user?.avatarUrl,
                      size: 32,
                      showVerified: user?.isVerified == true,
                    ),
                  ),
                ),
              ],
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () => _refreshAll(ref),
        color: c.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: PageContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Greeting Hero
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${timeBasedGreeting()}, ${firstNameOf(user?.name)}',
                            style: theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.location_on_outlined,
                                  size: 15, color: c.primary),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  currentColony?.name ?? 'Your neighborhood',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: c.secondaryText,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (user?.isVerified == true) ...[
                                const SizedBox(width: 6),
                                const VerifiedInlineBadge(size: 15),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Live In-App Update Banner (including background download progress)
                if (showUpdateBanner) ...[
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    color: c.primarySoft,
                    borderColor: c.primary.withValues(alpha: 0.3),
                    onTap: () => showUpdateDialogSheet(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              updateState.stage == AppUpdateStage.readyToInstall
                                  ? Icons.install_mobile_rounded
                                  : Icons.system_update_rounded,
                              color: c.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    switch (updateState.stage) {
                                      AppUpdateStage.downloading =>
                                        'Downloading v${updateState.info?.latestVersion} (${(updateState.progress * 100).round()}%)',
                                      AppUpdateStage.readyToInstall =>
                                        'v${updateState.info?.latestVersion} ready to install',
                                      _ =>
                                        'Update v${updateState.info?.latestVersion} available',
                                    },
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  Text(
                                    updateState.stage == AppUpdateStage.downloading
                                        ? '${formatBytes(updateState.receivedBytes)} / ${formatBytes(updateState.totalBytes)}'
                                        : (updateState.info?.releaseNotes ?? ''),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            if (updateState.stage == AppUpdateStage.available)
                              TextButton(
                                onPressed: () => ref
                                    .read(appUpdateProvider.notifier)
                                    .postponeCurrent(),
                                child: const Text('Later'),
                              ),
                            ElevatedButton(
                              onPressed: () {
                                if (updateState.stage ==
                                    AppUpdateStage.readyToInstall) {
                                  ref
                                      .read(appUpdateProvider.notifier)
                                      .installDownloadedApk();
                                } else {
                                  showUpdateDialogSheet(context);
                                }
                              },
                              child: Text(
                                updateState.stage == AppUpdateStage.readyToInstall
                                    ? 'Install'
                                    : (updateState.stage ==
                                            AppUpdateStage.downloading
                                        ? 'View'
                                        : 'Update'),
                              ),
                            ),
                          ],
                        ),
                        if (updateState.stage == AppUpdateStage.downloading) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: AppSpacing.pillRadius,
                            child: LinearProgressIndicator(
                              value: updateState.totalBytes > 0
                                  ? updateState.progress
                                  : null,
                              minHeight: 5,
                              backgroundColor: c.surface,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(c.primary),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                // Active Urgent Safety Alert Callout
                if (activeUrgentAlerts.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    color: c.dangerSoft,
                    borderColor: c.danger.withValues(alpha: 0.35),
                    onTap: () => context.go('/alerts'),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c.danger.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.warning_rounded,
                              color: c.danger, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activeUrgentAlerts.first.title,
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(color: c.danger),
                              ),
                              Text(
                                activeUrgentAlerts.length == 1
                                    ? 'Tap to view active safety alert'
                                    : '${activeUrgentAlerts.length} active urgent alerts in your colony',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: c.danger),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: AppSpacing.lg),

                // Quick Actions
                const SectionHeader(title: 'Quick actions'),
                const SizedBox(height: AppSpacing.sm),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 700 ? 4 : 2;
                    const gap = 12.0;
                    final width =
                        (constraints.maxWidth - gap * (cols - 1)) / cols;
                    final actions = [
                      (
                        'Community Feed',
                        'Updates & help',
                        Icons.forum_outlined,
                        c.primary,
                        c.primarySoft,
                        '/feed',
                      ),
                      (
                        'Marketplace',
                        'Buy, sell & rent',
                        Icons.storefront_outlined,
                        c.info,
                        c.infoSoft,
                        '/marketplace',
                      ),
                      (
                        'Messages',
                        'Chat with neighbors',
                        Icons.chat_bubble_outline_rounded,
                        c.success,
                        c.successSoft,
                        '/chat',
                      ),
                      (
                        'Safety Alerts',
                        'Report or check',
                        Icons.shield_outlined,
                        c.danger,
                        c.dangerSoft,
                        '/alerts',
                      ),
                    ];
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: actions
                          .map(
                            (a) => SizedBox(
                              width: width,
                              child: AppCard(
                                padding: const EdgeInsets.all(14),
                                onTap: () => context.go(a.$6),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: a.$5,
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      child: Icon(a.$3, color: a.$4, size: 20),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            a.$1,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleSmall,
                                          ),
                                          Text(
                                            a.$2,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    );
                  },
                ),

                const SizedBox(height: AppSpacing.lg),

                // Community Snapshot Stats
                statsAsync.when(
                  loading: () => const SizedBox(height: 82),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (s) => LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 680 ? 4 : 2;
                      const gap = 12.0;
                      final w =
                          (constraints.maxWidth - gap * (cols - 1)) / cols;
                      final metrics = [
                        ('Neighbors', s.totalMembers, Icons.people_outline_rounded),
                        ('Listings', s.activeListings, Icons.inventory_2_outlined),
                        ('Events', s.upcomingEvents, Icons.event_outlined),
                        ('Resources', s.availableResources, Icons.handshake_outlined),
                      ];
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: metrics
                            .map(
                              (m) => SizedBox(
                                width: w,
                                child: AppCard(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(m.$3,
                                              size: 15, color: c.mutedText),
                                          const SizedBox(width: 6),
                                          Text(
                                            m.$1,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${m.$2}',
                                        style: theme.textTheme.headlineMedium,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),

                // Upcoming Events Preview
                if (upcomingEvents.isNotEmpty) ...[
                  SectionHeader(
                    title: 'Upcoming events',
                    trailing: TextButton(
                      onPressed: () => context.go('/events'),
                      child: const Text('See all'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SizedBox(
                    height: 118,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: upcomingEvents.take(5).length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, i) {
                        final ev = upcomingEvents[i];
                        return SizedBox(
                          width: 270,
                          child: AppCard(
                            onTap: () => context.go('/events'),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  formatEventDateTime(ev.startsAt),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.primary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  ev.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium,
                                ),
                                const Spacer(),
                                Row(
                                  children: [
                                    Icon(Icons.place_outlined,
                                        size: 14, color: c.mutedText),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        ev.location,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ),
                                    Text(
                                      '${ev.rsvpCount} going',
                                      style: theme.textTheme.labelSmall,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],

                // Recent Activity (Clickable!)
                const SectionHeader(
                  title: 'Recent activity',
                  subtitle: 'Latest updates across your colony',
                ),
                const SizedBox(height: AppSpacing.sm),
                activityAsync.when(
                  loading: () =>
                      const SkeletonListView(itemCount: 3, itemHeight: 74),
                  error: (err, _) => ErrorRetryView(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(recentActivityProvider),
                  ),
                  data: (items) {
                    if (items.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.wb_sunny_outlined,
                        title: 'Quiet neighborhood today',
                        message:
                            'Share a post, list an item, or schedule an event to get things started.',
                        actionLabel: 'Open Feed',
                        onAction: () => context.go('/feed'),
                      );
                    }
                    return AppCard(
                      padding: EdgeInsets.zero,
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: items.take(10).length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final item = items[i];
                          final (icon, color, bg) = _activityVisuals(c, item.type);
                          return ListTile(
                            onTap: () => context.go(item.route),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: bg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(icon, size: 19, color: color),
                            ),
                            title: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                            subtitle: Text(
                              '${item.actorName} · ${formatRelativeTime(item.createdAt)}',
                              style: theme.textTheme.bodySmall,
                            ),
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: c.mutedText,
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
                const SizedBox(height: 104),
              ],
            ),
          ),
        ),
      ),
    );
  }

  (IconData, Color, Color) _activityVisuals(AppColors c, String type) =>
      switch (type) {
        'listing' => (Icons.storefront_outlined, c.info, c.infoSoft),
        'event' => (Icons.event_outlined, c.primary, c.primarySoft),
        'alert' => (Icons.warning_amber_rounded, c.danger, c.dangerSoft),
        'resource' => (Icons.handshake_outlined, c.success, c.successSoft),
        _ => (Icons.forum_outlined, c.secondaryText, c.surfaceMuted),
      };
}

