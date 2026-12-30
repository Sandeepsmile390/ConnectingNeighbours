import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/status_badge.dart';
import '../auth/auth_provider.dart';

class ColoniesScreen extends ConsumerWidget {
  const ColoniesScreen({super.key});

  Future<void> _approveMember(
    BuildContext context,
    WidgetRef ref,
    NeighborhoodUser member,
  ) async {
    try {
      await ref.read(apiClientProvider).post<dynamic>(
        ApiEndpoints.verifyMember,
        data: {'memberId': member.id},
      );
      ref.invalidate(pendingMembersProvider);
      ref.invalidate(membersProvider);
      if (context.mounted) {
        showAppSnack(context, '${member.name} is now verified');
      }
    } on ApiException catch (e) {
      if (context.mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  Future<void> _leaveColony(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Leave current colony?',
      message: 'You will return to colony selection and lose access to this colony feed.',
      confirmLabel: 'Leave',
      isDestructive: true,
    );
    if (!ok) return;
    try {
      final updated = await ref.read(apiClientProvider).post<Map<String, dynamic>>(
        ApiEndpoints.joinColony,
        data: {'colonyId': 0},
      );
      await ref
          .read(authProvider.notifier)
          .updateLocalUser(NeighborhoodUser.fromJson(updated));
    } on ApiException catch (e) {
      if (context.mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  void _openEditColony(BuildContext context, WidgetRef ref, Colony colony) {
    final nameCtrl = TextEditingController(text: colony.name);
    final addrCtrl = TextEditingController(text: colony.address);
    final descCtrl = TextEditingController(text: colony.description);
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
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Edit colony',
                  style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: 16),
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Colony name'),
                validator: (v) => Validators.required(v, label: 'Name'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: addrCtrl,
                decoration: const InputDecoration(labelText: 'Address'),
                validator: (v) => Validators.required(v, label: 'Address'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
                validator: (v) => Validators.required(v, label: 'Description'),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  try {
                    await ref.read(apiClientProvider).put<dynamic>(
                      ApiEndpoints.colony(colony.id),
                      data: {
                        'name': nameCtrl.text.trim(),
                        'address': addrCtrl.text.trim(),
                        'description': descCtrl.text.trim(),
                      },
                    );
                    ref.invalidate(coloniesProvider);
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      showAppSnack(context, 'Colony details updated');
                    }
                  } on ApiException catch (e) {
                    if (context.mounted) {
                      showAppSnack(context, e.message, isError: true);
                    }
                  }
                },
                child: const Text('Save changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final user = ref.watch(authProvider).user;
    final coloniesAsync = ref.watch(coloniesProvider);
    final pendingAsync = user?.isColonyAdmin == true
        ? ref.watch(pendingMembersProvider)
        : null;

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go('/more'),
              ),
              title: const Text('Colony Hub'),
            )
          : null,
      body: RefreshIndicator(
        color: c.primary,
        onRefresh: () async {
          ref.invalidate(coloniesProvider);
          if (user?.isColonyAdmin == true) {
            ref.invalidate(pendingMembersProvider);
          }
          await ref
              .read(coloniesProvider.future)
              .catchError((_) => const <Colony>[]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: PageContainer(
          maxWidth: 820,
          child: coloniesAsync.when(
            loading: () => const SkeletonListView(itemCount: 2),
            error: (err, _) => ErrorRetryView(
              message: err.toString(),
              onRetry: () => ref.invalidate(coloniesProvider),
            ),
            data: (colonies) {
              final mine = colonies
                  .where((col) => col.id == user?.colonyId)
                  .cast<Colony?>()
                  .firstOrNull;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (mine != null)
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: c.primarySoft,
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(Icons.location_city_rounded,
                                    color: c.primary),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(mine.name,
                                        style: theme.textTheme.headlineSmall),
                                    Text(mine.address,
                                        style: theme.textTheme.bodySmall),
                                  ],
                                ),
                              ),
                              StatusBadge(
                                label: user?.isColonyAdmin == true
                                    ? 'Admin'
                                    : (user?.isVerified == true
                                        ? 'Verified'
                                        : 'Pending'),
                                foreground: user?.isVerified == true
                                    ? c.success
                                    : c.warning,
                                background: user?.isVerified == true
                                    ? c.successSoft
                                    : c.warningSoft,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(mine.description,
                              style: theme.textTheme.bodyLarge),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (user?.isColonyAdmin == true)
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _openEditColony(context, ref, mine),
                                  icon: const Icon(Icons.edit_outlined, size: 17),
                                  label: const Text('Edit details'),
                                ),
                              TextButton.icon(
                                onPressed: () => _leaveColony(context, ref),
                                style: TextButton.styleFrom(
                                    foregroundColor: c.danger),
                                icon: const Icon(Icons.exit_to_app_rounded,
                                    size: 17),
                                label: const Text('Leave colony'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  if (pendingAsync != null) ...[
                    const SizedBox(height: AppSpacing.xl),
                    const SectionHeader(
                      title: 'Verification queue',
                      subtitle: 'Approve residents who belong to your colony',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    pendingAsync.when(
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      error: (err, _) => Text(err.toString()),
                      data: (pending) {
                        if (pending.isEmpty) {
                          return AppCard(
                            child: Text(
                              'No pending verification requests right now.',
                              style: theme.textTheme.bodyMedium,
                            ),
                          );
                        }
                        return AppCard(
                          padding: EdgeInsets.zero,
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: pending.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final m = pending[i];
                              return ListTile(
                                leading: AppAvatar(
                                  name: m.name,
                                  imageUrl: m.avatarUrl,
                                ),
                                title: Text(m.name,
                                    style: theme.textTheme.titleSmall),
                                subtitle: Text(
                                  m.apartment != null && m.apartment!.isNotEmpty
                                      ? 'Unit ${m.apartment}'
                                      : '@${m.username}',
                                  style: theme.textTheme.bodySmall,
                                ),
                                trailing: ElevatedButton(
                                  onPressed: () =>
                                      _approveMember(context, ref, m),
                                  child: const Text('Verify'),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  const SectionHeader(title: 'Registered colonies'),
                  const SizedBox(height: AppSpacing.sm),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: colonies.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final col = colonies[i];
                        final isCurrent = col.id == user?.colonyId;
                        return ListTile(
                          leading: Icon(
                            Icons.apartment_rounded,
                            color: isCurrent ? c.primary : c.mutedText,
                          ),
                          title: Text(col.name,
                              style: theme.textTheme.titleSmall),
                          subtitle: Text(col.address,
                              style: theme.textTheme.bodySmall),
                          trailing: isCurrent
                              ? const StatusBadge(label: 'Current')
                              : null,
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}

