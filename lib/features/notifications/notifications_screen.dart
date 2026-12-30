import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_provider.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  String _filter = 'all'; // all | unread | alerts | messages | community
  bool _permissionGranted = true;

  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final ok = await NotificationService.instance.isPermissionGranted();
    if (mounted) setState(() => _permissionGranted = ok);
  }

  Future<void> _approve(NeighborhoodUser member) async {
    try {
      await ref.read(apiClientProvider).post<dynamic>(
        ApiEndpoints.verifyMember,
        data: {'memberId': member.id},
      );
      ref.invalidate(pendingMembersProvider);
      ref.invalidate(membersProvider);
      if (mounted) showAppSnack(context, '${member.name} approved');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final user = ref.watch(authProvider).user;
    final lastSeenMs = ref.watch(lastSeenNotifProvider);
    final activityAsync = ref.watch(recentActivityProvider);
    final conversations = ref.watch(conversationsProvider).value ?? const [];
    final unreadChats = conversations.where((cv) => cv.unreadCount > 0).toList();
    final pending = user?.isColonyAdmin == true
        ? (ref.watch(pendingMembersProvider).value ?? const [])
        : const <NeighborhoodUser>[];

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              title: const Text('Notifications'),
              actions: [
                if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                  IconButton(
                    tooltip: 'System settings',
                    onPressed: () =>
                        NotificationService.instance.openSystemSettings(),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                TextButton(
                  onPressed: () =>
                      ref.read(lastSeenNotifProvider.notifier).markAllRead(),
                  child: const Text('Mark read'),
                ),
              ],
            )
          : null,
      body: RefreshIndicator(
        color: c.primary,
        onRefresh: () async {
          ref.invalidate(recentActivityProvider);
          ref.invalidate(conversationsProvider);
          if (user?.isColonyAdmin == true) {
            ref.invalidate(pendingMembersProvider);
          }
          await _checkPermission();
          await ref
              .read(recentActivityProvider.future)
              .catchError((_) => const <ActivityItem>[]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: PageContainer(
            maxWidth: 760,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_permissionGranted) ...[
                  AppCard(
                    color: c.warningSoft,
                    borderColor: c.warning.withValues(alpha: 0.35),
                    child: Row(
                      children: [
                        Icon(Icons.notifications_off_outlined, color: c.warning),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'System notifications are off',
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                'Enable notifications to receive safety alerts and messages instantly.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () async {
                            await NotificationService.instance
                                .requestPermission();
                            await _checkPermission();
                          },
                          child: const Text('Enable'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final f in const [
                              ('all', 'All'),
                              ('unread', 'Unread'),
                              ('messages', 'Messages'),
                              ('alerts', 'Alerts'),
                              ('community', 'Community'),
                            ]) ...[
                              ChoiceChip(
                                label: Text(f.$2),
                                selected: _filter == f.$1,
                                onSelected: (_) =>
                                    setState(() => _filter = f.$1),
                              ),
                              const SizedBox(width: 8),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (!isMobile)
                      TextButton.icon(
                        onPressed: () => ref
                            .read(lastSeenNotifProvider.notifier)
                            .markAllRead(),
                        icon: const Icon(Icons.done_all_rounded, size: 18),
                        label: const Text('Mark all read'),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                if (unreadChats.isNotEmpty &&
                    (_filter == 'all' ||
                        _filter == 'unread' ||
                        _filter == 'messages')) ...[
                  const SectionHeader(title: 'Unread messages'),
                  const SizedBox(height: 8),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: unreadChats.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final cv = unreadChats[i];
                        return ListTile(
                          tileColor: c.primarySoft.withValues(alpha: 0.35),
                          onTap: () =>
                              context.go('/chat?neighborId=${cv.neighbor.id}'),
                          leading: AppAvatar(
                            name: cv.neighbor.name,
                            imageUrl: cv.neighbor.avatarUrl,
                            size: 38,
                          ),
                          title: Text(cv.neighbor.name,
                              style: theme.textTheme.titleSmall),
                          subtitle: Text(
                            cv.lastMessage.content,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: c.primary,
                              borderRadius: AppSpacing.pillRadius,
                            ),
                            child: Text(
                              '${cv.unreadCount}',
                              style: TextStyle(
                                color: c.onPrimary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],

                if (pending.isNotEmpty &&
                    (_filter == 'all' || _filter == 'unread')) ...[
                  const SectionHeader(title: 'Pending approvals'),
                  const SizedBox(height: 8),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: pending.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final m = pending[i];
                        return ListTile(
                          leading:
                              AppAvatar(name: m.name, imageUrl: m.avatarUrl),
                          title: Text(m.name,
                              style: theme.textTheme.titleSmall),
                          subtitle: Text(
                            m.apartment != null && m.apartment!.isNotEmpty
                                ? 'Unit ${m.apartment}'
                                : 'Waiting for verification',
                            style: theme.textTheme.bodySmall,
                          ),
                          trailing: ElevatedButton(
                            onPressed: () => _approve(m),
                            child: const Text('Approve'),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],

                if (_filter != 'messages') ...[
                  const SectionHeader(title: 'Recent community updates'),
                  const SizedBox(height: 8),
                  activityAsync.when(
                    loading: () => const SkeletonListView(
                      itemCount: 4,
                      itemHeight: 72,
                      compact: true,
                    ),
                    error: (err, _) => ErrorRetryView(
                      message: err.toString(),
                      onRetry: () => ref.invalidate(recentActivityProvider),
                    ),
                    data: (items) {
                      final filtered = items.where((item) {
                        final unread =
                            item.createdAt.millisecondsSinceEpoch > lastSeenMs;
                        if (_filter == 'unread' && !unread) return false;
                        if (_filter == 'alerts' && item.type != 'alert') {
                          return false;
                        }
                        if (_filter == 'community' && item.type == 'alert') {
                          return false;
                        }
                        return true;
                      }).toList();

                      if (filtered.isEmpty) {
                        return const EmptyStateView(
                          icon: Icons.notifications_none_rounded,
                          title: 'You are all caught up',
                          message: 'New colony activity will appear here.',
                        );
                      }
                      return AppCard(
                        padding: EdgeInsets.zero,
                        child: ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final item = filtered[i];
                            final unread =
                                item.createdAt.millisecondsSinceEpoch >
                                    lastSeenMs;
                            return ListTile(
                              tileColor: unread
                                  ? c.primarySoft.withValues(alpha: 0.45)
                                  : null,
                              onTap: () {
                                ref
                                    .read(lastSeenNotifProvider.notifier)
                                    .markAllRead();
                                context.go(item.route);
                              },
                              leading: AppAvatar(
                                name: item.actorName,
                                imageUrl: item.actorAvatar,
                                size: 38,
                              ),
                              title: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall,
                              ),
                              subtitle: Text(
                                '${item.actorName} · ${item.type} · ${formatRelativeTime(item.createdAt)}',
                                style: theme.textTheme.bodySmall,
                              ),
                              trailing: unread
                                  ? Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: c.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    )
                                  : Icon(Icons.chevron_right_rounded,
                                      color: c.mutedText),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
