import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/url_utils.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/status_badge.dart';
import '../auth/auth_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _checkingUpdate = false;

  void _openEdit(NeighborhoodUser user) {
    final nameCtrl = TextEditingController(text: user.name);
    final aptCtrl = TextEditingController(text: user.apartment ?? '');
    final phoneCtrl = TextEditingController(text: user.phone ?? '');
    final bioCtrl = TextEditingController(text: user.bio ?? '');
    final linkedInCtrl = TextEditingController(text: user.linkedinUrl ?? '');
    final instaCtrl = TextEditingController(text: user.instagramUrl ?? '');
    final twitterCtrl = TextEditingController(text: user.twitterUrl ?? '');
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          20 + MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Edit profile',
                    style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: 16),
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (v) => Validators.required(v, label: 'Name'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: aptCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Flat / Unit'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Phone'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: bioCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Bio'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: linkedInCtrl,
                  decoration:
                      const InputDecoration(labelText: 'LinkedIn URL (optional)'),
                  validator: Validators.optionalUrl,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: instaCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Instagram URL (optional)'),
                  validator: Validators.optionalUrl,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: twitterCtrl,
                  decoration: const InputDecoration(
                      labelText: 'X / Twitter URL (optional)'),
                  validator: Validators.optionalUrl,
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    try {
                      final updated = await ref
                          .read(apiClientProvider)
                          .put<Map<String, dynamic>>(
                        ApiEndpoints.user(user.id),
                        data: {
                          'name': nameCtrl.text.trim(),
                          'apartment': aptCtrl.text.trim(),
                          'phone': phoneCtrl.text.trim(),
                          'bio': bioCtrl.text.trim(),
                          'linkedinUrl': linkedInCtrl.text.trim(),
                          'instagramUrl': instaCtrl.text.trim(),
                          'twitterUrl': twitterCtrl.text.trim(),
                        },
                      );
                      await ref
                          .read(authProvider.notifier)
                          .updateLocalUser(NeighborhoodUser.fromJson(updated));
                      ref.invalidate(membersProvider);
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                      }
                      if (mounted) {
                        showAppSnack(context, 'Profile updated');
                      }
                    } on ApiException catch (e) {
                      if (mounted) {
                        showAppSnack(context, e.message, isError: true);
                      }
                    }
                  },
                  child: const Text('Save profile'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _checkForUpdates() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      ref.invalidate(appVersionInfoProvider);
      final info = await ref.read(appVersionInfoProvider.future);
      if (!mounted) return;
      if (info == null) {
        showAppSnack(context, 'Could not check for updates right now.',
            isError: true);
        return;
      }
      if (isNewerVersion(info.latestVersion, AppConfig.appVersion)) {
        final shouldOpen = await showConfirmDialog(
          context,
          title: 'Update v${info.latestVersion} available',
          message: info.releaseNotes.isEmpty
              ? 'A newer version of Connecting Neighbors is ready.'
              : info.releaseNotes,
          confirmLabel: 'Download APK',
          cancelLabel: 'Later',
        );
        if (shouldOpen) {
          await openExternalUrl(info.apkUrl);
        }
      } else {
        showAppSnack(context, 'You are on the latest version (v${AppConfig.appVersion}).');
      }
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final user = ref.watch(authProvider).user;
    final themeMode = ref.watch(themeModeProvider);
    final savedPosts = ref.watch(savedPostsProvider);
    final savedListings = ref.watch(savedListingsProvider);
    final savedHostels = ref.watch(savedHostelsProvider);

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go('/'),
              ),
              title: const Text('Profile & Settings'),
            )
          : null,
      body: user == null
          ? const SizedBox.shrink()
          : SingleChildScrollView(
              child: PageContainer(
                maxWidth: 720,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              AppAvatar(
                                name: user.name,
                                imageUrl: user.avatarUrl,
                                size: 64,
                                showVerified: user.isVerified,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(user.name,
                                        style: theme.textTheme.headlineSmall),
                                    Text(
                                      '@${user.username}${user.apartment != null && user.apartment!.isNotEmpty ? " · Unit ${user.apartment}" : ""}',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      children: [
                                        if (user.isColonyAdmin)
                                          StatusBadge(
                                            label: 'Colony Admin',
                                            foreground: c.info,
                                            background: c.infoSoft,
                                          ),
                                        StatusBadge(
                                          label: user.isVerified
                                              ? 'Verified'
                                              : 'Pending approval',
                                          foreground: user.isVerified
                                              ? c.success
                                              : c.warning,
                                          background: user.isVerified
                                              ? c.successSoft
                                              : c.warningSoft,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (user.bio != null && user.bio!.trim().isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(user.bio!,
                                  style: theme.textTheme.bodyMedium),
                            ),
                          ],
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => _openEdit(user),
                              icon: const Icon(Icons.edit_outlined, size: 17),
                              label: const Text('Edit profile'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Appearance
                    Text('APPEARANCE', style: theme.textTheme.labelSmall),
                    const SizedBox(height: 8),
                    AppCard(
                      child: SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_outlined, size: 16),
                            label: Text('System'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_outlined, size: 16),
                            label: Text('Light'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_outlined, size: 16),
                            label: Text('Dark'),
                          ),
                        ],
                        selected: {themeMode},
                        onSelectionChanged: (s) => ref
                            .read(themeModeProvider.notifier)
                            .setMode(s.first),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Saved & App Info
                    Text('BOOKMARKS & APP', style: theme.textTheme.labelSmall),
                    const SizedBox(height: 8),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(Icons.bookmark_outline_rounded,
                                color: c.primary),
                            title: const Text('Saved items'),
                            subtitle: Text(
                              '${savedPosts.length} posts · ${savedListings.length} listings · ${savedHostels.length} hostels',
                            ),
                            trailing: Icon(Icons.chevron_right_rounded,
                                color: c.mutedText),
                            onTap: () => context.go('/feed'),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(Icons.system_update_rounded,
                                color: c.info),
                            title: const Text('Check for updates'),
                            subtitle: Text('Installed: v${AppConfig.appVersion} (build ${AppConfig.androidVersionCode})'),
                            trailing: _checkingUpdate
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : Icon(Icons.chevron_right_rounded,
                                    color: c.mutedText),
                            onTap: _checkForUpdates,
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(Icons.menu_book_outlined,
                                color: c.secondaryText),
                            title: const Text('Community Guidelines'),
                            trailing: Icon(Icons.chevron_right_rounded,
                                color: c.mutedText),
                            onTap: () => context.go('/guidelines'),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: Icon(Icons.rate_review_outlined,
                                color: c.warning),
                            title: const Text('Send feedback'),
                            trailing: Icon(Icons.chevron_right_rounded,
                                color: c.mutedText),
                            onTap: () => context.go('/feedback'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: 'Log out?',
                          message: 'You can sign back in with Google anytime.',
                          confirmLabel: 'Log out',
                          isDestructive: true,
                        );
                        if (ok) {
                          await ref.read(authProvider.notifier).logout();
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.danger,
                        side: BorderSide(color: c.danger.withValues(alpha: 0.4)),
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text('Log out'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

