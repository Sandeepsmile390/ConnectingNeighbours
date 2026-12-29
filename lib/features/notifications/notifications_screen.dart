import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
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

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  Future<void> _approve(
    BuildContext context,
    WidgetRef ref,
    NeighborhoodUser member,
  ) async {
    try {
      await ref.read(apiClientProvider).post<dynamic>(
        ApiEndpoints.verifyMember,
        data: {'memberId': member.id},
      );
      ref.invalidate(pendingMembersProvider);
      ref.invalidate(membersProvider);
      if (context.mounted) {
        showAppSnack(context, '${member.name} approved');
      }
    } on ApiException catch (e) {
      if (context.mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final user = ref.watch(authProvider).user;
    final lastSeenMs = ref.watch(lastSeenNotifProvider);
    final activityAsync = ref.watch(recentActivityProvider);
    final pending = user?.isColonyAdmin == true
        ? (ref.watch(pendingMembersProvider).value ?? const [])
        : const <NeighborhoodUser>[];

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go('/'),
              ),
              title: const Text('Notifications'),
              actions: [
                TextButton(
                  onPressed: () =>
                      ref.read(lastSeenNotifProvider.notifier).markAllRead(),
                  child: const Text('Mark read'),
                ),
              ],
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(recentActivityProvider);
          if (user?.isColonyAdmin == true) {
            ref.invalidate(pendingMembersProvider);
          }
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
                if (!isMobile) ...[
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => ref
                          .read(lastSeenNotifProvider.notifier)
                          .markAllRead(),
                      icon: const Icon(Icons.done_all_rounded, size: 18),
                      label: const Text('Mark all as read'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (pending.isNotEmpty) ...[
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
                          leading: AppAvatar(name: m.name, imageUrl: m.avatarUrl),
                          title: Text(m.name,
                              style: theme.textTheme.titleSmall),
                          subtitle: Text(
                            m.apartment != null && m.apartment!.isNotEmpty
                                ? 'Unit ${m.apartment}'
                                : 'Waiting for verification',
                            style: theme.textTheme.bodySmall,
                          ),
                          trailing: ElevatedButton(
                            onPressed: () => _approve(context, ref, m),
                            child: const Text('Approve'),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
                const SectionHeader(title: 'Recent community updates'),
                const SizedBox(height: 8),
                activityAsync.when(
                  loading: () =>
                      const SkeletonListView(itemCount: 4, itemHeight: 72),
                  error: (err, _) => ErrorRetryView(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(recentActivityProvider),
                  ),
                  data: (items) {
                    if (items.isEmpty) {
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
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final item = items[i];
                          final unread =
                              item.createdAt.millisecondsSinceEpoch > lastSeenMs;
                          return ListTile(
                            tileColor:
                                unread ? c.primarySoft.withValues(alpha: 0.45) : null,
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
            ),
          ),
        ),
      ),
    );
  }
}

