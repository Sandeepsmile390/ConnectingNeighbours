import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/alerts/alerts_screen.dart';
import '../../features/assistant/assistant_screen.dart';
import '../../features/auth/auth_callback_screen.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/auth/login_screen.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/colonies/colonies_screen.dart';
import '../../features/events/events_screen.dart';
import '../../features/feed/feed_screen.dart';
import '../../features/feedback/feedback_screen.dart';
import '../../features/guidelines/guidelines_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/hostels/hostels_screen.dart';
import '../../features/marketplace/marketplace_screen.dart';
import '../../features/members/members_screen.dart';
import '../../features/more/more_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/onboarding/colony_onboarding_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/resources/resources_screen.dart';
import '../../shared/widgets/adaptive_shell.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authProvider, (_, __) => notifyListeners());
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefreshNotifier(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final loc = state.matchedLocation;

      if (loc == '/auth-callback') return null;

      if (auth.isLoading) return null;

      if (!auth.isAuthenticated) {
        return loc == '/login' ? null : '/login';
      }

      if (auth.needsOnboarding) {
        return loc == '/onboarding' ? null : '/onboarding';
      }

      if (loc == '/login' || loc == '/onboarding') {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/auth-callback',
        builder: (_, state) => AuthCallbackScreen(
          token: state.uri.queryParameters['token'],
        ),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (_, __) => const ColonyOnboardingScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AdaptiveShell(
          currentPath: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
          GoRoute(path: '/feed', builder: (_, __) => const FeedScreen()),
          GoRoute(
            path: '/marketplace',
            builder: (_, __) => const MarketplaceScreen(),
          ),
          GoRoute(path: '/events', builder: (_, __) => const EventsScreen()),
          GoRoute(path: '/more', builder: (_, __) => const MoreScreen()),
          GoRoute(path: '/alerts', builder: (_, __) => const AlertsScreen()),
          GoRoute(
            path: '/resources',
            builder: (_, __) => const ResourcesScreen(),
          ),
          GoRoute(path: '/hostels', builder: (_, __) => const HostelsScreen()),
          GoRoute(
            path: '/colonies',
            builder: (_, __) => const ColoniesScreen(),
          ),
          GoRoute(path: '/members', builder: (_, __) => const MembersScreen()),
          GoRoute(
            path: '/chat',
            builder: (_, state) => ChatScreen(
              initialNeighborId:
                  int.tryParse(state.uri.queryParameters['neighborId'] ?? ''),
            ),
          ),
          GoRoute(
            path: '/assistant',
            builder: (_, __) => const AssistantScreen(),
          ),
          GoRoute(
            path: '/notifications',
            builder: (_, __) => const NotificationsScreen(),
          ),
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          GoRoute(
            path: '/guidelines',
            builder: (_, __) => const GuidelinesScreen(),
          ),
          GoRoute(
            path: '/feedback',
            builder: (_, __) => const FeedbackScreen(),
          ),
        ],
      ),
    ],
  );
});

