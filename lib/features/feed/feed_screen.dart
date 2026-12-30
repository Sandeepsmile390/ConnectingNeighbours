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
import '../../shared/widgets/app_avatar.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/search_field.dart';
import '../../shared/widgets/state_views.dart';
import '../../shared/widgets/status_badge.dart';
import '../auth/auth_provider.dart';

const _categories = [
  ('all', 'All'),
  ('saved', 'Saved'),
  ('general', 'General'),
  ('announcement', 'Announcements'),
  ('helpNeeded', 'Help needed'),
  ('lostFound', 'Lost & Found'),
  ('recommendation', 'Recommendations'),
  ('safety', 'Safety'),
];

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  String _search = '';
  String _category = 'all';

  Future<void> _toggleLike(CommunityPost post) async {
    try {
      final api = ref.read(apiClientProvider);
      await api.post<dynamic>(ApiEndpoints.likePost(post.id));
      ref.invalidate(postsProvider);
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  Future<void> _deletePost(CommunityPost post) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete post?',
      message: 'This post and its comments will be permanently removed.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed) return;
    try {
      await ref.read(apiClientProvider).delete(ApiEndpoints.post(post.id));
      ref.invalidate(postsProvider);
      ref.invalidate(recentActivityProvider);
      if (mounted) showAppSnack(context, 'Post deleted');
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  void _openComposer({CommunityPost? existing}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PostComposerSheet(
        existing: existing,
        onSaved: () {
          ref.invalidate(postsProvider);
          ref.invalidate(recentActivityProvider);
          ref.invalidate(feedStatsProvider);
        },
      ),
    );
  }

  void _openComments(CommunityPost post) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CommentsSheet(
        post: post,
        onCommentChanged: () => ref.invalidate(postsProvider),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final isMobile = AppBreakpoints.isMobile(context);
    final user = ref.watch(authProvider).user;
    final postsAsync = ref.watch(postsProvider);
    final savedIds = ref.watch(savedPostsProvider);

    return Scaffold(
      backgroundColor: c.background,
      appBar: isMobile
          ? AppBar(
              title: const Text('Community Feed'),
              actions: [
                IconButton(
                  tooltip: 'New post',
                  onPressed: () => _openComposer(),
                  icon: Icon(Icons.edit_square, color: c.primary),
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
          ref.invalidate(postsProvider);
          await ref
              .read(postsProvider.future)
              .catchError((_) => const <CommunityPost>[]);
        },
        color: c.primary,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: PageContainer(
                maxWidth: 780,
                padding: EdgeInsets.fromLTRB(
                  isMobile ? 16 : 24,
                  isMobile ? 14 : 20,
                  isMobile ? 16 : 24,
                  12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: AppSearchField(
                            hintText: 'Search posts or neighbors...',
                            onChanged: (v) => setState(() => _search = v),
                          ),
                        ),
                        if (!isMobile) ...[
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: () => _openComposer(),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('New post'),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _categories.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final (key, label) = _categories[i];
                          final selected = _category == key;
                          return ChoiceChip(
                            label: Text(
                              key == 'saved' && savedIds.isNotEmpty
                                  ? '$label (${savedIds.length})'
                                  : label,
                            ),
                            selected: selected,
                            onSelected: (_) => setState(() => _category = key),
                            selectedColor: c.primarySoft,
                            labelStyle: TextStyle(
                              color: selected ? c.primary : c.secondaryText,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                            side: BorderSide(
                              color: selected ? c.primary : c.border,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            postsAsync.when(
              loading: () => const SliverToBoxAdapter(
                child: PageContainer(
                  maxWidth: 780,
                  child: SkeletonListView(itemCount: 4, itemHeight: 150),
                ),
              ),
              error: (err, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorRetryView(
                  message: err.toString(),
                  onRetry: () => ref.invalidate(postsProvider),
                ),
              ),
              data: (posts) {
                final filtered = posts.where((p) {
                  if (_category == 'saved' && !savedIds.contains(p.id)) {
                    return false;
                  } else if (_category != 'all' &&
                      _category != 'saved' &&
                      p.category != _category) {
                    return false;
                  }
                  return matchesSearch(
                    _search,
                    [p.title, p.content, p.author.name, p.category],
                  );
                }).toList();

                if (filtered.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyStateView(
                      icon: Icons.forum_outlined,
                      title: _category == 'saved'
                          ? 'No saved posts yet'
                          : 'No posts match',
                      message: _category == 'saved'
                          ? 'Tap the bookmark icon on any post to save it here.'
                          : 'Start a conversation with your colony.',
                      actionLabel: 'Create post',
                      onAction: () => _openComposer(),
                    ),
                  );
                }

                return SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    isMobile ? 16 : 24,
                    0,
                    isMobile ? 16 : 24,
                    112,
                  ),
                  sliver: SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final post = filtered[i];
                      final isAuthor = user?.id == post.authorId;
                      final canDelete =
                          isAuthor || user?.isColonyAdmin == true;
                      final isSaved = savedIds.contains(post.id);

                      return Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 732),
                          child: AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    AppAvatar(
                                      name: post.author.name,
                                      imageUrl: post.author.avatarUrl,
                                      size: 40,
                                      showVerified: post.author.isVerified,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  post.author.name,
                                                  style: theme
                                                      .textTheme.titleSmall,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (post.author.isVerified) ...[
                                                const SizedBox(width: 4),
                                                const VerifiedInlineBadge(
                                                    size: 14),
                                              ],
                                            ],
                                          ),
                                          Text(
                                            '${post.author.apartment != null && post.author.apartment!.isNotEmpty ? "Unit ${post.author.apartment} · " : ""}${formatRelativeTime(post.createdAt)}',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    postCategoryBadge(context, post.category),
                                    if (isAuthor || canDelete)
                                      PopupMenuButton<String>(
                                        icon: Icon(Icons.more_horiz_rounded,
                                            color: c.mutedText),
                                        onSelected: (v) {
                                          if (v == 'edit') {
                                            _openComposer(existing: post);
                                          } else if (v == 'delete') {
                                            _deletePost(post);
                                          }
                                        },
                                        itemBuilder: (_) => [
                                          if (isAuthor)
                                            const PopupMenuItem(
                                              value: 'edit',
                                              child: Text('Edit post'),
                                            ),
                                          if (canDelete)
                                            PopupMenuItem(
                                              value: 'delete',
                                              child: Text(
                                                'Delete post',
                                                style:
                                                    TextStyle(color: c.danger),
                                              ),
                                            ),
                                        ],
                                      ),
                                  ],
                                ),
                                if (post.title != null &&
                                    post.title!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  Text(
                                    post.title!,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Text(
                                  post.content,
                                  style: theme.textTheme.bodyLarge,
                                ),
                                if (post.imageUrl != null &&
                                    post.imageUrl!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      post.imageUrl!,
                                      width: double.infinity,
                                      height: 220,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          const SizedBox.shrink(),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                const Divider(height: 1),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => _toggleLike(post),
                                      icon: Icon(
                                        post.isLikedByMe
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        size: 18,
                                        color: post.isLikedByMe
                                            ? c.danger
                                            : c.mutedText,
                                      ),
                                      label: Text(
                                        '${post.likesCount}',
                                        style: TextStyle(
                                          color: post.isLikedByMe
                                              ? c.danger
                                              : c.secondaryText,
                                        ),
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _openComments(post),
                                      icon: Icon(
                                        Icons.mode_comment_outlined,
                                        size: 18,
                                        color: c.mutedText,
                                      ),
                                      label: Text(
                                        '${post.commentsCount}',
                                        style: TextStyle(
                                            color: c.secondaryText),
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      tooltip: isSaved
                                          ? 'Remove bookmark'
                                          : 'Save post',
                                      onPressed: () => ref
                                          .read(savedPostsProvider.notifier)
                                          .toggle(post.id),
                                      icon: Icon(
                                        isSaved
                                            ? Icons.bookmark_rounded
                                            : Icons.bookmark_border_rounded,
                                        size: 20,
                                        color: isSaved
                                            ? c.primary
                                            : c.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PostComposerSheet extends ConsumerStatefulWidget {
  const _PostComposerSheet({this.existing, required this.onSaved});

  final CommunityPost? existing;
  final VoidCallback onSaved;

  @override
  ConsumerState<_PostComposerSheet> createState() => _PostComposerSheetState();
}

class _PostComposerSheetState extends ConsumerState<_PostComposerSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;
  late final TextEditingController _imageCtrl;
  late String _category;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.existing?.title ?? '');
    _contentCtrl = TextEditingController(text: widget.existing?.content ?? '');
    _imageCtrl = TextEditingController(text: widget.existing?.imageUrl ?? '');
    _category = widget.existing?.category ?? 'general';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _imageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      final api = ref.read(apiClientProvider);
      final payload = {
        if (_titleCtrl.text.trim().isNotEmpty) 'title': _titleCtrl.text.trim(),
        'content': _contentCtrl.text.trim(),
        'category': _category,
        if (_imageCtrl.text.trim().isNotEmpty)
          'imageUrl': _imageCtrl.text.trim(),
      };
      if (widget.existing == null) {
        await api.post<dynamic>(ApiEndpoints.posts, data: payload);
      } else {
        await api.put<dynamic>(
          ApiEndpoints.post(widget.existing!.id),
          data: payload,
        );
      }
      widget.onSaved();
      if (mounted) {
        Navigator.of(context).pop();
        showAppSnack(
          context,
          widget.existing == null ? 'Post published' : 'Post updated',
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
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null ? 'New post' : 'Edit post',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(value: 'general', child: Text('General')),
                  DropdownMenuItem(
                      value: 'announcement', child: Text('Announcement')),
                  DropdownMenuItem(
                      value: 'helpNeeded', child: Text('Help needed')),
                  DropdownMenuItem(
                      value: 'lostFound', child: Text('Lost & Found')),
                  DropdownMenuItem(
                      value: 'recommendation', child: Text('Recommendation')),
                  DropdownMenuItem(value: 'safety', child: Text('Safety')),
                ],
                onChanged: (v) => setState(() => _category = v ?? 'general'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Title (optional)',
                  hintText: 'Short headline',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _contentCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Message',
                  hintText: 'Share an update with your neighbors...',
                ),
                validator: (v) => Validators.required(v, label: 'Message'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _imageCtrl,
                decoration: const InputDecoration(
                  labelText: 'Image URL (optional)',
                  hintText: 'https://...',
                ),
                validator: Validators.optionalUrl,
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: Text(
                  _saving
                      ? 'Saving...'
                      : (widget.existing == null ? 'Publish' : 'Save changes'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommentsSheet extends ConsumerStatefulWidget {
  const _CommentsSheet({
    required this.post,
    required this.onCommentChanged,
  });

  final CommunityPost post;
  final VoidCallback onCommentChanged;

  @override
  ConsumerState<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<_CommentsSheet> {
  final _ctrl = TextEditingController();
  List<PostComment> _comments = const [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await ref
          .read(apiClientProvider)
          .get<dynamic>(ApiEndpoints.postComments(widget.post.id));
      final list = raw is List
          ? raw
              .whereType<Map>()
              .map((e) => PostComment.fromJson(e.cast<String, dynamic>()))
              .toList()
          : const <PostComment>[];
      if (mounted) setState(() => _comments = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref.read(apiClientProvider).post<dynamic>(
        ApiEndpoints.postComments(widget.post.id),
        data: {'content': text},
      );
      _ctrl.clear();
      widget.onCommentChanged();
      await _load();
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _deleteComment(int id) async {
    try {
      await ref.read(apiClientProvider).delete(ApiEndpoints.comment(id));
      widget.onCommentChanged();
      await _load();
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final me = ref.watch(authProvider).user;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                children: [
                  Text('Comments',
                      style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? ErrorRetryView(message: _error!, onRetry: _load)
                      : _comments.isEmpty
                          ? const EmptyStateView(
                              icon: Icons.mode_comment_outlined,
                              title: 'No comments yet',
                              message: 'Be the first neighbor to reply.',
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _comments.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (_, i) {
                                final cm = _comments[i];
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AppAvatar(
                                      name: cm.author.name,
                                      imageUrl: cm.author.avatarUrl,
                                      size: 34,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: c.surfaceMuted,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  cm.author.name,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleSmall,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  formatRelativeTime(
                                                      cm.createdAt),
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall,
                                                ),
                                                const Spacer(),
                                                if (me?.id == cm.authorId)
                                                  InkWell(
                                                    onTap: () =>
                                                        _deleteComment(cm.id),
                                                    child: Icon(
                                                      Icons.delete_outline,
                                                      size: 16,
                                                      color: c.mutedText,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(cm.content),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Write a comment...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded, size: 18),
                    style: IconButton.styleFrom(
                      backgroundColor: c.primary,
                      foregroundColor: c.onPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

