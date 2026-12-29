import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../features/auth/auth_provider.dart';
import '../providers/app_providers.dart';
import 'app_avatar.dart';

class NavDestinationItem {
  const NavDestinationItem({
    required this.label,
    required this.route,
    required this.icon,
    required this.selectedIcon,
    this.badgeCount = 0,
  });

  final String label;
  final String route;
  final IconData icon;
  final IconData selectedIcon;
  final int badgeCount;
}

/// Adaptive application shell:
/// - Desktop Web (>= 1080px): Persistent left sidebar + clean top bar
/// - Tablet (720–1079px): Compact navigation rail
/// - Mobile / Android (< 720px): Refined 5-tab bottom navigation bar
class AdaptiveShell extends ConsumerWidget {
  const AdaptiveShell({
    super.key,
    required this.currentPath,
    required this.child,
  });

  final String currentPath;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final themeMode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final conversations = ref.watch(conversationsProvider).value ?? const [];
    final alerts = ref.watch(alertsProvider).value ?? const [];
    final activity = ref.watch(recentActivityProvider).value ?? const [];
    final lastSeenMs = ref.watch(lastSeenNotifProvider);
    final pendingMembers = (user?.isColonyAdmin == true)
        ? (ref.watch(pendingMembersProvider).value ?? const [])
        : const [];

    final unreadMessages =
        conversations.fold<int>(0, (sum, conv) => sum + conv.unreadCount);
    final urgentAlerts = alerts
        .where((a) =>
            !a.isResolved &&
            (a.severity == 'emergency' || a.severity == 'high'))
        .length;
    final unreadActivity = activity
        .where((a) => a.createdAt.millisecondsSinceEpoch > lastSeenMs)
        .length;
    final pendingCount = pendingMembers.length;
    final notifBadge = pendingCount + unreadActivity;

    final allItems = <NavDestinationItem>[
      const NavDestinationItem(
        label: 'Home',
        route: '/',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
      ),
      const NavDestinationItem(
        label: 'Feed',
        route: '/feed',
        icon: Icons.forum_outlined,
        selectedIcon: Icons.forum_rounded,
      ),
      const NavDestinationItem(
        label: 'Market',
        route: '/marketplace',
        icon: Icons.storefront_outlined,
        selectedIcon: Icons.storefront_rounded,
      ),
      const NavDestinationItem(
        label: 'Events',
        route: '/events',
        icon: Icons.event_outlined,
        selectedIcon: Icons.event_rounded,
      ),
      NavDestinationItem(
        label: 'Messages',
        route: '/chat',
        icon: Icons.chat_bubble_outline_rounded,
        selectedIcon: Icons.chat_bubble_rounded,
        badgeCount: unreadMessages,
      ),
      NavDestinationItem(
        label: 'Safety Alerts',
        route: '/alerts',
        icon: Icons.shield_outlined,
        selectedIcon: Icons.shield_rounded,
        badgeCount: urgentAlerts,
      ),
      const NavDestinationItem(
        label: 'Resources',
        route: '/resources',
        icon: Icons.handshake_outlined,
        selectedIcon: Icons.handshake_rounded,
      ),
      const NavDestinationItem(
        label: 'Hostels & PG',
        route: '/hostels',
        icon: Icons.apartment_outlined,
        selectedIcon: Icons.apartment_rounded,
      ),
      NavDestinationItem(
        label: 'Colony Hub',
        route: '/colonies',
        icon: Icons.location_city_outlined,
        selectedIcon: Icons.location_city_rounded,
        badgeCount: pendingCount,
      ),
      const NavDestinationItem(
        label: 'Neighbors',
        route: '/members',
        icon: Icons.people_outline_rounded,
        selectedIcon: Icons.people_rounded,
      ),
      const NavDestinationItem(
        label: 'AI Guide',
        route: '/assistant',
        icon: Icons.auto_awesome_outlined,
        selectedIcon: Icons.auto_awesome_rounded,
      ),
      const NavDestinationItem(
        label: 'Guidelines',
        route: '/guidelines',
        icon: Icons.menu_book_outlined,
        selectedIcon: Icons.menu_book_rounded,
      ),
      const NavDestinationItem(
        label: 'Feedback',
        route: '/feedback',
        icon: Icons.rate_review_outlined,
        selectedIcon: Icons.rate_review_rounded,
      ),
    ];

    final mobileTabs = <NavDestinationItem>[
      const NavDestinationItem(
        label: 'Home',
        route: '/',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
      ),
      const NavDestinationItem(
        label: 'Feed',
        route: '/feed',
        icon: Icons.forum_outlined,
        selectedIcon: Icons.forum_rounded,
      ),
      const NavDestinationItem(
        label: 'Market',
        route: '/marketplace',
        icon: Icons.storefront_outlined,
        selectedIcon: Icons.storefront_rounded,
      ),
      const NavDestinationItem(
        label: 'Events',
        route: '/events',
        icon: Icons.event_outlined,
        selectedIcon: Icons.event_rounded,
      ),
      NavDestinationItem(
        label: 'More',
        route: '/more',
        icon: Icons.grid_view_outlined,
        selectedIcon: Icons.grid_view_rounded,
        badgeCount: unreadMessages + urgentAlerts + pendingCount,
      ),
    ];

    void toggleTheme() {
      final next =
          isDark ? ThemeMode.light : ThemeMode.dark;
      if (themeMode == next) {
        ref.read(themeModeProvider.notifier).setMode(ThemeMode.system);
      } else {
        ref.read(themeModeProvider.notifier).setMode(next);
      }
    }

    if (AppBreakpoints.isDesktop(context)) {
      return Scaffold(
        backgroundColor: c.background,
        body: Row(
          children: [
            _DesktopSidebar(
              items: allItems,
              currentPath: currentPath,
              userName: user?.name ?? 'Neighbor',
              userSubtitle: user?.isColonyAdmin == true
                  ? 'Colony Admin'
                  : (user?.apartment != null && user!.apartment!.isNotEmpty
                      ? 'Unit ${user.apartment}'
                      : 'Resident'),
              avatarUrl: user?.avatarUrl,
              isVerified: user?.isVerified == true,
              onLogout: () => ref.read(authProvider.notifier).logout(),
            ),
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: 60,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                    decoration: BoxDecoration(
                      color: c.surface,
                      border: Border(bottom: BorderSide(color: c.border)),
                    ),
                    child: Row(
                      children: [
                        Text(
                          _titleForRoute(currentPath),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
                          onPressed: toggleTheme,
                          icon: Icon(
                            isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                            color: c.secondaryText,
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Notifications',
                          onPressed: () => context.go('/notifications'),
                          icon: Badge(
                            isLabelVisible: notifBadge > 0,
                            label: Text(notifBadge > 99 ? '99+' : '$notifBadge'),
                            backgroundColor: c.danger,
                            child: Icon(
                              Icons.notifications_outlined,
                              color: c.secondaryText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          borderRadius: AppSpacing.pillRadius,
                          onTap: () => context.go('/profile'),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: AppAvatar(
                              name: user?.name ?? 'Neighbor',
                              imageUrl: user?.avatarUrl,
                              size: 32,
                              showVerified: user?.isVerified == true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (AppBreakpoints.isTablet(context)) {
      final railIndex = _activeTabIndex(mobileTabs, currentPath);
      return Scaffold(
        backgroundColor: c.background,
        body: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(right: BorderSide(color: c.border)),
              ),
              child: NavigationRail(
                backgroundColor: c.surface,
                selectedIndex: railIndex,
                labelType: NavigationRailLabelType.all,
                indicatorColor: c.primarySoft,
                onDestinationSelected: (i) => context.go(mobileTabs[i].route),
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 34,
                      height: 34,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                trailing: Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Notifications',
                            onPressed: () => context.go('/notifications'),
                            icon: Badge(
                              isLabelVisible: notifBadge > 0,
                              label: Text('$notifBadge'),
                              backgroundColor: c.danger,
                              child: const Icon(Icons.notifications_outlined),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Profile',
                            onPressed: () => context.go('/profile'),
                            icon: AppAvatar(
                              name: user?.name ?? 'N',
                              imageUrl: user?.avatarUrl,
                              size: 28,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                destinations: mobileTabs
                    .map(
                      (item) => NavigationRailDestination(
                        icon: Badge(
                          isLabelVisible: item.badgeCount > 0,
                          label: Text('${item.badgeCount}'),
                          backgroundColor: c.danger,
                          child: Icon(item.icon),
                        ),
                        selectedIcon: Badge(
                          isLabelVisible: item.badgeCount > 0,
                          label: Text('${item.badgeCount}'),
                          backgroundColor: c.danger,
                          child: Icon(item.selectedIcon, color: c.primary),
                        ),
                        label: Text(item.label),
                      ),
                    )
                    .toList(),
              ),
            ),
            Expanded(child: child),
          ],
        ),
      );
    }

    // Mobile / Android layout
    final showBottomNav = const {
      '/',
      '/feed',
      '/marketplace',
      '/events',
      '/more',
    }.contains(currentPath);

    return Scaffold(
      backgroundColor: c.background,
      body: child,
      bottomNavigationBar: showBottomNav
          ? Container(
              decoration: BoxDecoration(
                color: c.navBar,
                border: Border(top: BorderSide(color: c.border, width: 1)),
              ),
              child: SafeArea(
                top: false,
                child: NavigationBar(
                  height: 66,
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  indicatorColor: c.primarySoft,
                  elevation: 0,
                  selectedIndex: _activeTabIndex(mobileTabs, currentPath),
                  onDestinationSelected: (i) => context.go(mobileTabs[i].route),
                  destinations: mobileTabs
                      .map(
                        (item) => NavigationDestination(
                          icon: Badge(
                            isLabelVisible: item.badgeCount > 0,
                            label: Text(
                              item.badgeCount > 99 ? '99+' : '${item.badgeCount}',
                            ),
                            backgroundColor: c.danger,
                            child: Icon(item.icon, color: c.mutedText),
                          ),
                          selectedIcon: Badge(
                            isLabelVisible: item.badgeCount > 0,
                            label: Text(
                              item.badgeCount > 99 ? '99+' : '${item.badgeCount}',
                            ),
                            backgroundColor: c.danger,
                            child: Icon(item.selectedIcon, color: c.primary),
                          ),
                          label: item.label,
                        ),
                      )
                      .toList(),
                ),
              ),
            )
          : null,
    );
  }

  int _activeTabIndex(List<NavDestinationItem> tabs, String path) {
    final idx = tabs.indexWhere((t) => t.route == path);
    if (idx >= 0) return idx;
    return tabs.length - 1; // "More" for secondary routes
  }

  String _titleForRoute(String path) => switch (path) {
        '/' => 'Home',
        '/feed' => 'Community Feed',
        '/marketplace' => 'Marketplace',
        '/events' => 'Events',
        '/chat' => 'Messages',
        '/alerts' => 'Safety Alerts',
        '/resources' => 'Shared Resources',
        '/hostels' => 'Hostels & PG Rentals',
        '/colonies' => 'Colony Hub',
        '/members' => 'Neighbors Directory',
        '/assistant' => 'AI Neighborhood Guide',
        '/notifications' => 'Notifications',
        '/profile' => 'Profile & Settings',
        '/guidelines' => 'Community Guidelines',
        '/feedback' => 'Feedback',
        '/more' => 'More',
        _ => AppConfig.appName,
      };
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.items,
    required this.currentPath,
    required this.userName,
    required this.userSubtitle,
    this.avatarUrl,
    this.isVerified = false,
    required this.onLogout,
  });

  final List<NavDestinationItem> items;
  final String currentPath;
  final String userName;
  final String userSubtitle;
  final String? avatarUrl;
  final bool isVerified;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: AppSpacing.sidebarWidth,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(right: BorderSide(color: c.border)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/images/logo.png',
                    width: 34,
                    height: 34,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Neighbors',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          letterSpacing: -0.4,
                        ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              itemCount: items.length,
              itemBuilder: (_, i) {
                final item = items[i];
                final active = currentPath == item.route;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Material(
                    color: active ? c.primarySoft : Colors.transparent,
                    borderRadius: AppSpacing.controlRadius,
                    child: InkWell(
                      borderRadius: AppSpacing.controlRadius,
                      onTap: () => context.go(item.route),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              active ? item.selectedIcon : item.icon,
                              size: 20,
                              color: active ? c.primary : c.secondaryText,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight:
                                      active ? FontWeight.w600 : FontWeight.w500,
                                  color: active ? c.primary : c.foreground,
                                ),
                              ),
                            ),
                            if (item.badgeCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: c.danger,
                                  borderRadius: AppSpacing.pillRadius,
                                ),
                                child: Text(
                                  item.badgeCount > 99
                                      ? '99+'
                                      : '${item.badgeCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Material(
                  color: currentPath == '/profile'
                      ? c.primarySoft
                      : Colors.transparent,
                  borderRadius: AppSpacing.controlRadius,
                  child: InkWell(
                    borderRadius: AppSpacing.controlRadius,
                    onTap: () => context.go('/profile'),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          AppAvatar(
                            name: userName,
                            imageUrl: avatarUrl,
                            size: 36,
                            showVerified: isVerified,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  userName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  userSubtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: onLogout,
                    style: TextButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      foregroundColor: c.mutedText,
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Log out'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

