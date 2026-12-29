import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';

class AuthState {
  const AuthState({
    this.user,
    this.isLoading = true,
    this.error,
  });

  final NeighborhoodUser? user;
  final bool isLoading;
  final String? error;

  bool get isAuthenticated => user != null;
  bool get needsOnboarding => user != null && user!.colonyId == null;

  AuthState copyWith({
    NeighborhoodUser? user,
    bool clearUser = false,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AuthNotifier extends Notifier<AuthState> {
  StreamSubscription<Uri>? _linkSub;
  AppLinks? _appLinks;

  @override
  AuthState build() {
    ref.onDispose(() => _linkSub?.cancel());
    _bootstrap();
    return const AuthState(isLoading: true);
  }

  Future<void> _bootstrap() async {
    try {
      // 1. Check URL fragment on Flutter Web (#token=...) delivered after Google OAuth
      if (kIsWeb) {
        final uri = Uri.base;
        final fragmentToken = _extractTokenFromFragment(uri.fragment);
        final queryToken = uri.queryParameters['token'];
        final incoming = fragmentToken ?? queryToken;
        if (incoming != null && incoming.isNotEmpty) {
          await ref.read(tokenStorageProvider).write(incoming);
        }
      } else {
        // 2. Listen for Android custom-scheme auth callbacks
        _appLinks = AppLinks();
        final initial = await _appLinks!.getInitialLink();
        if (initial != null) {
          await _handleIncomingUri(initial);
        }
        _linkSub = _appLinks!.uriLinkStream.listen(_handleIncomingUri);
      }

      // 3. Validate stored bearer token (or same-origin HTTP-only cookie on web)
      await refreshUser(setLoading: false);
    } catch (_) {
      state = const AuthState(isLoading: false);
    }
  }

  String? _extractTokenFromFragment(String fragment) {
    if (fragment.isEmpty) return null;
    final clean = fragment.startsWith('#') ? fragment.substring(1) : fragment;
    final normalized = clean.startsWith('?') ? clean.substring(1) : clean;
    final parsed = Uri.splitQueryString(normalized);
    return parsed['token'];
  }

  Future<void> _handleIncomingUri(Uri uri) async {
    if (uri.host != 'auth-callback' && !uri.path.contains('auth-callback')) {
      return;
    }
    final token = uri.queryParameters['token'] ?? _extractTokenFromFragment(uri.fragment);
    if (token != null && token.isNotEmpty) {
      await completeLoginWithToken(token);
    }
  }

  Future<void> completeLoginWithToken(String token) async {
    state = state.copyWith(isLoading: true, clearError: true);
    await ref.read(tokenStorageProvider).write(token);
    await refreshUser(setLoading: false);
  }

  Future<void> refreshUser({bool setLoading = false}) async {
    if (setLoading) {
      state = state.copyWith(isLoading: true, clearError: true);
    }
    try {
      final api = ref.read(apiClientProvider);
      final data = await api.get<Map<String, dynamic>>(ApiEndpoints.authMe);
      final user = NeighborhoodUser.fromJson(data);
      state = AuthState(user: user, isLoading: false);
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await ref.read(tokenStorageProvider).clear();
        state = const AuthState(isLoading: false);
      } else {
        state = state.copyWith(
          isLoading: false,
          error: e.isNetworkError ? e.message : null,
        );
      }
    } catch (_) {
      state = const AuthState(isLoading: false);
    }
  }

  Future<void> signInWithGoogle() async {
    state = state.copyWith(clearError: true);
    final base = AppConfig.normalizedApiBaseUrl;

    if (kIsWeb) {
      final returnUrl = '${Uri.base.origin}/#/auth-callback';
      final loginUri = Uri.parse(
        '$base${ApiEndpoints.login}?web_redirect=${Uri.encodeComponent(returnUrl)}',
      );
      await launchUrl(loginUri, webOnlyWindowName: '_self');
      return;
    }

    final loginUri = Uri.parse(
      '$base${ApiEndpoints.login}?mobile_redirect=${Uri.encodeComponent(AppConfig.mobileRedirectUri)}',
    );
    final launched = await launchUrl(
      loginUri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      state = state.copyWith(
        error: 'Could not open sign-in page. Please check your browser.',
      );
    }
  }

  Future<void> updateLocalUser(NeighborhoodUser updated) async {
    state = AuthState(user: updated, isLoading: false);
  }

  Future<void> logout() async {
    try {
      final api = ref.read(apiClientProvider);
      await api.post<dynamic>(ApiEndpoints.mobileLogout);
    } catch (_) {
      // Clear local session even if server call fails
    }
    await ref.read(tokenStorageProvider).clear();
    _invalidateCommunityProviders();
    state = const AuthState(isLoading: false);
  }

  void _invalidateCommunityProviders() {
    ref.invalidate(feedStatsProvider);
    ref.invalidate(recentActivityProvider);
    ref.invalidate(postsProvider);
    ref.invalidate(listingsProvider);
    ref.invalidate(eventsProvider);
    ref.invalidate(alertsProvider);
    ref.invalidate(resourcesProvider);
    ref.invalidate(hostelsProvider);
    ref.invalidate(membersProvider);
    ref.invalidate(coloniesProvider);
    ref.invalidate(pendingMembersProvider);
    ref.invalidate(conversationsProvider);
  }
}

final authProvider =
    NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);

