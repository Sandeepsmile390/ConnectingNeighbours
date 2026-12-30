import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/widgets/adaptive_shell.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/search_utils.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/search_field.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/status_badge.dart';
import '../auth/auth_provider.dart';

class ResourcesScreen extends ConsumerStatefulWidget {
  const ResourcesScreen({super.key});

  @override
  ConsumerState<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends ConsumerState<ResourcesScreen> {
  String _search = '';
  String _typeFilter = 'all';

  Future<void> _toggleAvailability(SharedResource r) async {
    try {
      await ref.read(apiClientProvider).patch<dynamic>(
        ApiEndpoints.resource(r.id),
        data: {'isAvailable': !r.isAvailable},
      );
      ref.invalidate(resourcesProvider);
      ref.invalidate(feedStatsProvider);
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  Future<void> _delete(SharedResource r) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete resource?',
      message: 'Remove "${r.title}" from shared resources?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(apiClientProvider).delete(ApiEndpoints.resource(r.id));
      ref.invalidate(resourcesProvider);
      ref.invalidate(feedStatsProvider);
      if (mounted) showAppSnack(context, 'Resource removed');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  void _openComposer() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ResourceComposerSheet(
        onCreated: () {
          ref.invalidate(resourcesProvider);
          ref.invalidate(feedStatsProvider);
          ref.invalidate(recentActivityProvider);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final user = ref.watch(authProvider).user;
    final resourcesAsync = ref.watch(resourcesProvider);

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => AdaptiveShell.goBack(context),
              ),
              title: const Text('Shared Resources'),
            )
          : null,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openComposer,
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Share'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(resourcesProvider);
          await ref
              .read(resourcesProvider.future)
              .catchError((_) => const <SharedResource>[]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: PageContainer(
            maxWidth: 840,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSearchField(
                  hintText: 'Search rides, tools, services...',
                  onChanged: (v) => setState(() => _search = v),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final t in const [
                        ('all', 'All'),
                        ('ride', 'Rides'),
                        ('item', 'Items'),
                        ('service', 'Services'),
                        ('childcare', 'Childcare'),
                      ]) ...[
                        ChoiceChip(
                          label: Text(t.$2),
                          selected: _typeFilter == t.$1,
                          onSelected: (_) => setState(() => _typeFilter = t.$1),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                resourcesAsync.when(
                  loading: () =>
                      const SkeletonListView(itemCount: 3, itemHeight: 112),
                  error: (err, _) => ErrorRetryView(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(resourcesProvider),
                  ),
                  data: (items) {
                    final filtered = items.where((r) {
                      if (_typeFilter != 'all' && r.type != _typeFilter) {
                        return false;
                      }
                      return matchesSearch(
                        _search,
                        [r.title, r.description, r.offerer.name, r.type],
                      );
                    }).toList();
                    if (filtered.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.handshake_outlined,
                        title: 'Nothing shared yet',
                        message:
                            'Offer a carpool ride, lend tools, or volunteer a skill.',
                        actionLabel: 'Offer resource',
                        onAction: _openComposer,
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) {
                        final r = filtered[i];
                        final isOwner = user?.id == r.offererId;
                        final canDelete =
                            isOwner || user?.isColonyAdmin == true;
                        final icon = switch (r.type) {
                          'ride' => Icons.directions_car_outlined,
                          'service' => Icons.handyman_outlined,
                          'childcare' => Icons.child_friendly_outlined,
                          _ => Icons.construction_outlined,
                        };
                        return AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: c.primarySoft,
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(icon, color: c.primary),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(r.title,
                                            style: theme.textTheme.titleMedium),
                                        Text(
                                          '${r.offerer.name} · ${formatRelativeTime(r.createdAt)}',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusBadge(
                                    label: r.isAvailable
                                        ? 'Available'
                                        : 'Paused',
                                    foreground: r.isAvailable
                                        ? c.success
                                        : c.mutedText,
                                    background: r.isAvailable
                                        ? c.successSoft
                                        : c.surfaceMuted,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(r.description,
                                  style: theme.textTheme.bodyMedium),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  if (!isOwner)
                                    OutlinedButton.icon(
                                      onPressed: () => context
                                          .go('/chat?neighborId=${r.offererId}'),
                                      icon: const Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Message'),
                                    ),
                                  if (isOwner)
                                    OutlinedButton(
                                      onPressed: () => _toggleAvailability(r),
                                      child: Text(r.isAvailable
                                          ? 'Mark paused'
                                          : 'Mark available'),
                                    ),
                                  const Spacer(),
                                  if (canDelete)
                                    IconButton(
                                      tooltip: 'Delete resource',
                                      onPressed: () => _delete(r),
                                      icon: Icon(Icons.delete_outline_rounded,
                                          size: 18, color: c.mutedText),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 88),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ResourceComposerSheet extends ConsumerStatefulWidget {
  const _ResourceComposerSheet({required this.onCreated});

  final VoidCallback onCreated;

  @override
  ConsumerState<_ResourceComposerSheet> createState() =>
      _ResourceComposerSheetState();
}

class _ResourceComposerSheetState
    extends ConsumerState<_ResourceComposerSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _type = 'item';
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(apiClientProvider).post<dynamic>(
        ApiEndpoints.resources,
        data: {
          'title': _titleCtrl.text.trim(),
          'description': _descCtrl.text.trim(),
          'type': _type,
        },
      );
      widget.onCreated();
      if (mounted) {
        Navigator.of(context).pop();
        showAppSnack(context, 'Resource shared');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Share a resource',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: const [
                  DropdownMenuItem(value: 'item', child: Text('Item / Tool')),
                  DropdownMenuItem(value: 'ride', child: Text('Ride share')),
                  DropdownMenuItem(value: 'service', child: Text('Service')),
                  DropdownMenuItem(
                      value: 'childcare', child: Text('Childcare')),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'item'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (v) => Validators.required(v, label: 'Title'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Details'),
                validator: (v) => Validators.required(v, label: 'Details'),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Sharing...' : 'Share resource'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

