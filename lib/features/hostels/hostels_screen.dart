import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/widgets/adaptive_shell.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/search_utils.dart';
import '../../core/utils/url_utils.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/search_field.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/status_badge.dart';
import '../auth/auth_provider.dart';

class HostelsScreen extends ConsumerStatefulWidget {
  const HostelsScreen({super.key});

  @override
  ConsumerState<HostelsScreen> createState() => _HostelsScreenState();
}

class _HostelsScreenState extends ConsumerState<HostelsScreen> {
  String _search = '';
  bool _savedOnly = false;

  Future<void> _toggleAvailability(HostelListing h) async {
    try {
      await ref.read(apiClientProvider).patch<dynamic>(
        ApiEndpoints.hostel(h.id),
        data: {'isAvailable': !h.isAvailable},
      );
      ref.invalidate(hostelsProvider);
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  Future<void> _delete(HostelListing h) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete accommodation?',
      message: 'Remove "${h.name}" permanently?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(apiClientProvider).delete(ApiEndpoints.hostel(h.id));
      ref.invalidate(hostelsProvider);
      if (mounted) showAppSnack(context, 'Listing removed');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  void _openComposer() {
    final colonyId = ref.read(authProvider).user?.colonyId;
    if (colonyId == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _HostelComposerSheet(
        colonyId: colonyId,
        onCreated: () => ref.invalidate(hostelsProvider),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final user = ref.watch(authProvider).user;
    final hostelsAsync = ref.watch(hostelsProvider);
    final savedIds = ref.watch(savedHostelsProvider);

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => AdaptiveShell.goBack(context),
              ),
              title: const Text('Hostels & PG'),
            )
          : null,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openComposer,
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add listing'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(hostelsProvider);
          await ref
              .read(hostelsProvider.future)
              .catchError((_) => const <HostelListing>[]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: PageContainer(
            maxWidth: 880,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSearchField(
                  hintText: 'Search PGs, hostels, or streets...',
                  onChanged: (v) => setState(() => _search = v),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: Text(
                        savedIds.isEmpty
                            ? 'Saved'
                            : 'Saved (${savedIds.length})',
                      ),
                      selected: _savedOnly,
                      onSelected: (v) => setState(() => _savedOnly = v),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                hostelsAsync.when(
                  loading: () =>
                      const SkeletonListView(itemCount: 3, itemHeight: 130),
                  error: (err, _) => ErrorRetryView(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(hostelsProvider),
                  ),
                  data: (items) {
                    final filtered = items.where((h) {
                      if (_savedOnly && !savedIds.contains(h.id)) return false;
                      return matchesSearch(
                        _search,
                        [h.name, h.address, h.description, h.contactInfo],
                      );
                    }).toList();
                    if (filtered.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.apartment_outlined,
                        title: 'No accommodations listed',
                        message: 'Add a PG, hostel, or shared flat for newcomers.',
                        actionLabel: 'Add listing',
                        onAction: _openComposer,
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) {
                        final h = filtered[i];
                        final saved = savedIds.contains(h.id);
                        final canManage = user?.id == h.createdById ||
                            user?.isColonyAdmin == true;
                        return AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(h.name,
                                        style: theme.textTheme.titleLarge),
                                  ),
                                  Text(
                                    '${formatInr(h.price)}/mo',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(color: c.primary),
                                  ),
                                  IconButton(
                                    tooltip: saved ? 'Unsave' : 'Save',
                                    onPressed: () => ref
                                        .read(savedHostelsProvider.notifier)
                                        .toggle(h.id),
                                    icon: Icon(
                                      saved
                                          ? Icons.bookmark_rounded
                                          : Icons.bookmark_border_rounded,
                                      color:
                                          saved ? c.primary : c.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  Icon(Icons.place_outlined,
                                      size: 14, color: c.mutedText),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(h.address,
                                        style: theme.textTheme.bodySmall),
                                  ),
                                  StatusBadge(
                                    label: h.isAvailable ? 'Available' : 'Full',
                                    foreground:
                                        h.isAvailable ? c.success : c.danger,
                                    background: h.isAvailable
                                        ? c.successSoft
                                        : c.dangerSoft,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(h.description,
                                  style: theme.textTheme.bodyMedium),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        callPhoneNumber(h.contactInfo),
                                    icon: const Icon(Icons.call_outlined,
                                        size: 16),
                                    label: Text(h.contactInfo),
                                  ),
                                  if (canManage)
                                    TextButton(
                                      onPressed: () => _toggleAvailability(h),
                                      child: Text(h.isAvailable
                                          ? 'Mark full'
                                          : 'Mark available'),
                                    ),
                                  if (canManage)
                                    IconButton(
                                      tooltip: 'Delete',
                                      onPressed: () => _delete(h),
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

class _HostelComposerSheet extends ConsumerStatefulWidget {
  const _HostelComposerSheet({
    required this.colonyId,
    required this.onCreated,
  });

  final int colonyId;
  final VoidCallback onCreated;

  @override
  ConsumerState<_HostelComposerSheet> createState() =>
      _HostelComposerSheetState();
}

class _HostelComposerSheetState extends ConsumerState<_HostelComposerSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    _priceCtrl.dispose();
    _contactCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    final price = Validators.parsePrice(_priceCtrl.text, required: true);
    if (!price.isValid || price.value == null) {
      showAppSnack(context, price.error ?? 'Invalid rent', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(apiClientProvider).post<dynamic>(
        ApiEndpoints.hostels,
        data: {
          'name': _nameCtrl.text.trim(),
          'address': _addrCtrl.text.trim(),
          'description': _descCtrl.text.trim(),
          'contactInfo': _contactCtrl.text.trim(),
          'price': price.value!.round(),
          'colonyId': widget.colonyId,
        },
      );
      widget.onCreated();
      if (mounted) {
        Navigator.of(context).pop();
        showAppSnack(context, 'Accommodation added');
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
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Add PG / Hostel',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Property name'),
                validator: (v) => Validators.required(v, label: 'Name'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addrCtrl,
                decoration: const InputDecoration(labelText: 'Address'),
                validator: (v) => Validators.required(v, label: 'Address'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Monthly rent (₹)'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _contactCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Contact'),
                      validator: (v) =>
                          Validators.required(v, label: 'Contact'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Amenities & details',
                ),
                validator: (v) => Validators.required(v, label: 'Details'),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Adding...' : 'Publish listing'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

