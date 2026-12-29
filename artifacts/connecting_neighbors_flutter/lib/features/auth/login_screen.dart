import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/url_utils.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_card.dart';
import 'auth_provider.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final auth = ref.watch(authProvider);
    final versionInfo = ref.watch(appVersionInfoProvider).value;
    final isDesktop = AppBreakpoints.isDesktop(context);
    final themeMode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 56 : 20,
                vertical: isDesktop ? 48 : 32,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Minimal Header
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: Image.asset(
                              'assets/images/logo.png',
                              width: 38,
                              height: 38,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            AppConfig.appName,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: isDark ? 'Light mode' : 'Dark mode',
                            onPressed: () {
                              final next =
                                  isDark ? ThemeMode.light : ThemeMode.dark;
                              ref
                                  .read(themeModeProvider.notifier)
                                  .setMode(themeMode == next ? ThemeMode.system : next);
                            },
                            icon: Icon(
                              isDark
                                  ? Icons.light_mode_outlined
                                  : Icons.dark_mode_outlined,
                              color: c.secondaryText,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: isDesktop ? 64 : 40),

                      // Hero + Sign-In Card
                      if (isDesktop)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              flex: 6,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 48),
                                child: _HeroCopy(),
                              ),
                            ),
                            Expanded(
                              flex: 5,
                              child: _SignInCard(
                                authError: auth.error,
                                isLoading: auth.isLoading,
                                versionLabel: versionInfo?.latestVersion,
                                apkUrl: versionInfo?.apkUrl,
                                onSignIn: () => ref
                                    .read(authProvider.notifier)
                                    .signInWithGoogle(),
                                onRetrySession: () => ref
                                    .read(authProvider.notifier)
                                    .refreshUser(setLoading: true),
                              ),
                            ),
                          ],
                        )
                      else ...[
                        _HeroCopy(),
                        const SizedBox(height: 28),
                        _SignInCard(
                          authError: auth.error,
                          isLoading: auth.isLoading,
                          versionLabel: versionInfo?.latestVersion,
                          apkUrl: versionInfo?.apkUrl,
                          onSignIn: () => ref
                              .read(authProvider.notifier)
                              .signInWithGoogle(),
                          onRetrySession: () => ref
                              .read(authProvider.notifier)
                              .refreshUser(setLoading: true),
                        ),
                      ],

                      SizedBox(height: isDesktop ? 64 : 40),
                      // Feature Highlights
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth >= 820
                              ? 3
                              : constraints.maxWidth >= 520
                                  ? 2
                                  : 1;
                          const gap = 16.0;
                          final itemWidth =
                              (constraints.maxWidth - (gap * (cols - 1))) / cols;
                          const features = [
                            (
                              Icons.verified_user_outlined,
                              'Verified residents',
                              'Every colony is moderated by its own administrator so only real neighbors join.',
                            ),
                            (
                              Icons.storefront_outlined,
                              'Local marketplace',
                              'Buy, sell, rent, or give away items inside your society with INR pricing.',
                            ),
                            (
                              Icons.shield_outlined,
                              'Safety & quick alerts',
                              'Broadcast urgent updates, coordinate events, and lend tools in one calm hub.',
                            ),
                          ];
                          return Wrap(
                            spacing: gap,
                            runSpacing: gap,
                            children: features
                                .map(
                                  (f) => SizedBox(
                                    width: itemWidth,
                                    child: AppCard(
                                      padding: const EdgeInsets.all(20),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: c.primarySoft,
                                              borderRadius:
                                                  BorderRadius.circular(11),
                                            ),
                                            child: Icon(
                                              f.$1,
                                              size: 20,
                                              color: c.primary,
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          Text(
                                            f.$2,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            f.$3,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCopy extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: c.primarySoft,
            borderRadius: AppSpacing.pillRadius,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.location_on_rounded, size: 14, color: c.primary),
              const SizedBox(width: 6),
              Text(
                'Hyperlocal community platform',
                style: TextStyle(
                  color: c.primary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'A calmer home for your neighborhood.',
          style: theme.textTheme.displaySmall?.copyWith(
            fontSize: AppBreakpoints.isDesktop(context) ? 44 : 32,
            height: 1.08,
            letterSpacing: -1.1,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Stay updated on colony announcements, trade locally, RSVP to events, share resources, and reach verified neighbors — seamlessly across Android and Web.',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: c.secondaryText,
            height: 1.55,
          ),
        ),
      ],
    );
  }
}

class _SignInCard extends StatelessWidget {
  const _SignInCard({
    required this.onSignIn,
    required this.onRetrySession,
    required this.isLoading,
    this.authError,
    this.versionLabel,
    this.apkUrl,
  });

  final VoidCallback onSignIn;
  final VoidCallback onRetrySession;
  final bool isLoading;
  final String? authError;
  final String? versionLabel;
  final String? apkUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(24),
          radius: AppSpacing.radiusXl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Sign in to continue', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 6),
              Text(
                'Use your Google account to verify your identity. You can register a new colony or join an existing one right after sign-in.',
                style: theme.textTheme.bodyMedium,
              ),
              if (authError != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.dangerSoft,
                    borderRadius: AppSpacing.controlRadius,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline_rounded,
                          size: 18, color: c.danger),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          authError!,
                          style: TextStyle(
                            color: c.danger,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: onRetrySession,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: isLoading ? null : onSignIn,
                icon: isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.login_rounded, size: 20),
                label: Text(
                  isLoading ? 'Checking session...' : 'Continue with Google',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'No passwords stored in the app. Authentication is secured via OAuth 2.0 with PKCE.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        if (apkUrl != null && apkUrl!.isNotEmpty) ...[
          const SizedBox(height: 12),
          AppCard(
            padding: const EdgeInsets.all(16),
            color: c.successSoft.withValues(alpha: 0.45),
            borderColor: c.success.withValues(alpha: 0.25),
            onTap: () => openExternalUrl(apkUrl),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.success.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.android_rounded, color: c.success, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Android app ${versionLabel != null ? "v$versionLabel" : ""}',
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        'Download the official APK directly',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.download_rounded, color: c.success, size: 20),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

