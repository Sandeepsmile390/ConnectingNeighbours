import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_providers.dart';

class NotificationPrefs {
  const NotificationPrefs({
    this.messages = true,
    this.alerts = true,
    this.community = true,
  });

  final bool messages;
  final bool alerts;
  final bool community;

  NotificationPrefs copyWith({
    bool? messages,
    bool? alerts,
    bool? community,
  }) =>
      NotificationPrefs(
        messages: messages ?? this.messages,
        alerts: alerts ?? this.alerts,
        community: community ?? this.community,
      );
}

class NotificationPrefsNotifier extends Notifier<NotificationPrefs> {
  @override
  NotificationPrefs build() {
    _restore();
    return const NotificationPrefs();
  }

  Future<void> _restore() async {
    final s = ref.read(prefsStorageProvider);
    final m = await s.getNotifPref('messages');
    final a = await s.getNotifPref('alerts');
    final c = await s.getNotifPref('community');
    state = NotificationPrefs(messages: m, alerts: a, community: c);
  }

  Future<void> toggle(String channel, bool value) async {
    final s = ref.read(prefsStorageProvider);
    await s.setNotifPref(channel, value);
    state = switch (channel) {
      'messages' => state.copyWith(messages: value),
      'alerts' => state.copyWith(alerts: value),
      'community' => state.copyWith(community: value),
      _ => state,
    };
  }
}

final notificationPrefsProvider =
    NotifierProvider<NotificationPrefsNotifier, NotificationPrefs>(
  NotificationPrefsNotifier.new,
);

