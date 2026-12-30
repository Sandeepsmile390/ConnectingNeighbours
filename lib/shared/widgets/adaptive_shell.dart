import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/services/app_update_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/nav_history.dart';
import '../../features/auth/auth_provider.dart';
import '../models/models.dart';
import '../providers/app_providers.dart';
import '../providers/notification_prefs_provider.dart';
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

/// Adaptive application shell with:
/// - Floating pill-shaped frosted bottom navigation dock on mobile (Android/phone web)
/// - Compact navigation rail on tablets (720–1079px)
/// - Full persistent sidebar + top bar on desktop web (>= 1080px)
/// - Hierarchical system Back button support (`BackNavigationStack`) -> Home -> exit app
/// - System notification channel initialization & AppState-aware polling
class AdaptiveShell extends ConsumerStatefulWidget {
  const AdaptiveShell({
    super.key,
    required this.currentPath,
    required this.child,
  });

  final String currentPath;
  final Widget child;

  /// Invokes the shell's hierarchical back stack so AppBar back arrows match
  /// the Android system Back button behavior.
  static void goBack(BuildContext context) {
    final state = context.findAncestorStateOfType<_AdaptiveShellState>();
    if (state != null) {
      state._handleSystemBack();
    } else {
      context.go('/');
    }
  }

  @override
  ConsumerState<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends ConsumerState<AdaptiveShell>
    with WidgetsBindingObserver {
  final BackNavigationStack _navStack = BackNavigationStack();
  Timer? _pollTimer;
  bool _foreground = true;
  bool _primedNotifications = false;
  Set<String> _seenIds = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _navStack.recordVisit(widget.currentPath);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initSystemServices());
  }

  @override
  void didUpdateWidget(covariant AdaptiveShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentPath != oldWidget.currentPath) {
      _navStack.recordVisit(widget.currentPath);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _pollUpdates(silentInitial: false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _initSystemServices() async {
    _seenIds = await ref.read(prefsStorageProvider).getSeenSystemNotifIds();
    await NotificationService.instance.initialize(
      onTap: (payload) {
        if (!mounted) return;
        if (payload.startsWith('install_update:')) {
          final path = payload.substring('install_update:'.length);
          ref.read(appUpdateProvider.notifier).installDownloadedApk(path);
          return;
        }
        if (payload == 'update_progress') {
          context.go('/profile');
          return;
        }
        if (payload.startsWith('/')) {
          context.go(payload);
        }
      },
    );

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await NotificationService.instance.requestPermission();
    }

    // Perform silent background update check once per session
    ref.read(appUpdateProvider.notifier).checkForUpdates(silent: true);

    // Prime seen IDs silently so existing items don't spam notifications on boot
    await _pollUpdates(silentInitial: true);

    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      AppConfig.activityPollInterval,
      (_) => _pollUpdates(silentInitial: false),
    );
  }

  Future<void> _pollUpdates({required bool silentInitial}) async {
    if (!mounted || !_foreground) return;
    final auth = ref.read(authProvider);
    if (!auth.isAuthenticated || auth.needsOnboarding) return;

    try {
      final prefs = ref.read(notificationPrefsProvider);
      ref.invalidate(conversationsProvider);
      ref.invalidate(alertsProvider);
      ref.invalidate(recentActivityProvider);

      final conversations = await ref
          .read(conversationsProvider.future)
          .catchError((_) => const <Conversation>[]);
      final alerts = await ref
          .read(alertsProvider.future)
          .catchError((_) => const <SafetyAlert>[]);
      final activity = await ref
          .read(recentActivityProvider.future)
          .catchError((_) => const <ActivityItem>[]);

      bool changed = false;

      for (final cv in conversations) {
        if (cv.unreadCount <= 0) continue;
        final key = 'msg:${cv.lastMessage.id}';
        if (!_seenIds.add(key)) continue;
        changed = true;
        if (_primedNotifications && !silentInitial && prefs.messages) {
          await NotificationService.instance.showMessage(
            id: cv.lastMessage.id,
            title: cv.neighbor.name,
            body: cv.lastMessage.content,
            payload: '/chat?neighborId=${cv.neighbor.id}',
          );
        }
      }

      for (final alert in alerts) {
        if (alert.isResolved) continue;
        final key = 'alert:${alert.id}';
        if (!_seenIds.add(key)) continue;
        changed = true;
        if (_primedNotifications && !silentInitial && prefs.alerts) {
          final isUrgent =
              alert.severity == 'emergency' || alert.severity == 'high';
          await NotificationService.instance.showAlert(
            id: 20000 + alert.id,
            title: isUrgent ? 'Safety Alert: ${alert.title}' : alert.title,
            body: alert.description,
            payload: '/alerts',
          );
        }
      }

      for (final item in activity) {
        if (item.type == 'alert') continue;
        final key = 'act:${item.id}';
        if (!_seenIds.add(key)) continue;
        changed = true;
        if (_primedNotifications && !silentInitial && prefs.community) {
          await NotificationService.instance.showCommunity(
            id: 40000 + item.id.hashCode.abs() % 50000,
            title: '${item.actorName} · ${item.title}',
            body: item.description,
            payload: item.route,
          );
        }
      }

      _primedNotifications = true;
      if (changed) {
        await ref
            .read(prefsStorageProvider)
            .setSeenSystemNotifIds(_seenIds);
      }
    } catch (_) {
      // Fail quietly on background polling
    }
  }

  void _handleSystemBack() {
    final target = _navStack.popTarget(widget.currentPath);
    if (target == null) {
      SystemNavigator.pop();
      return;
    }
    context.go(target);
  }

  @override
  Widget build(BuildContext context) {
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
      final next = isDark ? ThemeMode.light : ThemeMode.dark;
      ref
          .read(themeModeProvider.notifier)
          .setMode(themeMode == next ? ThemeMode.system : next);
    }

    Widget shellBody;

    if (AppBreakpoints.isDesktop(context)) {
      shellBody = Scaffold(
        backgroundColor: c.background,
        body: Row(
          children: [
            _DesktopSidebar(
              items: allItems,
              currentPath: widget.currentPath,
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                    decoration: BoxDecoration(
                      color: c.surface,
                      border: Border(bottom: BorderSide(color: c.border)),
                    ),
                    child: Row(
                      children: [
                        Text(
                          _titleForRoute(widget.currentPath),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: isDark
                              ? 'Switch to light mode'
                              : 'Switch to dark mode',
                          onPressed: toggleTheme,
                          icon: Icon(
                            isDark
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined,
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
                  Expanded(child: widget.child),
                ],
              ),
            ),
          ],
        ),
      );
    } else if (AppBreakpoints.isTablet(context)) {
      final railIndex = _activeTabIndex(mobileTabs, widget.currentPath);
      shellBody = Scaffold(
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
            Expanded(child: widget.child),
          ],
        ),
      );
    } else {
      final showPillNav = const {
        '/',
        '/feed',
        '/marketplace',
        '/events',
        '/more',
      }.contains(widget.currentPath);
      final selectedIdx = _activeTabIndex(mobileTabs, widget.currentPath);

      shellBody = Scaffold(
        backgroundColor: c.background,
        extendBody: showPillNav,
        body: widget.child,
        bottomNavigationBar: showPillNav
            ? _FloatingPillNavBar(
                items: mobileTabs,
                selectedIndex: selectedIdx,
                onSelect: (index) {
                  final target = mobileTabs[index].route;
                  if (target == widget.currentPath) return;
                  HapticFeedback.selectionClick();
                  context.go(target);
                },
              )
            : null,
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleSystemBack();
      },
      child: shellBody,
    );
  }

  int _activeTabIndex(List<NavDestinationItem> tabs, String path) {
    final idx = tabs.indexWhere((t) => t.route == path);
    if (idx >= 0) return idx;
    return tabs.length - 1;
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

/// Floating frosted pill-shaped bottom navigation bar with smooth spring-like
/// expanding active tab indicator.
class _FloatingPillNavBar extends StatelessWidget {
  const _FloatingPillNavBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<NavDestinationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 260);

    return RepaintBoundary(
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: Container(
            height: 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  decoration: BoxDecoration(
                    color: (isDark ? c.surfaceElevated : Colors.white)
                        .withValues(alpha: isDark ? 0.86 : 0.90),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: c.border.withValues(alpha: isDark ? 0.8 : 0.9),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(items.length, (i) {
                      final item = items[i];
                      final selected = i == selectedIndex;

                      return Expanded(
                        flex: selected ? 16 : 10,
                        child: Semantics(
                          button: true,
                          selected: selected,
                          label: item.label,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(26),
                            onTap: () => onSelect(i),
                            child: AnimatedContainer(
                              duration: duration,
                              curve: Curves.easeOutCubic,
                              height: 50,
                              padding: EdgeInsets.symmetric(
                                horizontal: selected ? 10 : 4,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? c.primarySoft
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(26),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedScale(
                                    scale: selected ? 1.06 : 0.96,
                                    duration: duration,
                                    curve: Curves.easeOutBack,
                                    child: Badge(
                                      isLabelVisible: item.badgeCount > 0,
                                      label: Text(
                                        item.badgeCount > 99
                                            ? '99+'
                                            : '${item.badgeCount}',
                                        style: const TextStyle(fontSize: 9.5),
                                      ),
                                      backgroundColor: c.danger,
                                      child: Icon(
                                        selected
                                            ? item.selectedIcon
                                            : item.icon,
                                        size: 21,
                                        color: selected
                                            ? c.primary
                                            : c.mutedText,
                                      ),
                                    ),
                                  ),
                                  AnimatedSize(
                                    duration: duration,
                                    curve: Curves.easeOutCubic,
                                    child: selected
                                        ? Flexible(
                                            child: Padding(
                                              padding: const EdgeInsets.only(
                                                  left: 6),
                                              child: Text(
                                                item.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: c.primary,
                                                  letterSpacing: -0.1,
                                                ),
                                              ),
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
                                  fontWeight: active
                                      ? FontWeight.w600
                                      : FontWeight.w500,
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
