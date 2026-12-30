import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/search_utils.dart';
import '../../core/utils/url_utils.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/adaptive_shell.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/search_field.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/status_badge.dart';
import '../auth/auth_provider.dart';

class MembersScreen extends ConsumerStatefulWidget {
  const MembersScreen({super.key});

  @override
  ConsumerState<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends ConsumerState<MembersScreen> {
  String _search = '';
  bool _verifiedOnly = false;

  void _openProfile(NeighborhoodUser member, int? myId) {
    final c = context.colors;
    final socials = [
      ('LinkedIn', member.linkedinUrl, Icons.work_outline_rounded),
      ('Instagram', member.instagramUrl, Icons.camera_alt_outlined),
      ('X / Twitter', member.twitterUrl, Icons.alternate_email_rounded),
      ('Facebook', member.facebookUrl, Icons.public_rounded),
      ('GitHub', member.githubUrl, Icons.code_rounded),
    ].where((s) => s.$2 != null && s.$2!.trim().isNotEmpty).toList();

    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppAvatar(
                  name: member.name,
                  imageUrl: member.avatarUrl,
                  size: 56,
                  showVerified: member.isVerified,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(member.name,
                          style: Theme.of(ctx).textTheme.titleLarge),
                      Text(
                        '@${member.username}${member.apartment != null && member.apartment!.isNotEmpty ? " · Unit ${member.apartment}" : ""}',
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: [
                          if (member.isColonyAdmin)
                            StatusBadge(
                              label: 'Admin',
                              foreground: c.info,
                              background: c.infoSoft,
                            ),
                          if (member.isVerified)
                            StatusBadge(
                              label: 'Verified',
                              foreground: c.success,
                              background: c.successSoft,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (member.bio != null && member.bio!.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(member.bio!, style: Theme.of(ctx).textTheme.bodyMedium),
            ],
            const SizedBox(height: 10),
            Text(
              'Member since ${formatShortDate(member.joinedAt)}',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            if (socials.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: socials
                    .map(
                      (s) => OutlinedButton.icon(
                        onPressed: () => openExternalUrl(s.$2),
                        icon: Icon(s.$3, size: 16),
                        label: Text(s.$1),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (member.id != myId) ...[
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  context.go('/chat?neighborId=${member.id}');
                },
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: const Text('Send message'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final me = ref.watch(authProvider).user;
    final membersAsync = ref.watch(membersProvider);

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => AdaptiveShell.goBack(context),
              ),
              title: const Text('Neighbors'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(membersProvider);
          await ref
              .read(membersProvider.future)
              .catchError((_) => const <NeighborhoodUser>[]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: PageContainer(
            maxWidth: 920,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSearchField(
                  hintText: 'Search by name, username, or unit...',
                  onChanged: (v) => setState(() => _search = v),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('Verified only'),
                      selected: _verifiedOnly,
                      onSelected: (v) => setState(() => _verifiedOnly = v),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                membersAsync.when(
                  loading: () =>
                      const SkeletonListView(itemCount: 4, itemHeight: 84),
                  error: (err, _) => ErrorRetryView(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(membersProvider),
                  ),
                  data: (members) {
                    final filtered = members.where((m) {
                      if (_verifiedOnly && !m.isVerified) return false;
                      return matchesSearch(
                        _search,
                        [m.name, m.username, m.apartment, m.bio],
                      );
                    }).toList();
                    if (filtered.isEmpty) {
                      return const EmptyStateView(
                        icon: Icons.people_outline_rounded,
                        title: 'No matching neighbors',
                        message: 'Try clearing the search or filter.',
                      );
                    }
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 720 ? 2 : 1;
                        const gap = 12.0;
                        final w =
                            (constraints.maxWidth - gap * (cols - 1)) / cols;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: filtered.map((m) {
                            return SizedBox(
                              width: w,
                              child: AppCard(
                                onTap: () => _openProfile(m, me?.id),
                                child: Row(
                                  children: [
                                    AppAvatar(
                                      name: m.name,
                                      imageUrl: m.avatarUrl,
                                      size: 46,
                                      showVerified: m.isVerified,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  m.name,
                                                  style: theme
                                                      .textTheme.titleSmall,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (m.isColonyAdmin) ...[
                                                const SizedBox(width: 6),
                                                StatusBadge(
                                                  label: 'Admin',
                                                  foreground: c.info,
                                                  background: c.infoSoft,
                                                ),
                                              ],
                                            ],
                                          ),
                                          Text(
                                            m.apartment != null &&
                                                    m.apartment!.isNotEmpty
                                                ? 'Unit ${m.apartment}'
                                                : '@${m.username}',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (m.id != me?.id)
                                      IconButton(
                                        tooltip: 'Message',
                                        onPressed: () => context
                                            .go('/chat?neighborId=${m.id}'),
                                        icon: Icon(
                                          Icons.chat_bubble_outline_rounded,
                                          size: 19,
                                          color: c.primary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

