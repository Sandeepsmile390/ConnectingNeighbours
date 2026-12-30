import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/widgets/adaptive_shell.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/status_badge.dart';
import '../auth/auth_provider.dart';

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});

  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  bool _showResolved = false;

  Future<void> _resolve(SafetyAlert alert) async {
    try {
      await ref
          .read(apiClientProvider)
          .post<dynamic>(ApiEndpoints.resolveAlert(alert.id));
      ref.invalidate(alertsProvider);
      ref.invalidate(feedStatsProvider);
      if (mounted) showAppSnack(context, 'Alert marked as resolved');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  Future<void> _delete(SafetyAlert alert) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete alert?',
      message: 'Remove "${alert.title}" permanently?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(apiClientProvider).delete(ApiEndpoints.alert(alert.id));
      ref.invalidate(alertsProvider);
      ref.invalidate(feedStatsProvider);
      if (mounted) showAppSnack(context, 'Alert deleted');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  void _openComposer() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AlertComposerSheet(
        onCreated: () {
          ref.invalidate(alertsProvider);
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
    final alertsAsync = ref.watch(alertsProvider);

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => AdaptiveShell.goBack(context),
              ),
              title: const Text('Safety Alerts'),
            )
          : null,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openComposer,
        backgroundColor: c.danger,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.warning_amber_rounded),
        label: const Text('Report alert'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(alertsProvider);
          await ref
              .read(alertsProvider.future)
              .catchError((_) => const <SafetyAlert>[]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: PageContainer(
            maxWidth: 820,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Active')),
                    ButtonSegment(value: true, label: Text('Resolved')),
                  ],
                  selected: {_showResolved},
                  onSelectionChanged: (s) =>
                      setState(() => _showResolved = s.first),
                ),
                const SizedBox(height: 16),
                alertsAsync.when(
                  loading: () =>
                      const SkeletonListView(itemCount: 3, itemHeight: 120),
                  error: (err, _) => ErrorRetryView(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(alertsProvider),
                  ),
                  data: (alerts) {
                    final filtered = alerts
                        .where((a) => a.isResolved == _showResolved)
                        .toList();
                    if (filtered.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.verified_user_outlined,
                        title: _showResolved
                            ? 'No resolved alerts'
                            : 'All clear in your colony',
                        message: _showResolved
                            ? 'Resolved notices will appear here.'
                            : 'No active safety warnings right now.',
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) {
                        final alert = filtered[i];
                        final canManage = user?.id == alert.reporterId ||
                            user?.isColonyAdmin == true;
                        final isUrgent = !alert.isResolved &&
                            (alert.severity == 'emergency' ||
                                alert.severity == 'high');

                        return AppCard(
                          borderColor:
                              isUrgent ? c.danger.withValues(alpha: 0.45) : null,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  alertSeverityBadge(context, alert.severity),
                                  if (alert.isResolved) ...[
                                    const SizedBox(width: 8),
                                    StatusBadge(
                                      label: 'Resolved',
                                      foreground: c.success,
                                      background: c.successSoft,
                                      icon: Icons.check_circle_outline_rounded,
                                    ),
                                  ],
                                  const Spacer(),
                                  Text(
                                    formatRelativeTime(alert.createdAt),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(alert.title,
                                  style: theme.textTheme.titleMedium),
                              const SizedBox(height: 6),
                              Text(alert.description,
                                  style: theme.textTheme.bodyMedium),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Text(
                                    'Reported by ${alert.reporter.name}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const Spacer(),
                                  if (canManage && !alert.isResolved)
                                    OutlinedButton.icon(
                                      onPressed: () => _resolve(alert),
                                      icon: const Icon(Icons.check_rounded,
                                          size: 16),
                                      label: const Text('Resolve'),
                                    ),
                                  if (canManage) ...[
                                    const SizedBox(width: 4),
                                    IconButton(
                                      tooltip: 'Delete alert',
                                      onPressed: () => _delete(alert),
                                      icon: Icon(Icons.delete_outline_rounded,
                                          size: 18, color: c.mutedText),
                                    ),
                                  ],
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

class _AlertComposerSheet extends ConsumerStatefulWidget {
  const _AlertComposerSheet({required this.onCreated});

  final VoidCallback onCreated;

  @override
  ConsumerState<_AlertComposerSheet> createState() =>
      _AlertComposerSheetState();
}

class _AlertComposerSheetState extends ConsumerState<_AlertComposerSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _severity = 'medium';
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    if (_severity == 'emergency') {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Send emergency alert?',
        message:
            'This highlights an emergency warning for everyone in your colony. Please only use this for genuine emergencies.',
        confirmLabel: 'Broadcast alert',
        isDestructive: true,
      );
      if (!confirmed) return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(apiClientProvider).post<dynamic>(
        ApiEndpoints.alerts,
        data: {
          'title': _titleCtrl.text.trim(),
          'description': _descCtrl.text.trim(),
          'severity': _severity,
        },
      );
      widget.onCreated();
      if (mounted) {
        Navigator.of(context).pop();
        showAppSnack(context, 'Safety alert published');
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
              Text('Report safety alert',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _severity,
                decoration: const InputDecoration(labelText: 'Severity'),
                items: const [
                  DropdownMenuItem(value: 'low', child: Text('Low (Info)')),
                  DropdownMenuItem(
                      value: 'medium', child: Text('Medium (Caution)')),
                  DropdownMenuItem(value: 'high', child: Text('High (Urgent)')),
                  DropdownMenuItem(
                      value: 'emergency',
                      child: Text('Emergency (Immediate)')),
                ],
                onChanged: (v) => setState(() => _severity = v ?? 'medium'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Alert headline',
                  hintText: 'e.g. Water supply shutoff in Block B',
                ),
                validator: (v) => Validators.required(v, label: 'Headline'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Details & location',
                ),
                validator: (v) => Validators.required(v, label: 'Details'),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _saving ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.colors.danger,
                  foregroundColor: Colors.white,
                ),
                child: Text(_saving ? 'Publishing...' : 'Publish alert'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

