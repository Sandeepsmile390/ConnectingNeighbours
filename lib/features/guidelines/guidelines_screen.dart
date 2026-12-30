import 'package:flutter/material.dart';
import '../../shared/widgets/adaptive_shell.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';

class GuidelinesScreen extends StatelessWidget {
  const GuidelinesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);

    final sections = [
      (
        'Colony Verification & Badges',
        'How we maintain safety and authenticity.',
        Icons.verified_user_outlined,
        c.primary,
        c.primarySoft,
        const [
          'Every member must select and join their residential colony or neighborhood.',
          'New residents start as Pending until approved by the Colony Administrator.',
          'Once verified, a green check badge appears next to your name across the app.',
        ],
      ),
      (
        'Community Standards',
        'Rules for a respectful, neighborly space.',
        Icons.groups_outlined,
        c.info,
        c.infoSoft,
        const [
          'Be kind and respectful. Harassment, hate speech, or abuse is not tolerated.',
          'Keep posts relevant to your colony and immediate neighborhood.',
          'No spam, unsolicited promotions, or unauthorized advertisements.',
          'Resolve personal disagreements privately through Direct Messaging.',
        ],
      ),
      (
        'Marketplace & Resource Sharing',
        'Safe trading and responsible lending.',
        Icons.handshake_outlined,
        c.success,
        c.successSoft,
        const [
          'Describe items honestly with clear Indian Rupee pricing or mark them Free.',
          'Return borrowed tools and resources on time and in good condition.',
          'Meet in well-lit public areas inside your colony for handovers.',
        ],
      ),
    ];

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => AdaptiveShell.goBack(context),
              ),
              title: const Text('Guidelines'),
            )
          : null,
      body: SingleChildScrollView(
        child: PageContainer(
          maxWidth: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Community Guidelines',
                  style: theme.textTheme.headlineMedium),
              const SizedBox(height: 6),
              Text(
                'Shared principles that keep Connecting Neighbors calm, safe, and genuinely helpful.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              for (final s in sections) ...[
                AppCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: s.$5,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(s.$3, color: s.$4, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.$1, style: theme.textTheme.titleMedium),
                                Text(s.$2, style: theme.textTheme.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      for (final b in s.$6)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('•  ',
                                  style: TextStyle(
                                      color: c.primary,
                                      fontWeight: FontWeight.w700)),
                              Expanded(
                                child: Text(b,
                                    style: theme.textTheme.bodyMedium),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Terms Summary', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      'By using Connecting Neighbors, you agree to provide accurate identity and residency details. Connecting Neighbors serves as a neutral community platform and is not liable for private transactions or off-platform agreements between residents.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          ),
        ),
      ),
    );
  }
}

