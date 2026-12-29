import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/storage/preferences_storage.dart';
import '../../core/storage/token_storage.dart';
import '../../core/utils/formatters.dart';
import '../models/models.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

final prefsStorageProvider =
    Provider<PreferencesStorage>((ref) => PreferencesStorage());

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStorage = ref.read(tokenStorageProvider);
  return ApiClient(tokenGetter: tokenStorage.read);
});

/// Theme mode persistence (Light / Dark / System).
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    _restore();
    return ThemeMode.system;
  }

  Future<void> _restore() async {
    final raw = await ref.read(prefsStorageProvider).getThemeMode();
    state = switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await ref.read(prefsStorageProvider).setThemeMode(raw);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

/// Saved bookmark sets persisted locally.
class SavedIdsNotifier extends Notifier<Set<int>> {
  SavedIdsNotifier(this._loader, this._saver);

  final Future<Set<int>> Function(PreferencesStorage s) _loader;
  final Future<void> Function(PreferencesStorage s, Set<int> ids) _saver;

  @override
  Set<int> build() {
    _restore();
    return const <int>{};
  }

  Future<void> _restore() async {
    state = await _loader(ref.read(prefsStorageProvider));
  }

  Future<bool> toggle(int id) async {
    final next = Set<int>.from(state);
    final added = next.add(id);
    if (!added) next.remove(id);
    state = next;
    await _saver(ref.read(prefsStorageProvider), next);
    return added;
  }
}

final savedPostsProvider = NotifierProvider<SavedIdsNotifier, Set<int>>(
  () => SavedIdsNotifier(
    (s) => s.getSavedPosts(),
    (s, ids) => s.setSavedPosts(ids),
  ),
);

final savedListingsProvider = NotifierProvider<SavedIdsNotifier, Set<int>>(
  () => SavedIdsNotifier(
    (s) => s.getSavedListings(),
    (s, ids) => s.setSavedListings(ids),
  ),
);

final savedHostelsProvider = NotifierProvider<SavedIdsNotifier, Set<int>>(
  () => SavedIdsNotifier(
    (s) => s.getSavedHostels(),
    (s, ids) => s.setSavedHostels(ids),
  ),
);

/// Notification read cursor.
class LastSeenNotifNotifier extends Notifier<int> {
  @override
  int build() {
    _restore();
    return DateTime.now().millisecondsSinceEpoch;
  }

  Future<void> _restore() async {
    final ms = await ref.read(prefsStorageProvider).getLastSeenNotificationsMs();
    if (ms > 0) state = ms;
  }

  Future<void> markAllRead() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    state = now;
    await ref.read(prefsStorageProvider).setLastSeenNotificationsMs(now);
  }
}

final lastSeenNotifProvider =
    NotifierProvider<LastSeenNotifNotifier, int>(LastSeenNotifNotifier.new);

/// Cached app version check (only offers genuinely newer semver builds).
final appVersionInfoProvider = FutureProvider<AppVersionInfo?>((ref) async {
  try {
    final api = ref.read(apiClientProvider);
    final data = await api.get<Map<String, dynamic>>(ApiEndpoints.appVersion);
    return AppVersionInfo.fromJson(data);
  } catch (_) {
    return null;
  }
});

final availableUpdateProvider = FutureProvider<AppVersionInfo?>((ref) async {
  final info = await ref.watch(appVersionInfoProvider.future);
  if (info == null) return null;
  if (!isNewerVersion(info.latestVersion, AppConfig.appVersion)) return null;
  final postponed = await ref.read(prefsStorageProvider).getPostponedVersion();
  if (postponed == info.latestVersion) return null;
  return info;
});

/// Core community data providers with graceful offline cache fallback.
List<T> _parseList<T>(dynamic raw, T Function(Map<String, dynamic>) fromJson) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map((e) => fromJson(e.cast<String, dynamic>()))
      .toList();
}

final feedStatsProvider = FutureProvider<FeedStats>((ref) async {
  final api = ref.read(apiClientProvider);
  final prefs = ref.read(prefsStorageProvider);
  try {
    final data = await api.get<Map<String, dynamic>>(ApiEndpoints.feedStats);
    await prefs.writeCache('feed_stats', data);
    return FeedStats.fromJson(data);
  } catch (_) {
    final cached = await prefs.readCache('feed_stats');
    if (cached is Map) return FeedStats.fromJson(cached.cast<String, dynamic>());
    rethrow;
  }
});

final recentActivityProvider = FutureProvider<List<ActivityItem>>((ref) async {
  final api = ref.read(apiClientProvider);
  final prefs = ref.read(prefsStorageProvider);
  try {
    final data = await api.get<dynamic>(ApiEndpoints.feedActivity);
    if (data is List) await prefs.writeCache('feed_activity', data);
    return _parseList(data, ActivityItem.fromJson);
  } catch (_) {
    final cached = await prefs.readCache('feed_activity');
    if (cached is List) return _parseList(cached, ActivityItem.fromJson);
    rethrow;
  }
});

final postsProvider = FutureProvider<List<CommunityPost>>((ref) async {
  final api = ref.read(apiClientProvider);
  final prefs = ref.read(prefsStorageProvider);
  try {
    final data = await api.get<dynamic>(ApiEndpoints.posts);
    if (data is List) await prefs.writeCache('posts', data);
    return _parseList(data, CommunityPost.fromJson);
  } catch (_) {
    final cached = await prefs.readCache('posts');
    if (cached is List) return _parseList(cached, CommunityPost.fromJson);
    rethrow;
  }
});

final listingsProvider = FutureProvider<List<MarketplaceListing>>((ref) async {
  final api = ref.read(apiClientProvider);
  final prefs = ref.read(prefsStorageProvider);
  try {
    final data = await api.get<dynamic>(ApiEndpoints.marketplace);
    if (data is List) await prefs.writeCache('marketplace', data);
    return _parseList(data, MarketplaceListing.fromJson);
  } catch (_) {
    final cached = await prefs.readCache('marketplace');
    if (cached is List) return _parseList(cached, MarketplaceListing.fromJson);
    rethrow;
  }
});

final eventsProvider = FutureProvider<List<CommunityEvent>>((ref) async {
  final api = ref.read(apiClientProvider);
  final prefs = ref.read(prefsStorageProvider);
  try {
    final data = await api.get<dynamic>(ApiEndpoints.events);
    if (data is List) await prefs.writeCache('events', data);
    return _parseList(data, CommunityEvent.fromJson);
  } catch (_) {
    final cached = await prefs.readCache('events');
    if (cached is List) return _parseList(cached, CommunityEvent.fromJson);
    rethrow;
  }
});

final alertsProvider = FutureProvider<List<SafetyAlert>>((ref) async {
  final api = ref.read(apiClientProvider);
  final prefs = ref.read(prefsStorageProvider);
  try {
    final data = await api.get<dynamic>(ApiEndpoints.alerts);
    if (data is List) await prefs.writeCache('alerts', data);
    return _parseList(data, SafetyAlert.fromJson);
  } catch (_) {
    final cached = await prefs.readCache('alerts');
    if (cached is List) return _parseList(cached, SafetyAlert.fromJson);
    rethrow;
  }
});

final resourcesProvider = FutureProvider<List<SharedResource>>((ref) async {
  final api = ref.read(apiClientProvider);
  final prefs = ref.read(prefsStorageProvider);
  try {
    final data = await api.get<dynamic>(ApiEndpoints.resources);
    if (data is List) await prefs.writeCache('resources', data);
    return _parseList(data, SharedResource.fromJson);
  } catch (_) {
    final cached = await prefs.readCache('resources');
    if (cached is List) return _parseList(cached, SharedResource.fromJson);
    rethrow;
  }
});

final hostelsProvider = FutureProvider<List<HostelListing>>((ref) async {
  final api = ref.read(apiClientProvider);
  final prefs = ref.read(prefsStorageProvider);
  try {
    final data = await api.get<dynamic>(ApiEndpoints.hostels);
    if (data is List) await prefs.writeCache('hostels', data);
    return _parseList(data, HostelListing.fromJson);
  } catch (_) {
    final cached = await prefs.readCache('hostels');
    if (cached is List) return _parseList(cached, HostelListing.fromJson);
    rethrow;
  }
});

final membersProvider = FutureProvider<List<NeighborhoodUser>>((ref) async {
  final api = ref.read(apiClientProvider);
  final data = await api.get<dynamic>(ApiEndpoints.users);
  return _parseList(data, NeighborhoodUser.fromJson);
});

final coloniesProvider = FutureProvider<List<Colony>>((ref) async {
  final api = ref.read(apiClientProvider);
  final data = await api.get<dynamic>(ApiEndpoints.colonies);
  return _parseList(data, Colony.fromJson);
});

final pendingMembersProvider =
    FutureProvider<List<NeighborhoodUser>>((ref) async {
  final api = ref.read(apiClientProvider);
  final data = await api.get<dynamic>(ApiEndpoints.pendingMembers);
  return _parseList(data, NeighborhoodUser.fromJson);
});

final conversationsProvider = FutureProvider<List<Conversation>>((ref) async {
  final api = ref.read(apiClientProvider);
  final data = await api.get<dynamic>(ApiEndpoints.conversations);
  return _parseList(data, Conversation.fromJson);
});

