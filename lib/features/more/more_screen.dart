import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../auth/auth_provider.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final theme = Theme.of(context);
    final user = ref.watch(authProvider).user;

    final conversations = ref.watch(conversationsProvider).value ?? const [];
    final alerts = ref.watch(alertsProvider).value ?? const [];
    final pending = (user?.isColonyAdmin == true)
        ? (ref.watch(pendingMembersProvider).value ?? const [])
        : const [];

    final unreadMessages =
        conversations.fold<int>(0, (sum, conv) => sum + conv.unreadCount);
    final urgentAlerts = alerts
        .where((a) =>
            !a.isResolved &&
            (a.severity == 'emergency' || a.severity == 'high'))
        .length;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(title: const Text('More')),
      body: RefreshIndicator(
        color: c.primary,
        onRefresh: () async {
          ref.invalidate(conversationsProvider);
          ref.invalidate(alertsProvider);
          if (user?.isColonyAdmin == true) {
            ref.invalidate(pendingMembersProvider);
          }
          await ref.read(authProvider.notifier).refreshUser();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: PageContainer(
            maxWidth: 680,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              // Profile Card
              AppCard(
                onTap: () => context.go('/profile'),
                child: Row(
                  children: [
                    AppAvatar(
                      name: user?.name ?? 'Neighbor',
                      imageUrl: user?.avatarUrl,
                      size: 52,
                      showVerified: user?.isVerified == true,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? 'Neighbor',
                            style: theme.textTheme.titleLarge,
                          ),
                          Text(
                            user?.isColonyAdmin == true
                                ? 'Colony Administrator'
                                : (user?.isVerified == true
                                    ? 'Verified Resident'
                                    : 'Pending Verification'),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: c.mutedText),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              _Group(
                title: 'Community',
                items: [
                  _MoreItem('Messages', 'Direct chats with neighbors',
                      Icons.chat_bubble_outline_rounded, c.primary, '/chat',
                      badge: unreadMessages),
                  _MoreItem('Safety Alerts', 'Emergency & neighborhood notices',
                      Icons.shield_outlined, c.danger, '/alerts',
                      badge: urgentAlerts),
                  _MoreItem('Shared Resources', 'Rides, tools & services',
                      Icons.handshake_outlined, c.success, '/resources'),
                  _MoreItem('Hostels & PG Rentals', 'Nearby accommodations',
                      Icons.apartment_outlined, c.info, '/hostels'),
                  _MoreItem('Neighbors Directory', 'Find verified residents',
                      Icons.people_outline_rounded, c.secondaryText, '/members'),
                  _MoreItem('Colony Hub', 'Colony info & member approvals',
                      Icons.location_city_outlined, c.primary, '/colonies',
                      badge: pending.length),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              _Group(
                title: 'Tools & Support',
                items: [
                  _MoreItem('AI Neighborhood Guide', 'Ask about your colony',
                      Icons.auto_awesome_outlined, c.primary, '/assistant'),
                  _MoreItem('Notifications', 'Recent updates & approvals',
                      Icons.notifications_outlined, c.info, '/notifications'),
                  _MoreItem('Community Guidelines', 'Trust & safety standards',
                      Icons.menu_book_outlined, c.secondaryText, '/guidelines'),
                  _MoreItem('Send Feedback', 'Report bugs or share ideas',
                      Icons.rate_review_outlined, c.warning, '/feedback'),
                ],
              ),
              const SizedBox(height: 104),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _MoreItem {
  const _MoreItem(
    this.title,
    this.subtitle,
    this.icon,
    this.color,
    this.route, {
    this.badge = 0,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String route;
  final int badge;
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.items});

  final String title;
  final List<_MoreItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final item = items[i];
              return ListTile(
                onTap: () => context.go(item.route),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(item.icon, size: 20, color: item.color),
                ),
                title: Text(
                  item.title,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                subtitle: Text(
                  item.subtitle,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (item.badge > 0)
                      Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.danger,
                          borderRadius: AppSpacing.pillRadius,
                        ),
                        child: Text(
                          item.badge > 99 ? '99+' : '${item.badge}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                      ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: c.mutedText,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

