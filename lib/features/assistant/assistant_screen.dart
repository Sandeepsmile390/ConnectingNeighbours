import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/widgets/adaptive_shell.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../shared/providers/app_providers.dart';

class _AiMessage {
  const _AiMessage({
    required this.text,
    required this.isUser,
    this.isError = false,
  });

  final String text;
  final bool isUser;
  final bool isError;
}

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_AiMessage> _messages = [];
  bool _sending = false;
  String? _lastPrompt;

  static const _suggestions = [
    'What events are coming up?',
    'Any items for sale or free?',
    'Are there active safety alerts?',
    'What shared resources are available?',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _ask(String prompt) async {
    final text = prompt.trim();
    if (text.isEmpty || _sending) return;
    _lastPrompt = text;
    _ctrl.clear();
    setState(() {
      _messages.add(_AiMessage(text: text, isUser: true));
      _sending = true;
    });
    _scrollToBottom();

    try {
      final data = await ref.read(apiClientProvider).post<Map<String, dynamic>>(
        ApiEndpoints.aiQuery,
        data: {'message': text},
      );
      final reply = (data['response'] ?? 'No response returned.').toString();
      if (mounted) {
        setState(() => _messages.add(_AiMessage(text: reply, isUser: false)));
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(
          () => _messages.add(
            _AiMessage(text: e.message, isUser: false, isError: true),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => AdaptiveShell.goBack(context),
              ),
              title: const Text('AI Neighborhood Guide'),
              actions: [
                if (_messages.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear chat',
                    onPressed: () => setState(() => _messages.clear()),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
              ],
            )
          : null,
      body: Column(
        children: [
          if (!isMobile && _messages.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => _messages.clear()),
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('New conversation'),
              ),
            ),
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Column(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: c.primarySoft,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.auto_awesome_rounded,
                                  color: c.primary, size: 28),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Ask your neighborhood guide',
                              style: theme.textTheme.headlineSmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Powered by live colony data — events, marketplace listings, active safety alerts, and shared resources.',
                              style: theme.textTheme.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 22),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: _suggestions
                                  .map(
                                    (s) => ActionChip(
                                      label: Text(s),
                                      onPressed: () => _ask(s),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(20),
                    itemCount: _messages.length + (_sending ? 1 : 0),
                    itemBuilder: (_, i) {
                      if (i == _messages.length) {
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: c.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: c.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Text('Checking live colony data...'),
                              ],
                            ),
                          ),
                        );
                      }
                      final m = _messages[i];
                      return Align(
                        alignment: m.isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 620),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 12),
                          decoration: BoxDecoration(
                            color: m.isError
                                ? c.dangerSoft
                                : (m.isUser ? c.primary : c.surface),
                            borderRadius: BorderRadius.circular(16),
                            border: m.isUser
                                ? null
                                : Border.all(
                                    color: m.isError ? c.danger : c.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SelectableText(
                                m.text,
                                style: TextStyle(
                                  color: m.isError
                                      ? c.danger
                                      : (m.isUser ? c.onPrimary : c.foreground),
                                  height: 1.45,
                                ),
                              ),
                              if (m.isError && _lastPrompt != null) ...[
                                const SizedBox(height: 6),
                                TextButton.icon(
                                  onPressed: () => _ask(_lastPrompt!),
                                  icon: const Icon(Icons.refresh_rounded,
                                      size: 16),
                                  label: const Text('Retry'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(top: BorderSide(color: c.border)),
            ),
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          textInputAction: TextInputAction.send,
                          onSubmitted: _ask,
                          decoration: const InputDecoration(
                            hintText: 'Ask about events, alerts, listings...',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending ? null : () => _ask(_ctrl.text),
                        icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                        style: IconButton.styleFrom(
                          backgroundColor: c.primary,
                          foregroundColor: c.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

