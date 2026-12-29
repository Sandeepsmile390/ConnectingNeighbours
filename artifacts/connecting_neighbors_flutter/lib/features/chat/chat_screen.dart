import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_providers.dart';
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/state_views.dart';
import '../auth/auth_provider.dart';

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
  bool _loadingThread = false;
  bool _sending = false;
  String? _threadError;
  Timer? _pollTimer;
  bool _foreground = true;

  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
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
    setState(() => _selectedNeighborId = id);
    _loadThread(id);
  }

  Future<void> _loadThread(int neighborId, {bool silent = false}) async {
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
      if (!mounted) return;
      setState(() => _messages = list);
      if (!silent) {
        ref.invalidate(conversationsProvider);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollCtrl.hasClients) {
            _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
          }
        });
      }
    } on ApiException catch (e) {
      if (mounted && !silent) setState(() => _threadError = e.message);
    } finally {
      if (mounted && !silent) setState(() => _loadingThread = false);
    }
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    final receiverId = _selectedNeighborId;
    if (text.isEmpty || receiverId == null || _sending) return;

    setState(() => _sending = true);
    try {
      await ref.read(apiClientProvider).post<dynamic>(
        ApiEndpoints.messages,
        data: {'receiverId': receiverId, 'content': text},
      );
      _inputCtrl.clear();
      await _loadThread(receiverId, silent: true);
      ref.invalidate(conversationsProvider);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollCtrl.hasClients) {
          _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _deleteMessage(ChatMessage msg) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete message?',
      message: 'This message will be replaced with "This message was deleted".',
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
      setState(() => _messages = const []);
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

    Widget listPane = _ConversationListPane(
      conversationsAsync: conversationsAsync,
      members: members.where((m) => m.id != me?.id).toList(),
      selectedId: _selectedNeighborId,
      onSelect: _selectNeighbor,
    );

    Widget threadPane = _selectedNeighborId == null
        ? const EmptyStateView(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Select a conversation',
            message: 'Pick a neighbor from the list to start messaging.',
          )
        : Column(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(bottom: BorderSide(color: c.border)),
                ),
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
                      tooltip: 'Clear history',
                      onPressed: _clearHistory,
                      icon: Icon(Icons.delete_sweep_outlined,
                          color: c.mutedText),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loadingThread
                    ? const Center(child: CircularProgressIndicator())
                    : _threadError != null
                        ? ErrorRetryView(
                            message: _threadError!,
                            onRetry: () => _loadThread(_selectedNeighborId!),
                          )
                        : _messages.isEmpty
                            ? const EmptyStateView(
                                icon: Icons.waving_hand_outlined,
                                title: 'Say hello!',
                                message: 'Send the first message below.',
                              )
                            : ListView.builder(
                                controller: _scrollCtrl,
                                padding: const EdgeInsets.all(16),
                                itemCount: _messages.length,
                                itemBuilder: (_, i) {
                                  final m = _messages[i];
                                  final isMine = m.senderId == me?.id;
                                  return Align(
                                    alignment: isMine
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: GestureDetector(
                                      onLongPress: isMine && !m.isDeleted
                                          ? () => _deleteMessage(m)
                                          : null,
                                      child: Container(
                                        constraints: const BoxConstraints(
                                            maxWidth: 420),
                                        margin:
                                            const EdgeInsets.only(bottom: 8),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: m.isDeleted
                                              ? c.surfaceMuted
                                              : (isMine
                                                  ? c.primary
                                                  : c.surface),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: isMine
                                              ? null
                                              : Border.all(color: c.border),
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
                                                    : FontStyle.normal,
                                                fontSize: 14.5,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${m.isEdited ? 'edited · ' : ''}${formatTimeOnly(m.createdAt)}',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: isMine && !m.isDeleted
                                                    ? c.onPrimary
                                                        .withValues(alpha: 0.78)
                                                    : c.mutedText,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.border)),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _inputCtrl,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            hintText: 'Write a message...',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending ? null : _send,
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
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );

    return Scaffold(
      backgroundColor: c.background,
      appBar: !isWide && _selectedNeighborId == null
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go('/more'),
              ),
              title: const Text('Messages'),
            )
          : null,
      body: isWide
          ? Row(
              children: [
                SizedBox(
                  width: 310,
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
  }
}

class _ConversationListPane extends StatelessWidget {
  const _ConversationListPane({
    required this.conversationsAsync,
    required this.members,
    required this.selectedId,
    required this.onSelect,
  });

  final AsyncValue<List<Conversation>> conversationsAsync;
  final List<NeighborhoodUser> members;
  final int? selectedId;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return conversationsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(err.toString(), style: TextStyle(color: c.danger)),
      ),
      data: (conversations) {
        final convNeighborIds =
            conversations.map((cv) => cv.neighbor.id).toSet();
        final newNeighbors =
            members.where((m) => !convNeighborIds.contains(m.id)).toList();

        if (conversations.isEmpty && newNeighbors.isEmpty) {
          return const EmptyStateView(
            icon: Icons.people_outline_rounded,
            title: 'No neighbors yet',
            message: 'Once others join your colony you can message them here.',
          );
        }

        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            if (conversations.isNotEmpty) ...[
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Text(
                  'RECENT CHATS',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
              for (final cv in conversations)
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
    );
  }
}

