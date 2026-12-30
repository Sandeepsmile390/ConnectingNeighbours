import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores UI preferences, saved bookmarks, notification read cursors,
/// postponed update versions, and lightweight offline JSON caches.
class PreferencesStorage {
  static const _themeKey = 'cn_theme_mode';
  static const _savedPostsKey = 'cn_saved_posts';
  static const _savedListingsKey = 'cn_saved_listings';
  static const _savedHostelsKey = 'cn_saved_hostels';
  static const _lastSeenNotifKey = 'cn_last_seen_notifications_ms';
  static const _seenSystemNotifIdsKey = 'cn_seen_system_notif_ids';
  static const _notifPrefMessagesKey = 'cn_notif_messages';
  static const _notifPrefAlertsKey = 'cn_notif_alerts';
  static const _notifPrefCommunityKey = 'cn_notif_community';
  static const _postponedVersionKey = 'cn_postponed_version';
  static const _cachePrefix = 'cn_cache_';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<String> getThemeMode() async {
    final p = await _prefs;
    return p.getString(_themeKey) ?? 'system';
  }

  Future<void> setThemeMode(String mode) async {
    final p = await _prefs;
    await p.setString(_themeKey, mode);
  }

  Future<Set<int>> getSavedPosts() => _readIdSet(_savedPostsKey);
  Future<Set<int>> getSavedListings() => _readIdSet(_savedListingsKey);
  Future<Set<int>> getSavedHostels() => _readIdSet(_savedHostelsKey);

  Future<void> setSavedPosts(Set<int> ids) => _writeIdSet(_savedPostsKey, ids);
  Future<void> setSavedListings(Set<int> ids) =>
      _writeIdSet(_savedListingsKey, ids);
  Future<void> setSavedHostels(Set<int> ids) => _writeIdSet(_savedHostelsKey, ids);

  Future<int> getLastSeenNotificationsMs() async {
    final p = await _prefs;
    return p.getInt(_lastSeenNotifKey) ?? 0;
  }

  Future<void> setLastSeenNotificationsMs(int ms) async {
    final p = await _prefs;
    await p.setInt(_lastSeenNotifKey, ms);
  }

  Future<Set<String>> getSeenSystemNotifIds() async {
    final p = await _prefs;
    return (p.getStringList(_seenSystemNotifIdsKey) ?? const <String>[]).toSet();
  }

  Future<void> setSeenSystemNotifIds(Set<String> ids) async {
    final p = await _prefs;
    final trimmed = ids.length > 200 ? ids.toList().sublist(ids.length - 200) : ids.toList();
    await p.setStringList(_seenSystemNotifIdsKey, trimmed);
  }

  Future<bool> getNotifPref(String channel) async {
    final p = await _prefs;
    return switch (channel) {
      'messages' => p.getBool(_notifPrefMessagesKey) ?? true,
      'alerts' => p.getBool(_notifPrefAlertsKey) ?? true,
      'community' => p.getBool(_notifPrefCommunityKey) ?? true,
      _ => true,
    };
  }

  Future<void> setNotifPref(String channel, bool enabled) async {
    final p = await _prefs;
    switch (channel) {
      case 'messages':
        await p.setBool(_notifPrefMessagesKey, enabled);
      case 'alerts':
        await p.setBool(_notifPrefAlertsKey, enabled);
      case 'community':
        await p.setBool(_notifPrefCommunityKey, enabled);
    }
  }

  Future<String?> getPostponedVersion() async {
    final p = await _prefs;
    return p.getString(_postponedVersionKey);
  }

  Future<void> setPostponedVersion(String version) async {
    final p = await _prefs;
    await p.setString(_postponedVersionKey, version);
  }

  Future<void> writeCache(String key, Object value) async {
    final p = await _prefs;
    await p.setString('$_cachePrefix$key', jsonEncode(value));
  }

  Future<dynamic> readCache(String key) async {
    final p = await _prefs;
    final raw = p.getString('$_cachePrefix$key');
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<Set<int>> _readIdSet(String key) async {
    final p = await _prefs;
    final list = p.getStringList(key) ?? const <String>[];
    return list.map(int.tryParse).whereType<int>().toSet();
  }

  Future<void> _writeIdSet(String key, Set<int> ids) async {
    final p = await _prefs;
    await p.setStringList(key, ids.map((e) => e.toString()).toList());
  }
}

