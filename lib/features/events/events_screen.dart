import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  String _search = '';
  String _filter = 'upcoming'; // upcoming | going | past

  Future<void> _toggleRsvp(CommunityEvent event) async {
    try {
      await ref
          .read(apiClientProvider)
          .post<dynamic>(ApiEndpoints.rsvpEvent(event.id));
      ref.invalidate(eventsProvider);
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  Future<void> _deleteEvent(CommunityEvent event) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete event?',
      message: 'Remove "${event.title}" from the colony calendar?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(apiClientProvider).delete(ApiEndpoints.event(event.id));
      ref.invalidate(eventsProvider);
      ref.invalidate(feedStatsProvider);
      if (mounted) showAppSnack(context, 'Event deleted');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  void _openComposer() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EventComposerSheet(
        onCreated: () {
          ref.invalidate(eventsProvider);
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
    final eventsAsync = ref.watch(eventsProvider);

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              title: const Text('Events'),
              actions: [
                IconButton(
                  tooltip: 'Create event',
                  onPressed: _openComposer,
                  icon: Icon(Icons.event_available_outlined, color: c.primary),
                ),
              ],
            )
          : null,
      floatingActionButton: isMobile
          ? FloatingActionButton(
              onPressed: _openComposer,
              backgroundColor: c.primary,
              foregroundColor: c.onPrimary,
              child: const Icon(Icons.add_rounded),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(eventsProvider);
          await ref
              .read(eventsProvider.future)
              .catchError((_) => const <CommunityEvent>[]);
        },
        color: c.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: PageContainer(
            maxWidth: 860,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppSearchField(
                        hintText: 'Search events, locations, or organizers...',
                        onChanged: (v) => setState(() => _search = v),
                      ),
                    ),
                    if (!isMobile) ...[
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: _openComposer,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('New event'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'upcoming', label: Text('Upcoming')),
                    ButtonSegment(value: 'going', label: Text('Going')),
                    ButtonSegment(value: 'past', label: Text('Past')),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (s) => setState(() => _filter = s.first),
                ),
                const SizedBox(height: 16),
                eventsAsync.when(
                  loading: () =>
                      const SkeletonListView(itemCount: 3, itemHeight: 132),
                  error: (err, _) => ErrorRetryView(
                    message: err.toString(),
                    onRetry: () => ref.invalidate(eventsProvider),
                  ),
                  data: (events) {
                    var list = events.where((e) {
                      if (_filter == 'upcoming' && e.isPast) return false;
                      if (_filter == 'past' && !e.isPast) return false;
                      if (_filter == 'going' && !e.isRsvpedByMe) return false;
                      return matchesSearch(
                        _search,
                        [e.title, e.description, e.location, e.organizer.name],
                      );
                    }).toList();

                    if (_filter == 'past') {
                      list.sort((a, b) => b.startsAt.compareTo(a.startsAt));
                    } else {
                      list.sort((a, b) => a.startsAt.compareTo(b.startsAt));
                    }

                    if (list.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.event_outlined,
                        title: _filter == 'going'
                            ? 'No RSVPs yet'
                            : 'No events here',
                        message: _filter == 'going'
                            ? 'RSVP to an upcoming colony event to keep track of it here.'
                            : 'Host a meetup, clean-up drive, or celebration.',
                        actionLabel: 'Create event',
                        onAction: _openComposer,
                      );
                    }

                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) {
                        final ev = list[i];
                        final canDelete = user?.id == ev.organizerId ||
                            user?.isColonyAdmin == true;
                        final localStart = ev.startsAt.toLocal();

                        return AppCard(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Calendar Date Tile
                              Container(
                                width: 58,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: ev.isPast
                                      ? c.surfaceMuted
                                      : c.primarySoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      const [
                                        'JAN',
                                        'FEB',
                                        'MAR',
                                        'APR',
                                        'MAY',
                                        'JUN',
                                        'JUL',
                                        'AUG',
                                        'SEP',
                                        'OCT',
                                        'NOV',
                                        'DEC',
                                      ][localStart.month - 1],
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: ev.isPast
                                            ? c.mutedText
                                            : c.primary,
                                      ),
                                    ),
                                    Text(
                                      '${localStart.day}',
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(
                                        color: ev.isPast
                                            ? c.secondaryText
                                            : c.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            ev.title,
                                            style: theme.textTheme.titleMedium,
                                          ),
                                        ),
                                        if (ev.isRsvpedByMe)
                                          StatusBadge(
                                            label: 'Going',
                                            foreground: c.success,
                                            background: c.successSoft,
                                            icon: Icons.check_rounded,
                                          ),
                                        if (canDelete)
                                          IconButton(
                                            tooltip: 'Delete event',
                                            onPressed: () => _deleteEvent(ev),
                                            icon: Icon(
                                              Icons.delete_outline_rounded,
                                              size: 18,
                                              color: c.mutedText,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      formatEventDateTime(ev.startsAt),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: c.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(Icons.place_outlined,
                                            size: 14, color: c.mutedText),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            ev.location,
                                            style: theme.textTheme.bodySmall,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      ev.description,
                                      style: theme.textTheme.bodyMedium,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Text(
                                          '${ev.rsvpCount} going · by ${ev.organizer.name}',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        const Spacer(),
                                        if (!ev.isPast)
                                          ev.isRsvpedByMe
                                              ? OutlinedButton.icon(
                                                  onPressed: () =>
                                                      _toggleRsvp(ev),
                                                  icon: const Icon(
                                                    Icons.check_rounded,
                                                    size: 16,
                                                  ),
                                                  label: const Text('Going'),
                                                )
                                              : ElevatedButton(
                                                  onPressed: () =>
                                                      _toggleRsvp(ev),
                                                  child: const Text('RSVP'),
                                                ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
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

class _EventComposerSheet extends ConsumerStatefulWidget {
  const _EventComposerSheet({required this.onCreated});

  final VoidCallback onCreated;

  @override
  ConsumerState<_EventComposerSheet> createState() =>
      _EventComposerSheetState();
}

class _EventComposerSheetState extends ConsumerState<_EventComposerSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  DateTime _startsAt = DateTime.now().add(const Duration(days: 1, hours: 2));
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _locationCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startsAt,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked == null) return;
    setState(() {
      _startsAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _startsAt.hour,
        _startsAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startsAt),
    );
    if (picked == null) return;
    setState(() {
      _startsAt = DateTime(
        _startsAt.year,
        _startsAt.month,
        _startsAt.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    if (_startsAt.isBefore(DateTime.now())) {
      showAppSnack(context, 'Please choose a future date and time.',
          isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(apiClientProvider).post<dynamic>(
        ApiEndpoints.events,
        data: {
          'title': _titleCtrl.text.trim(),
          'location': _locationCtrl.text.trim(),
          'description': _descCtrl.text.trim(),
          'startsAt': _startsAt.toUtc().toIso8601String(),
        },
      );
      widget.onCreated();
      if (mounted) {
        Navigator.of(context).pop();
        showAppSnack(context, 'Event created');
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
              Text('New event',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(labelText: 'Event title'),
                validator: (v) => Validators.required(v, label: 'Title'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _locationCtrl,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  hintText: 'e.g. Clubhouse Lawn',
                ),
                validator: (v) => Validators.required(v, label: 'Location'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_rounded, size: 16),
                      label: Text(formatShortDate(_startsAt)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.schedule_rounded, size: 16),
                      label: Text(formatTimeOnly(_startsAt)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
                validator: (v) => Validators.required(v, label: 'Description'),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Creating...' : 'Create event'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

