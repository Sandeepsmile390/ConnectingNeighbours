import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/search_utils.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/search_field.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/status_badge.dart';
import '../auth/auth_provider.dart';

class MarketplaceScreen extends ConsumerStatefulWidget {
  const MarketplaceScreen({super.key});

  @override
  ConsumerState<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends ConsumerState<MarketplaceScreen> {
  String _search = '';
  String _typeFilter = 'all'; // all | saved | sell | rent | free
  String _categoryFilter = 'all';
  String _sortBy = 'newest'; // newest | price_asc | price_desc

  void _openComposer({MarketplaceListing? existing}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ListingComposerSheet(
        existing: existing,
        onSaved: () {
          ref.invalidate(listingsProvider);
          ref.invalidate(feedStatsProvider);
          ref.invalidate(recentActivityProvider);
        },
      ),
    );
  }

  Future<void> _toggleAvailability(MarketplaceListing item) async {
    try {
      await ref.read(apiClientProvider).put<dynamic>(
        ApiEndpoints.listing(item.id),
        data: {'isAvailable': !item.isAvailable},
      );
      ref.invalidate(listingsProvider);
      if (mounted) {
        showAppSnack(
          context,
          item.isAvailable ? 'Marked as sold / unavailable' : 'Marked available',
        );
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  Future<void> _deleteListing(MarketplaceListing item) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete listing?',
      message: 'Remove "${item.title}" from the marketplace?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(apiClientProvider).delete(ApiEndpoints.listing(item.id));
      ref.invalidate(listingsProvider);
      ref.invalidate(feedStatsProvider);
      if (mounted) showAppSnack(context, 'Listing removed');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  void _openDetail(MarketplaceListing item) {
    final c = context.colors;
    final me = ref.read(authProvider).user;
    final isSeller = me?.id == item.sellerId;
    final canDelete = isSeller || me?.isColonyAdmin == true;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (item.imageUrl != null && item.imageUrl!.trim().isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.network(
                    item.imageUrl!,
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  StatusBadge(
                    label: item.type.toUpperCase(),
                    foreground:
                        item.type == 'free' ? c.success : c.primary,
                    background: item.type == 'free'
                        ? c.successSoft
                        : c.primarySoft,
                  ),
                  StatusBadge(
                    label: item.category,
                    foreground: c.secondaryText,
                    background: c.surfaceMuted,
                  ),
                  if (!item.isAvailable)
                    StatusBadge(
                      label: 'Unavailable',
                      foreground: c.danger,
                      background: c.dangerSoft,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(item.title, style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                item.type == 'free'
                    ? 'Free'
                    : '${formatInr(item.price, fallback: 'Contact seller')}${item.type == 'rent' ? ' / month' : ''}',
                style: Theme.of(ctx)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(color: c.primary),
              ),
              const SizedBox(height: 12),
              Text(item.description, style: Theme.of(ctx).textTheme.bodyLarge),
              const SizedBox(height: 18),
              const Divider(height: 1),
              const SizedBox(height: 14),
              Row(
                children: [
                  AppAvatar(
                    name: item.seller.name,
                    imageUrl: item.seller.avatarUrl,
                    showVerified: item.seller.isVerified,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.seller.name,
                            style: Theme.of(ctx).textTheme.titleSmall),
                        Text(
                          '${item.seller.apartment ?? 'Neighbor'} · ${formatRelativeTime(item.createdAt)}',
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (!isSeller)
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    context.go('/chat?neighborId=${item.sellerId}');
                  },
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                  label: const Text('Message seller'),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _toggleAvailability(item);
                      },
                      child: Text(item.isAvailable
                          ? 'Mark sold / unavailable'
                          : 'Mark available'),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _openComposer(existing: item);
                      },
                      child: const Text('Edit'),
                    ),
                  ],
                ),
              if (canDelete) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _deleteListing(item);
                  },
                  style: TextButton.styleFrom(foregroundColor: c.danger),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('Delete listing'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final listingsAsync = ref.watch(listingsProvider);
    final savedIds = ref.watch(savedListingsProvider);

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              title: const Text('Marketplace'),
              actions: [
                IconButton(
                  tooltip: 'Post listing',
                  onPressed: () => _openComposer(),
                  icon: Icon(Icons.add_business_outlined, color: c.primary),
                ),
              ],
            )
          : null,
      floatingActionButton: isMobile
          ? FloatingActionButton(
              onPressed: () => _openComposer(),
              backgroundColor: c.primary,
              foregroundColor: c.onPrimary,
              child: const Icon(Icons.add_rounded),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(listingsProvider);
          await ref
              .read(listingsProvider.future)
              .catchError((_) => const <MarketplaceListing>[]);
        },
        color: c.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: PageContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppSearchField(
                        hintText: 'Search items or sellers...',
                        onChanged: (v) => setState(() => _search = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<String>(
                      tooltip: 'Sort listings',
                      initialValue: _sortBy,
                      onSelected: (v) => setState(() => _sortBy = v),
                      icon: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: AppSpacing.controlRadius,
                          border: Border.all(color: c.border),
                        ),
                        child: Icon(Icons.sort_rounded, color: c.secondaryText),
                      ),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'newest', child: Text('Newest')),
                        PopupMenuItem(
                            value: 'price_asc',
                            child: Text('Price: Low to high')),
                        PopupMenuItem(
                            value: 'price_desc',
                            child: Text('Price: High to low')),
                      ],
                    ),
                    if (!isMobile) ...[
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () => _openComposer(),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('New listing'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final entry in [
                        ('all', 'All'),
                        (
                          'saved',
                          savedIds.isEmpty
                              ? 'Saved'
                              : 'Saved (${savedIds.length})'
                        ),
                        ('sell', 'For sale'),
                        ('rent', 'For rent'),
                        ('free', 'Free'),
                      ]) ...[
                        ChoiceChip(
                          label: Text(entry.$2),
                          selected: _typeFilter == entry.$1,
                          onSelected: (_) =>
                              setState(() => _typeFilter = entry.$1),
                          selectedColor: c.primarySoft,
                          labelStyle: TextStyle(
                            color: _typeFilter == entry.$1
                                ? c.primary
                                : c.secondaryText,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                          side: BorderSide(
                            color: _typeFilter == entry.$1
                                ? c.primary
                                : c.border,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final cat in const [
                        'all',
                        'electronics',
                        'furniture',
                        'clothing',
                        'books',
                        'groceries',
                        'appliances',
                        'other',
                      ]) ...[
                        FilterChip(
                          label: Text(
                            cat == 'all'
                                ? 'All categories'
                                : cat[0].toUpperCase() + cat.substring(1),
                          ),
                          selected: _categoryFilter == cat,
                          onSelected: (_) =>
                              setState(() => _categoryFilter = cat),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                listingsAsync.when(
                  loading: () =>
                      const SkeletonListView(itemCount: 4, itemHeight: 130),
                  error: (err, _) => ErrorRetryView(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(listingsProvider),
                  ),
                  data: (items) {
                    var filtered = items.where((item) {
                      if (_typeFilter == 'saved' &&
                          !savedIds.contains(item.id)) {
                        return false;
                      } else if (_typeFilter != 'all' &&
                          _typeFilter != 'saved' &&
                          item.type != _typeFilter) {
                        return false;
                      }
                      if (_categoryFilter != 'all' &&
                          item.category != _categoryFilter) {
                        return false;
                      }
                      return matchesSearch(
                        _search,
                        [
                          item.title,
                          item.description,
                          item.seller.name,
                          item.category,
                        ],
                      );
                    }).toList();

                    if (_sortBy == 'price_asc') {
                      filtered.sort((a, b) => (a.price ?? 0)
                          .compareTo(b.price ?? 0));
                    } else if (_sortBy == 'price_desc') {
                      filtered.sort((a, b) => (b.price ?? 0)
                          .compareTo(a.price ?? 0));
                    }

                    if (filtered.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.storefront_outlined,
                        title: 'No listings found',
                        message:
                            'Try clearing filters or post an item for your colony.',
                        actionLabel: 'Post listing',
                        onAction: () => _openComposer(),
                      );
                    }

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 860
                            ? 3
                            : constraints.maxWidth >= 520
                                ? 2
                                : 1;
                        const gap = 14.0;
                        final cardWidth =
                            (constraints.maxWidth - gap * (cols - 1)) / cols;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: filtered.map((item) {
                            final saved = savedIds.contains(item.id);
                            return SizedBox(
                              width: cardWidth,
                              child: AppCard(
                                padding: EdgeInsets.zero,
                                onTap: () => _openDetail(item),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Stack(
                                      children: [
                                        if (item.imageUrl != null &&
                                            item.imageUrl!.trim().isNotEmpty)
                                          Image.network(
                                            item.imageUrl!,
                                            height: 148,
                                            width: double.infinity,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                _PlaceholderBanner(
                                                    category: item.category),
                                          )
                                        else
                                          _PlaceholderBanner(
                                              category: item.category),
                                        Positioned(
                                          top: 10,
                                          right: 10,
                                          child: Material(
                                            color: c.surface
                                                .withValues(alpha: 0.92),
                                            shape: const CircleBorder(),
                                            child: InkWell(
                                              customBorder:
                                                  const CircleBorder(),
                                              onTap: () => ref
                                                  .read(savedListingsProvider
                                                      .notifier)
                                                  .toggle(item.id),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(7),
                                                child: Icon(
                                                  saved
                                                      ? Icons.bookmark_rounded
                                                      : Icons
                                                          .bookmark_border_rounded,
                                                  size: 18,
                                                  color: saved
                                                      ? c.primary
                                                      : c.secondaryText,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (!item.isAvailable)
                                          Positioned(
                                            top: 10,
                                            left: 10,
                                            child: StatusBadge(
                                              label: 'Sold',
                                              foreground: Colors.white,
                                              background: c.danger,
                                            ),
                                          ),
                                      ],
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.type == 'free'
                                                      ? 'Free'
                                                      : formatInr(
                                                          item.price,
                                                          fallback:
                                                              'Contact seller',
                                                        ),
                                                  style: theme
                                                      .textTheme.titleLarge
                                                      ?.copyWith(
                                                    color: item.type == 'free'
                                                        ? c.success
                                                        : c.primary,
                                                  ),
                                                ),
                                              ),
                                              StatusBadge(
                                                label: item.type.toUpperCase(),
                                                foreground: c.secondaryText,
                                                background: c.surfaceMuted,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            item.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleMedium,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${item.seller.name} · ${formatRelativeTime(item.createdAt)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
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
                const SizedBox(height: 108),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaceholderBanner extends StatelessWidget {
  const _PlaceholderBanner({required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final icon = switch (category) {
      'electronics' => Icons.devices_outlined,
      'furniture' => Icons.chair_outlined,
      'clothing' => Icons.checkroom_outlined,
      'books' => Icons.menu_book_outlined,
      'groceries' => Icons.local_grocery_store_outlined,
      'appliances' => Icons.kitchen_outlined,
      _ => Icons.inventory_2_outlined,
    };
    return Container(
      height: 120,
      width: double.infinity,
      color: c.surfaceMuted,
      child: Center(
        child: Icon(icon, size: 38, color: c.mutedText),
      ),
    );
  }
}

class _ListingComposerSheet extends ConsumerStatefulWidget {
  const _ListingComposerSheet({this.existing, required this.onSaved});

  final MarketplaceListing? existing;
  final VoidCallback onSaved;

  @override
  ConsumerState<_ListingComposerSheet> createState() =>
      _ListingComposerSheetState();
}

class _ListingComposerSheetState extends ConsumerState<_ListingComposerSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _imageCtrl;
  late String _type;
  late String _category;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.existing?.title ?? '');
    _descCtrl = TextEditingController(text: widget.existing?.description ?? '');
    _priceCtrl = TextEditingController(
      text: widget.existing?.price?.toString() ?? '',
    );
    _imageCtrl = TextEditingController(text: widget.existing?.imageUrl ?? '');
    _type = widget.existing?.type ?? 'sell';
    _category = widget.existing?.category ?? 'other';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _imageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    double? parsedPrice;
    if (_type != 'free') {
      final res = Validators.parsePrice(_priceCtrl.text, required: false);
      if (!res.isValid) {
        showAppSnack(context, res.error ?? 'Invalid price', isError: true);
        return;
      }
      parsedPrice = res.value;
    }

    setState(() => _saving = true);
    try {
      final api = ref.read(apiClientProvider);
      if (widget.existing == null) {
        await api.post<dynamic>(
          ApiEndpoints.marketplace,
          data: {
            'title': _titleCtrl.text.trim(),
            'description': _descCtrl.text.trim(),
            'type': _type,
            'category': _category,
            if (parsedPrice != null) 'price': parsedPrice,
            if (_imageCtrl.text.trim().isNotEmpty)
              'imageUrl': _imageCtrl.text.trim(),
          },
        );
      } else {
        await api.put<dynamic>(
          ApiEndpoints.listing(widget.existing!.id),
          data: {
            'title': _titleCtrl.text.trim(),
            'description': _descCtrl.text.trim(),
            if (parsedPrice != null) 'price': parsedPrice,
          },
        );
      }
      widget.onSaved();
      if (mounted) {
        Navigator.of(context).pop();
        showAppSnack(
          context,
          widget.existing == null ? 'Listing posted' : 'Listing updated',
        );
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
              Text(
                widget.existing == null ? 'New listing' : 'Edit listing',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              if (widget.existing == null) ...[
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _type,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const [
                          DropdownMenuItem(value: 'sell', child: Text('Sell')),
                          DropdownMenuItem(value: 'rent', child: Text('Rent')),
                          DropdownMenuItem(value: 'free', child: Text('Free')),
                        ],
                        onChanged: (v) => setState(() => _type = v ?? 'sell'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _category,
                        decoration:
                            const InputDecoration(labelText: 'Category'),
                        items: const [
                          DropdownMenuItem(
                              value: 'electronics', child: Text('Electronics')),
                          DropdownMenuItem(
                              value: 'furniture', child: Text('Furniture')),
                          DropdownMenuItem(
                              value: 'clothing', child: Text('Clothing')),
                          DropdownMenuItem(value: 'books', child: Text('Books')),
                          DropdownMenuItem(
                              value: 'groceries', child: Text('Groceries')),
                          DropdownMenuItem(
                              value: 'appliances', child: Text('Appliances')),
                          DropdownMenuItem(value: 'other', child: Text('Other')),
                        ],
                        onChanged: (v) =>
                            setState(() => _category = v ?? 'other'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(labelText: 'Item title'),
                validator: (v) => Validators.required(v, label: 'Title'),
              ),
              const SizedBox(height: 12),
              if (_type != 'free') ...[
                TextFormField(
                  controller: _priceCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Price (₹)',
                    hintText: 'e.g. 1500 or 250.50',
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
                validator: (v) => Validators.required(v, label: 'Description'),
              ),
              if (widget.existing == null) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _imageCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Image URL (optional)',
                    hintText: 'https://...',
                  ),
                  validator: Validators.optionalUrl,
                ),
              ],
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: Text(
                  _saving
                      ? 'Saving...'
                      : (widget.existing == null ? 'Post listing' : 'Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
