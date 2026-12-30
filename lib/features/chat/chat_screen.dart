import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/search_utils.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/search_field.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_provider.dart';

class _PendingOutboundMessage {
  const _PendingOutboundMessage({
    required this.tempId,
    required this.content,
    required this.createdAt,
    this.failed = false,
  });

  final String tempId;
  final String content;
  final DateTime createdAt;
  final bool failed;
}

String formatChatDayLabel(DateTime dt, {DateTime? now}) {
  final current = (now ?? DateTime.now()).toLocal();
  final local = dt.toLocal();
  final today = DateTime(current.year, current.month, current.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return DateFormat('d MMM y').format(local);
}

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, this.initialNeighborId});

  final int? initialNeighborId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen>
    with WidgetsBindingObserver {
  int? _selectedNeighborId;
  List<ChatMessage> _messages = const [];
  final List<_PendingOutboundMessage> _pending = [];
  bool _loadingThread = false;
  bool _sending = false;
  bool _showThreadSearch = false;
  bool _showScrollToBottom = false;
  String _conversationSearch = '';
  String _threadSearch = '';
  String? _threadError;
  Timer? _pollTimer;
  bool _foreground = true;

  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  static const _quickReplies = [
    'Hi neighbor!',
    'Is this still available?',
    'Thanks so much!',
    'Can we meet today?',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollCtrl.addListener(_onScroll);
    _selectedNeighborId = widget.initialNeighborId;
    if (_selectedNeighborId != null) {
      _loadThread(_selectedNeighborId!);
    }
    _startPolling();
  }

  @override
  void didUpdateWidget(covariant ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialNeighborId != oldWidget.initialNeighborId &&
        widget.initialNeighborId != null) {
      _selectNeighbor(widget.initialNeighborId!);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && _selectedNeighborId != null) {
      _loadThread(_selectedNeighborId!, silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _scrollCtrl.removeListener(_onScroll);
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final distanceFromBottom =
        _scrollCtrl.position.maxScrollExtent - _scrollCtrl.position.pixels;
    final shouldShow = distanceFromBottom > 180;
    if (shouldShow != _showScrollToBottom && mounted) {
      setState(() => _showScrollToBottom = shouldShow);
    }
  }

  bool get _isNearBottom {
    if (!_scrollCtrl.hasClients) return true;
    return (_scrollCtrl.position.maxScrollExtent - _scrollCtrl.position.pixels) <
        160;
  }

  void _scrollToBottom({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      if (animated) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      } else {
        _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
      }
    });
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(AppConfig.chatPollInterval, (_) {
      if (!_foreground || !mounted) return;
      ref.invalidate(conversationsProvider);
      if (_selectedNeighborId != null && !_loadingThread) {
        _loadThread(_selectedNeighborId!, silent: true);
      }
    });
  }

  void _selectNeighbor(int id) {
    setState(() {
      _selectedNeighborId = id;
      _showThreadSearch = false;
      _threadSearch = '';
      _pending.clear();
    });
    _loadThread(id);
  }

  Future<void> _loadThread(int neighborId, {bool silent = false}) async {
    final stickBottom = !silent || _isNearBottom;
    if (!silent) {
      setState(() {
        _loadingThread = true;
        _threadError = null;
      });
    }
    try {
      final raw = await ref
          .read(apiClientProvider)
          .get<dynamic>(ApiEndpoints.thread(neighborId));
      final list = raw is List
          ? raw
              .whereType<Map>()
              .map((e) => ChatMessage.fromJson(e.cast<String, dynamic>()))
              .toList()
          : const <ChatMessage>[];
      if (!mounted || _selectedNeighborId != neighborId) return;
      final hadMore = list.length > _messages.length;
      setState(() => _messages = list);
      if (!silent || hadMore) {
        ref.invalidate(conversationsProvider);
        if (stickBottom) _scrollToBottom(animated: silent);
      }
    } on ApiException catch (e) {
      if (mounted && !silent) setState(() => _threadError = e.message);
    } finally {
      if (mounted && !silent) setState(() => _loadingThread = false);
    }
  }

  Future<void> _send([String? presetText, _PendingOutboundMessage? retryItem]) async {
    final text = (presetText ?? retryItem?.content ?? _inputCtrl.text).trim();
    final receiverId = _selectedNeighborId;
    if (text.isEmpty || receiverId == null || _sending) return;

    final tempId =
        retryItem?.tempId ?? 'tmp_${DateTime.now().microsecondsSinceEpoch}';
    if (retryItem == null && presetText == null) _inputCtrl.clear();

    HapticFeedback.lightImpact();
    setState(() {
      _sending = true;
      _pending.removeWhere((p) => p.tempId == tempId);
      _pending.add(_PendingOutboundMessage(
        tempId: tempId,
        content: text,
        createdAt: DateTime.now(),
        failed: false,
      ));
    });
    _scrollToBottom();

    try {
      await ref.read(apiClientProvider).post<dynamic>(
        ApiEndpoints.messages,
        data: {'receiverId': receiverId, 'content': text},
      );
      if (!mounted) return;
      setState(() => _pending.removeWhere((p) => p.tempId == tempId));
      await _loadThread(receiverId, silent: true);
      ref.invalidate(conversationsProvider);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        final idx = _pending.indexWhere((p) => p.tempId == tempId);
        if (idx >= 0) {
          _pending[idx] = _PendingOutboundMessage(
            tempId: tempId,
            content: text,
            createdAt: _pending[idx].createdAt,
            failed: true,
          );
        }
      });
      showAppSnack(context, '${e.message} Tap failed message to retry.',
          isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _openMessageActions(ChatMessage msg, bool isMine) {
    final c = context.colors;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!msg.isDeleted)
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy text'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: msg.content));
                  Navigator.of(ctx).pop();
                  showAppSnack(context, 'Message copied');
                },
              ),
            if (isMine && !msg.isDeleted)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit message'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openEditMessage(msg);
                },
              ),
            if (isMine && !msg.isDeleted)
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: c.danger),
                title:
                    Text('Delete message', style: TextStyle(color: c.danger)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _deleteMessage(msg);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _openEditMessage(ChatMessage msg) {
    final ctrl = TextEditingController(text: msg.content);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit message'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          minLines: 1,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Update message...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final next = ctrl.text.trim();
              if (next.isEmpty) return;
              Navigator.of(ctx).pop();
              try {
                await ref.read(apiClientProvider).patch<dynamic>(
                  ApiEndpoints.message(msg.id),
                  data: {'content': next},
                );
                if (_selectedNeighborId != null) {
                  await _loadThread(_selectedNeighborId!, silent: true);
                }
                ref.invalidate(conversationsProvider);
                if (mounted) showAppSnack(context, 'Message updated');
              } on ApiException catch (e) {
                if (mounted) showAppSnack(context, e.message, isError: true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteMessage(ChatMessage msg) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete message?',
      message:
          'This message will be replaced with "This message was deleted".',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(apiClientProvider).delete(ApiEndpoints.message(msg.id));
      if (_selectedNeighborId != null) {
        await _loadThread(_selectedNeighborId!, silent: true);
      }
      ref.invalidate(conversationsProvider);
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  Future<void> _clearHistory() async {
    final neighborId = _selectedNeighborId;
    if (neighborId == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Clear conversation?',
      message: 'Delete all messages in this thread for both participants?',
      confirmLabel: 'Clear',
      isDestructive: true,
    );
    if (!ok) return;
    try {
      await ref
          .read(apiClientProvider)
          .delete(ApiEndpoints.clearChat(neighborId));
      setState(() {
        _messages = const [];
        _pending.clear();
      });
      ref.invalidate(conversationsProvider);
      if (mounted) showAppSnack(context, 'Chat history cleared');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isWide = !AppBreakpoints.isMobile(context);
    final conversationsAsync = ref.watch(conversationsProvider);
    final members = ref.watch(membersProvider).value ?? const [];
    final me = ref.watch(authProvider).user;

    NeighborhoodUser? activeNeighbor;
    if (_selectedNeighborId != null) {
      final convMatch = (conversationsAsync.value ?? const [])
          .where((cv) => cv.neighbor.id == _selectedNeighborId)
          .map((cv) => cv.neighbor)
          .firstOrNull;
      activeNeighbor = convMatch ??
          members.where((m) => m.id == _selectedNeighborId).firstOrNull;
    }

    final visibleMessages = _threadSearch.trim().isEmpty
        ? _messages
        : _messages
            .where((m) => matchesSearch(_threadSearch, [m.content]))
            .toList();

    Widget listPane = _ConversationListPane(
      conversationsAsync: conversationsAsync,
      members: members.where((m) => m.id != me?.id).toList(),
      selectedId: _selectedNeighborId,
      search: _conversationSearch,
      onSearchChanged: (v) => setState(() => _conversationSearch = v),
      onSelect: _selectNeighbor,
      onRefresh: () async {
        ref.invalidate(conversationsProvider);
        ref.invalidate(membersProvider);
        await ref
            .read(conversationsProvider.future)
            .catchError((_) => const <Conversation>[]);
      },
    );

    Widget threadPane = _selectedNeighborId == null
        ? const EmptyStateView(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Select a conversation',
            message: 'Pick a neighbor from the list to start messaging.',
          )
        : Column(
            children: [
              // Header
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(bottom: BorderSide(color: c.border)),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Row(
                    children: [
                      if (!isWide)
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded),
                          onPressed: () =>
                              setState(() => _selectedNeighborId = null),
                        ),
                      AppAvatar(
                        name: activeNeighbor?.name ?? 'Neighbor',
                        imageUrl: activeNeighbor?.avatarUrl,
                        size: 36,
                        showVerified: activeNeighbor?.isVerified == true,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activeNeighbor?.name ?? 'Conversation',
                              style: Theme.of(context).textTheme.titleSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (activeNeighbor?.apartment != null &&
                                activeNeighbor!.apartment!.isNotEmpty)
                              Text(
                                'Unit ${activeNeighbor.apartment}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Search in chat',
                        onPressed: () => setState(() {
                          _showThreadSearch = !_showThreadSearch;
                          if (!_showThreadSearch) _threadSearch = '';
                        }),
                        icon: Icon(
                          _showThreadSearch
                              ? Icons.close_rounded
                              : Icons.search_rounded,
                          color: c.secondaryText,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Clear history',
                        onPressed: _clearHistory,
                        icon: Icon(Icons.delete_sweep_outlined,
                            color: c.mutedText),
                      ),
                    ],
                  ),
                ),
              ),
              if (_showThreadSearch)
                Container(
                  color: c.surface,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: AppSearchField(
                    hintText: 'Search messages...',
                    onChanged: (v) => setState(() => _threadSearch = v),
                  ),
                ),

              // Thread Messages
              Expanded(
                child: Stack(
                  children: [
                    RefreshIndicator(
                      color: c.primary,
                      onRefresh: () => _loadThread(_selectedNeighborId!),
                      child: _loadingThread
                          ? const SkeletonListView(
                              itemCount: 4,
                              itemHeight: 68,
                              compact: true,
                            )
                          : _threadError != null
                              ? ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  children: [
                                    const SizedBox(height: 60),
                                    ErrorRetryView(
                                      message: _threadError!,
                                      onRetry: () =>
                                          _loadThread(_selectedNeighborId!),
                                    ),
                                  ],
                                )
                              : (visibleMessages.isEmpty && _pending.isEmpty)
                                  ? ListView(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: const EdgeInsets.all(24),
                                      children: [
                                        const SizedBox(height: 40),
                                        EmptyStateView(
                                          icon: Icons.waving_hand_outlined,
                                          title: _threadSearch.isNotEmpty
                                              ? 'No matching messages'
                                              : 'Say hello!',
                                          message: _threadSearch.isNotEmpty
                                              ? 'Try another search term.'
                                              : 'Send the first message or pick a quick reply.',
                                        ),
                                        if (_threadSearch.isEmpty)
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            alignment: WrapAlignment.center,
                                            children: _quickReplies
                                                .map(
                                                  (q) => ActionChip(
                                                    label: Text(q),
                                                    onPressed: () => _send(q),
                                                  ),
                                                )
                                                .toList(),
                                          ),
                                      ],
                                    )
                                  : ListView.builder(
                                      controller: _scrollCtrl,
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: const EdgeInsets.fromLTRB(
                                          14, 14, 14, 18),
                                      itemCount: visibleMessages.length +
                                          _pending.length,
                                      itemBuilder: (_, i) {
                                        if (i >= visibleMessages.length) {
                                          final p = _pending[
                                              i - visibleMessages.length];
                                          return Align(
                                            alignment: Alignment.centerRight,
                                            child: GestureDetector(
                                              onTap: p.failed
                                                  ? () => _send(null, p)
                                                  : null,
                                              child: Container(
                                                constraints:
                                                    const BoxConstraints(
                                                        maxWidth: 420),
                                                margin: const EdgeInsets.only(
                                                    bottom: 8),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 14,
                                                  vertical: 10,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: p.failed
                                                      ? c.dangerSoft
                                                      : c.primary.withValues(
                                                          alpha: 0.72),
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                  border: p.failed
                                                      ? Border.all(
                                                          color: c.danger)
                                                      : null,
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        p.content,
                                                        style: TextStyle(
                                                          color: p.failed
                                                              ? c.danger
                                                              : c.onPrimary,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Icon(
                                                      p.failed
                                                          ? Icons.refresh_rounded
                                                          : Icons
                                                              .schedule_rounded,
                                                      size: 14,
                                                      color: p.failed
                                                          ? c.danger
                                                          : c.onPrimary,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          );
                                        }

                                        final m = visibleMessages[i];
                                        final isMine = m.senderId == me?.id;
                                        final dayLabel =
                                            formatChatDayLabel(m.createdAt);
                                        final showDayHeader = i == 0 ||
                                            formatChatDayLabel(
                                                    visibleMessages[i - 1]
                                                        .createdAt) !=
                                                dayLabel;

                                        return Column(
                                          children: [
                                            if (showDayHeader)
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        vertical: 10),
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 12,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: c.surfaceMuted,
                                                    borderRadius:
                                                        AppSpacing.pillRadius,
                                                  ),
                                                  child: Text(
                                                    dayLabel,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .labelSmall,
                                                  ),
                                                ),
                                              ),
                                            Align(
                                              alignment: isMine
                                                  ? Alignment.centerRight
                                                  : Alignment.centerLeft,
                                              child: GestureDetector(
                                                onLongPress: () =>
                                                    _openMessageActions(
                                                        m, isMine),
                                                child: Container(
                                                  constraints:
                                                      const BoxConstraints(
                                                          maxWidth: 420),
                                                  margin: const EdgeInsets.only(
                                                      bottom: 7),
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 14,
                                                    vertical: 9,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: m.isDeleted
                                                        ? c.surfaceMuted
                                                        : (isMine
                                                            ? c.primary
                                                            : c.surface),
                                                    borderRadius:
                                                        BorderRadius.only(
                                                      topLeft:
                                                          const Radius.circular(
                                                              18),
                                                      topRight:
                                                          const Radius.circular(
                                                              18),
                                                      bottomLeft:
                                                          Radius.circular(
                                                              isMine ? 18 : 4),
                                                      bottomRight:
                                                          Radius.circular(
                                                              isMine ? 4 : 18),
                                                    ),
                                                    border: isMine
                                                        ? null
                                                        : Border.all(
                                                            color: c.border),
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.end,
                                                    children: [
                                                      Text(
                                                        m.content,
                                                        style: TextStyle(
                                                          color: m.isDeleted
                                                              ? c.mutedText
                                                              : (isMine
                                                                  ? c.onPrimary
                                                                  : c.foreground),
                                                          fontStyle: m.isDeleted
                                                              ? FontStyle.italic
                                                              : FontStyle
                                                                  .normal,
                                                          fontSize: 14.5,
                                                          height: 1.38,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 3),
                                                      Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Text(
                                                            '${m.isEdited ? 'edited · ' : ''}${formatTimeOnly(m.createdAt)}',
                                                            style: TextStyle(
                                                              fontSize: 10.5,
                                                              color: isMine &&
                                                                      !m
                                                                          .isDeleted
                                                                  ? c.onPrimary
                                                                      .withValues(
                                                                          alpha:
                                                                              0.80)
                                                                  : c.mutedText,
                                                            ),
                                                          ),
                                                          if (isMine &&
                                                              !m.isDeleted) ...[
                                                            const SizedBox(
                                                                width: 4),
                                                            Icon(
                                                              m.isRead
                                                                  ? Icons
                                                                      .done_all_rounded
                                                                  : Icons
                                                                      .done_rounded,
                                                              size: 13,
                                                              color: m.isRead
                                                                  ? Colors.white
                                                                  : c.onPrimary
                                                                      .withValues(
                                                                          alpha:
                                                                              0.7),
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                    ),
                    if (_showScrollToBottom)
                      Positioned(
                        right: 14,
                        bottom: 14,
                        child: FloatingActionButton.small(
                          onPressed: _scrollToBottom,
                          backgroundColor: c.surface,
                          foregroundColor: c.primary,
                          elevation: 3,
                          child: const Icon(Icons.keyboard_arrow_down_rounded),
                        ),
                      ),
                  ],
                ),
              ),

              // Composer
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.border)),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _inputCtrl,
                          minLines: 1,
                          maxLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: InputDecoration(
                            hintText: 'Write a message...',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(color: c.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(color: c.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide:
                                  BorderSide(color: c.primary, width: 1.4),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending ? null : () => _send(),
                        icon: _sending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded, size: 18),
                        style: IconButton.styleFrom(
                          backgroundColor: c.primary,
                          foregroundColor: c.onPrimary,
                          minimumSize: const Size(44, 44),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );

    // On mobile, intercept system Back while a chat thread is open so it
    // returns to the conversation list before leaving ChatScreen.
    final content = Scaffold(
      backgroundColor: c.background,
      appBar: !isWide && _selectedNeighborId == null
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              title: const Text('Messages'),
            )
          : null,
      body: isWide
          ? Row(
              children: [
                SizedBox(
                  width: 320,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.surface,
                      border: Border(right: BorderSide(color: c.border)),
                    ),
                    child: listPane,
                  ),
                ),
                Expanded(child: threadPane),
              ],
            )
          : (_selectedNeighborId == null ? listPane : threadPane),
    );

    if (!isWide && _selectedNeighborId != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          setState(() => _selectedNeighborId = null);
        },
        child: content,
      );
    }

    return content;
  }
}

class _ConversationListPane extends StatelessWidget {
  const _ConversationListPane({
    required this.conversationsAsync,
    required this.members,
    required this.selectedId,
    required this.search,
    required this.onSearchChanged,
    required this.onSelect,
    required this.onRefresh,
  });

  final AsyncValue<List<Conversation>> conversationsAsync;
  final List<NeighborhoodUser> members;
  final int? selectedId;
  final String search;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<int> onSelect;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: AppSearchField(
            hintText: 'Search neighbors or chats...',
            onChanged: onSearchChanged,
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: c.primary,
            onRefresh: onRefresh,
            child: conversationsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: SkeletonListView(
                  itemCount: 4,
                  itemHeight: 68,
                  compact: true,
                ),
              ),
              error: (err, _) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  ErrorRetryView(
                    message: err.toString(),
                    onRetry: onRefresh,
                  ),
                ],
              ),
              data: (conversations) {
                final filteredConvs = conversations
                    .where((cv) => matchesSearch(
                          search,
                          [
                            cv.neighbor.name,
                            cv.neighbor.username,
                            cv.lastMessage.content,
                          ],
                        ))
                    .toList();
                final convNeighborIds =
                    conversations.map((cv) => cv.neighbor.id).toSet();
                final newNeighbors = members
                    .where((m) => !convNeighborIds.contains(m.id))
                    .where((m) => matchesSearch(
                          search,
                          [m.name, m.username, m.apartment],
                        ))
                    .toList();

                if (filteredConvs.isEmpty && newNeighbors.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 60),
                      EmptyStateView(
                        icon: Icons.people_outline_rounded,
                        title: 'No matching chats',
                        message:
                            'Try another name or wait for neighbors to join.',
                      ),
                    ],
                  );
                }

                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  children: [
                    if (filteredConvs.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        child: Text(
                          'RECENT CHATS',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      for (final cv in filteredConvs)
                        ListTile(
                          selected: cv.neighbor.id == selectedId,
                          selectedTileColor: c.primarySoft,
                          onTap: () => onSelect(cv.neighbor.id),
                          leading: AppAvatar(
                            name: cv.neighbor.name,
                            imageUrl: cv.neighbor.avatarUrl,
                            showVerified: cv.neighbor.isVerified,
                          ),
                          title: Text(
                            cv.neighbor.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          subtitle: Text(
                            cv.lastMessage.content,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          trailing: cv.unreadCount > 0
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: c.primary,
                                    borderRadius: AppSpacing.pillRadius,
                                  ),
                                  child: Text(
                                    '${cv.unreadCount}',
                                    style: TextStyle(
                                      color: c.onPrimary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                )
                              : Text(
                                  formatRelativeTime(cv.lastMessage.createdAt),
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                        ),
                    ],
                    if (newNeighbors.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                        child: Text(
                          'START A CHAT',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      for (final m in newNeighbors)
                        ListTile(
                          selected: m.id == selectedId,
                          selectedTileColor: c.primarySoft,
                          onTap: () => onSelect(m.id),
                          leading: AppAvatar(
                            name: m.name,
                            imageUrl: m.avatarUrl,
                            size: 36,
                            showVerified: m.isVerified,
                          ),
                          title: Text(m.name,
                              style: Theme.of(context).textTheme.titleSmall),
                          subtitle: Text(
                            m.apartment != null && m.apartment!.isNotEmpty
                                ? 'Unit ${m.apartment}'
                                : '@${m.username}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
