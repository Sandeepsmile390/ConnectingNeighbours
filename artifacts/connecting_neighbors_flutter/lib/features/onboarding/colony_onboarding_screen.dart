import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/search_utils.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/search_field.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_provider.dart';

enum _OnboardingMode { choose, create, join }

class ColonyOnboardingScreen extends ConsumerStatefulWidget {
  const ColonyOnboardingScreen({super.key});

  @override
  ConsumerState<ColonyOnboardingScreen> createState() =>
      _ColonyOnboardingScreenState();
}

class _ColonyOnboardingScreenState
    extends ConsumerState<ColonyOnboardingScreen> {
  _OnboardingMode _mode = _OnboardingMode.choose;
  String _search = '';
  bool _submitting = false;

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _createColony() async {
    if (!_formKey.currentState!.validate() || _submitting) return;
    setState(() => _submitting = true);
    try {
      final api = ref.read(apiClientProvider);
      await api.post<dynamic>(
        ApiEndpoints.colonies,
        data: {
          'name': _nameCtrl.text.trim(),
          'address': _addressCtrl.text.trim(),
          'description': _descCtrl.text.trim(),
        },
      );
      ref.invalidate(coloniesProvider);
      await ref.read(authProvider.notifier).refreshUser();
      if (mounted) showAppSnack(context, 'Colony registered! Welcome, admin.');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _joinColony(Colony colony) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final api = ref.read(apiClientProvider);
      final updated = await api.post<Map<String, dynamic>>(
        ApiEndpoints.joinColony,
        data: {'colonyId': colony.id},
      );
      await ref
          .read(authProvider.notifier)
          .updateLocalUser(NeighborhoodUser.fromJson(updated));
      ref.invalidate(feedStatsProvider);
      ref.invalidate(recentActivityProvider);
      if (mounted) {
        showAppSnack(
          context,
          'Joined ${colony.name}. Verification by your colony admin is pending.',
        );
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('Neighbors', style: theme.textTheme.titleLarge),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => ref.read(authProvider.notifier).logout(),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Log out'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: switch (_mode) {
                        _OnboardingMode.choose => _buildChoose(
                            context,
                            userName: auth.user?.name,
                          ),
                        _OnboardingMode.create => _buildCreate(context),
                        _OnboardingMode.join => _buildJoin(context),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChoose(BuildContext context, {String? userName}) {
    final c = context.colors;
    final theme = Theme.of(context);
    return Column(
      key: const ValueKey('choose'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Welcome${userName != null ? ", ${userName.split(' ').first}" : ""}',
          style: theme.textTheme.displaySmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Select how you would like to connect with your neighborhood.',
          style: theme.textTheme.bodyLarge?.copyWith(color: c.secondaryText),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 28),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoCol = constraints.maxWidth >= 560;
            final cards = [
              AppCard(
                padding: const EdgeInsets.all(22),
                radius: AppSpacing.radiusXl,
                onTap: () => setState(() => _mode = _OnboardingMode.join),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: c.primarySoft,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(Icons.groups_rounded, color: c.primary),
                    ),
                    const SizedBox(height: 16),
                    Text('Join as resident', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text(
                      'Find your existing colony, browse the feed, trade locally, and RSVP to events.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          'Find my colony',
                          style: TextStyle(
                            color: c.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.arrow_forward_rounded,
                            size: 16, color: c.primary),
                      ],
                    ),
                  ],
                ),
              ),
              AppCard(
                padding: const EdgeInsets.all(22),
                radius: AppSpacing.radiusXl,
                onTap: () => setState(() => _mode = _OnboardingMode.create),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: c.infoSoft,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(Icons.apartment_rounded, color: c.info),
                    ),
                    const SizedBox(height: 16),
                    Text('Register a colony',
                        style: theme.textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text(
                      'Set up a new neighborhood space and become its administrator to verify residents.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          'Create colony',
                          style: TextStyle(
                            color: c.info,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.arrow_forward_rounded,
                            size: 16, color: c.info),
                      ],
                    ),
                  ],
                ),
              ),
            ];
            if (twoCol) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 16),
                  Expanded(child: cards[1]),
                ],
              );
            }
            return Column(
              children: [cards[0], const SizedBox(height: 14), cards[1]],
            );
          },
        ),
      ],
    );
  }

  Widget _buildCreate(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      key: const ValueKey('create'),
      padding: const EdgeInsets.all(24),
      radius: AppSpacing.radiusXl,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Register your colony', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              'You will automatically become the verified administrator of this colony.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Colony name',
                hintText: 'e.g. Greenwood Residency',
              ),
              validator: (v) => Validators.required(v, label: 'Colony name'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _addressCtrl,
              decoration: const InputDecoration(
                labelText: 'Address / Sector',
                hintText: 'e.g. Phase 2, Sector 12, Noida',
              ),
              validator: (v) => Validators.required(v, label: 'Address'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description',
                hintText: 'Short note about your residential society',
              ),
              validator: (v) => Validators.required(v, label: 'Description'),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                OutlinedButton(
                  onPressed: _submitting
                      ? null
                      : () => setState(() => _mode = _OnboardingMode.choose),
                  child: const Text('Back'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _createColony,
                    child: Text(
                      _submitting ? 'Creating...' : 'Register colony',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJoin(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final coloniesAsync = ref.watch(coloniesProvider);

    return AppCard(
      key: const ValueKey('join'),
      padding: const EdgeInsets.all(24),
      radius: AppSpacing.radiusXl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Find your colony', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(
            'Search by name, sector, or description to join your neighborhood.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          AppSearchField(
            hintText: 'Search colonies...',
            onChanged: (v) => setState(() => _search = v),
          ),
          const SizedBox(height: 14),
          coloniesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => ErrorRetryView(
              message: err.toString(),
              onRetry: () => ref.invalidate(coloniesProvider),
            ),
            data: (colonies) {
              final filtered = colonies
                  .where(
                    (col) => matchesSearch(
                      _search,
                      [col.name, col.address, col.description],
                    ),
                  )
                  .toList();
              if (filtered.isEmpty) {
                return EmptyStateView(
                  icon: Icons.location_off_outlined,
                  title: 'No colonies found',
                  message: colonies.isEmpty
                      ? 'No colonies are registered yet. Create the first one!'
                      : 'Try a different name or address.',
                );
              }
              return ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final col = filtered[i];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.surfaceMuted,
                        borderRadius: AppSpacing.controlRadius,
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(col.name, style: theme.textTheme.titleSmall),
                                const SizedBox(height: 2),
                                Text(
                                  col.address,
                                  style: theme.textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            onPressed: _submitting ? null : () => _joinColony(col),
                            child: const Text('Join'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _submitting
                ? null
                : () => setState(() => _mode = _OnboardingMode.choose),
            child: const Text('Back'),
          ),
        ],
      ),
    );
  }
}

