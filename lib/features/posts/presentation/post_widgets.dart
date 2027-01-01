import 'dart:async';

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:anilord/features/game/presentation/game_cosmetics.dart';
import 'package:anilord/features/posts/data/post_images.dart';
import 'package:anilord/features/posts/data/post_providers.dart';
import 'package:anilord/features/posts/data/post_service.dart';
import 'package:anilord/features/posts/domain/post_models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

String postRelativeTime(
  BuildContext context,
  AppLocalizations l10n,
  DateTime? time,
) {
  if (time == null) return '';
  final AppNumbers numbers = appNumbersOf(context);
  final Duration delta = DateTime.now().toUtc().difference(time.toUtc());
  if (delta.inMinutes < 1) return l10n.timeNow;
  if (delta.inMinutes < 60) {
    return numbers.text(l10n.timeMinutesAgo(delta.inMinutes));
  }
  if (delta.inHours < 24) {
    return numbers.text(l10n.timeHoursAgo(delta.inHours));
  }
  return numbers.text(l10n.timeDaysAgo(delta.inDays));
}

String postTypeLabel(AppLocalizations l10n, AdminPostType type) =>
    switch (type) {
      AdminPostType.text => l10n.adminPostTypeText,
      AdminPostType.image => l10n.adminPostTypeImage,
      AdminPostType.poll => l10n.adminPostTypePoll,
    };

/// One Facebook-style admin post card: author identity, content, image, poll,
/// like button and a lazy comments thread.
class PostCard extends ConsumerStatefulWidget {
  const PostCard({
    required this.post,
    this.viewer,
    this.onRequireSignIn,
    this.preview = false,
    this.previewImageDataUrl,
    this.commentsBlocked = false,
    this.isAdminViewer = false,
    this.onChanged,
    super.key,
  });

  final AdminPost post;
  final AppUser? viewer;
  final VoidCallback? onRequireSignIn;
  final bool preview;
  final String? previewImageDataUrl;
  final bool commentsBlocked;
  final bool isAdminViewer;
  final VoidCallback? onChanged;

  @override
  ConsumerState<PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<PostCard> {
  Future<String?>? _mediaFuture;
  LikeState? _like;
  PollResults? _poll;
  bool _likeBusy = false;
  bool _pollBusy = false;
  bool _commentsOpen = false;
  int _commentCount = 0;

  PostService get _service => ref.read(postServiceProvider);

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(covariant PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.id != widget.post.id) {
      _mediaFuture = null;
      _like = null;
      _poll = null;
      _commentsOpen = false;
      _commentCount = 0;
      _prepare();
    }
  }

  void _prepare() {
    final AdminPost post = widget.post;
    if (widget.preview) return;
    if (post.type == AdminPostType.image) {
      _mediaFuture = _service.loadMedia(post.id);
    }
    unawaited(_loadLike());
    unawaited(_loadCommentCount());
    if (post.type == AdminPostType.poll) unawaited(_loadPoll());
  }

  Future<void> _loadLike() async {
    try {
      final LikeState state = await _service.loadLikeState(
        widget.post.id,
        widget.viewer?.id,
      );
      if (mounted) setState(() => _like = state);
    } on Object {
      // A missing count shows as zero; the next refresh retries.
    }
  }

  Future<void> _loadCommentCount() async {
    try {
      final int count = await _service.countComments(widget.post.id);
      if (mounted) setState(() => _commentCount = count);
    } on Object {
      // Keep the previous count.
    }
  }

  Future<void> _loadPoll() async {
    try {
      final PollResults results = await _service.loadPollResults(
        postId: widget.post.id,
        optionCount: widget.post.pollOptions.length,
        viewerUid: widget.viewer?.id,
      );
      if (mounted) setState(() => _poll = results);
    } on Object {
      // The options stay visible and retry when tapped.
    }
  }

  Future<void> _toggleLike() async {
    final AppUser? viewer = widget.viewer;
    if (viewer == null) {
      widget.onRequireSignIn?.call();
      return;
    }
    if (_likeBusy) return;
    final LikeState current = _like ?? const LikeState(count: 0, liked: false);
    final bool nextLiked = !current.liked;
    setState(() {
      _likeBusy = true;
      _like = LikeState(
        count: (current.count + (nextLiked ? 1 : -1)).clamp(0, 1 << 30),
        liked: nextLiked,
      );
    });
    try {
      final int count = await _service.toggleLike(
        postId: widget.post.id,
        uid: viewer.id,
        currentlyLiked: current.liked,
      );
      if (!mounted) return;
      setState(() => _like = LikeState(count: count, liked: nextLiked));
      widget.onChanged?.call();
    } on Object {
      if (!mounted) return;
      setState(() => _like = current);
      AppToast.error(context, const ToastMessage(ToastKey.actionFailed));
    } finally {
      if (mounted) setState(() => _likeBusy = false);
    }
  }

  Future<void> _vote(int index) async {
    final AppUser? viewer = widget.viewer;
    if (viewer == null) {
      widget.onRequireSignIn?.call();
      return;
    }
    final PollResults? results = _poll;
    if (_pollBusy ||
        results?.myVote != null ||
        widget.post.isPollEndedAt(DateTime.now().toUtc())) {
      return;
    }
    setState(() => _pollBusy = true);
    try {
      await _service.castVote(
        postId: widget.post.id,
        uid: viewer.id,
        optionIndex: index,
      );
      await _loadPoll();
    } on Object {
      if (mounted) {
        AppToast.error(context, const ToastMessage(ToastKey.actionFailed));
        await _loadPoll();
      }
    } finally {
      if (mounted) setState(() => _pollBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool dark = theme.brightness == Brightness.dark;
    final AdminPost post = widget.post;
    final LikeState like = _like ?? const LikeState(count: 0, liked: false);
    final String time = widget.preview
        ? l10n.timeNow
        : postRelativeTime(context, l10n, post.createdAt);
    final Color cardColor = dark
        ? scheme.surfaceContainerHigh
        : scheme.surfaceContainerLow;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: AppRadii.largeShape,
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.16),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                InkWell(
                  borderRadius: AppRadii.pillShape,
                  onTap: widget.preview || post.authorUid.isEmpty
                      ? null
                      : () => context.push('/u/${post.authorUid}'),
                  child: AdminAvatar(
                    avatarUrl: post.authorAvatar.isEmpty
                        ? null
                        : post.authorAvatar,
                    displayName: post.authorDisplayName.isNotEmpty
                        ? post.authorDisplayName
                        : post.authorUsername,
                    isAdmin: true,
                    size: 44,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: InkWell(
                              borderRadius: AppRadii.pillShape,
                              onTap: widget.preview || post.authorUid.isEmpty
                                  ? null
                                  : () => context.push(
                                      '/u/${post.authorUid}',
                                    ),
                              child: AdminUsername(
                                username: post.authorUsername,
                                isAdmin: true,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ),
                          if (post.pinned) ...<Widget>[
                            const SizedBox(width: AppSpacing.xs),
                            _PostPill(
                              icon: AppIcons.bookmarkSimple,
                              label: l10n.postPinned,
                            ),
                          ],
                        ],
                      ),
                      if (post.authorDisplayName.isNotEmpty)
                        Text(
                          post.authorDisplayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      if (time.isNotEmpty)
                        Text(
                          time,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (post.text.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text(
                post.text.trim(),
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
              ),
            ],
            if (post.type == AdminPostType.image) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              _buildImage(context, scheme),
            ],
            if (post.type == AdminPostType.poll) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              _buildPoll(context, l10n, theme, scheme),
            ],
            if (!widget.preview) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Divider(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.16),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  _ActionButton(
                    icon: AppIcons.fire,
                    activeIcon: AppIcons.fireFill,
                    active: like.liked,
                    label: '${l10n.postLike} · ${appNumbersOf(context).count(like.count)}',
                    onTap: _toggleLike,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _ActionButton(
                    icon: AppIcons.envelopeSimple,
                    label:
                        '${l10n.postComments} · ${appNumbersOf(context).count(_commentCount)}',
                    onTap: () {
                      setState(() => _commentsOpen = !_commentsOpen);
                    },
                  ),
                ],
              ),
              if (_commentsOpen) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                PostCommentsPanel(
                  postId: post.id,
                  viewer: widget.viewer,
                  isAdminViewer: widget.isAdminViewer,
                  commentsBlocked: widget.commentsBlocked,
                  onRequireSignIn: widget.onRequireSignIn,
                  onCountChanged: (int delta) {
                    if (!mounted) return;
                    setState(() {
                      _commentCount = (_commentCount + delta).clamp(0, 1 << 30);
                    });
                    widget.onChanged?.call();
                  },
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildImage(BuildContext context, ColorScheme scheme) {
    final String? previewData = widget.previewImageDataUrl;
    if (widget.preview && previewData == null) {
      return AspectRatio(
        aspectRatio: 4 / 3,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: AppRadii.mediumShape,
          ),
          child: Center(
            child: Icon(
              AppIcons.image,
              size: 34,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
          ),
        ),
      );
    }
    if (widget.preview) return _imageBytes(context, scheme, previewData);
    return FutureBuilder<String?>(
      future: _mediaFuture,
      builder: (BuildContext context, AsyncSnapshot<String?> snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return AspectRatio(
            aspectRatio: 4 / 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: AppRadii.mediumShape,
              ),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: scheme.primary,
                  ),
                ),
              ),
            ),
          );
        }
        return _imageBytes(context, scheme, snap.data);
      },
    );
  }

  Widget _imageBytes(
    BuildContext context,
    ColorScheme scheme,
    String? dataUrl,
  ) {
    final Uint8List? bytes = postBytesFromDataUrl(dataUrl);
    if (bytes == null) {
      return AspectRatio(
        aspectRatio: 4 / 3,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: AppRadii.mediumShape,
          ),
          child: Center(
            child: Icon(
              AppIcons.image,
              size: 34,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
          ),
        ),
      );
    }
    return ClipRRect(
      borderRadius: AppRadii.mediumShape,
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          gaplessPlayback: true,
          errorBuilder:
              (
                BuildContext context,
                Object error,
                StackTrace? stackTrace,
              ) => DecoratedBox(
                decoration: BoxDecoration(color: scheme.surfaceContainerHighest),
                child: Center(
                  child: Icon(
                    AppIcons.image,
                    size: 34,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
                  ),
                ),
              ),
        ),
      ),
    );
  }

  Widget _buildPoll(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    final AdminPost post = widget.post;
    final PollResults? results = widget.preview ? null : _poll;
    final bool ended = post.isPollEndedAt(DateTime.now().toUtc());
    final bool showResults =
        results != null &&
        (results.myVote != null || ended || widget.preview);
    final AppNumbers numbers = appNumbersOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < post.pollOptions.length; i++)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
            child: _PollOption(
              label: post.pollOptions[i],
              index: i,
              results: showResults ? results : null,
              selected: results?.myVote == i,
              enabled:
                  !widget.preview &&
                  !_pollBusy &&
                  !ended &&
                  results?.myVote == null,
              numbers: numbers,
              onTap: () => _vote(i),
            ),
          ),
        Row(
          children: <Widget>[
            if (ended)
              Text(
                l10n.postPollEnded,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            else if (results != null && results.myVote == null && !widget.preview)
              Text(
                l10n.postPollHint,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            const Spacer(),
            if (results != null && (showResults || widget.preview))
              Text(
                numbers.text(l10n.postPollVotes(results.total)),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PollOption extends StatelessWidget {
  const _PollOption({
    required this.label,
    required this.index,
    required this.results,
    required this.selected,
    required this.enabled,
    required this.numbers,
    required this.onTap,
  });

  final String label;
  final int index;
  final PollResults? results;
  final bool selected;
  final bool enabled;
  final AppNumbers numbers;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final PollResults? data = results;
    final bool showBars = data != null;
    final double share = data?.share(index) ?? 0;
    final int percent = (share * 100).round();
    final Widget content = Stack(
      children: <Widget>[
        if (showBars)
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: share.clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: selected
                      ? scheme.primary.withValues(alpha: 0.22)
                      : scheme.primary.withValues(alpha: 0.10),
                  borderRadius: AppRadii.mediumShape,
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: <Widget>[
              if (selected)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: Icon(
                    AppIcons.checkCircleFill,
                    size: 16,
                    color: scheme.primary,
                  ),
                ),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (showBars)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
                  child: Text(
                    '${numbers.integer(percent)}%',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.mediumShape,
        side: BorderSide(
          color: selected
              ? scheme.primary.withValues(alpha: 0.65)
              : scheme.outlineVariant.withValues(alpha: 0.25),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: content,
      ),
    );
  }
}

class _PostPill extends StatelessWidget {
  const _PostPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.12),
        borderRadius: AppRadii.pillShape,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 12, color: scheme.primary),
            const SizedBox(width: 3),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.activeIcon,
    this.active = false,
  });

  final IconData icon;
  final IconData? activeIcon;
  final bool active;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color color = active ? scheme.primary : scheme.onSurfaceVariant;
    return Expanded(
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: AppRadii.pillShape,
        child: InkWell(
          borderRadius: AppRadii.pillShape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                AnimatedSwitcher(
                  duration: AppDurations.fast,
                  transitionBuilder:
                      (Widget child, Animation<double> animation) =>
                          ScaleTransition(
                            scale: Tween<double>(begin: 0.8, end: 1).animate(
                              CurvedAnimation(
                                parent: animation,
                                curve: AppCurves.standard,
                              ),
                            ),
                            child: child,
                          ),
                  child: Icon(
                    active ? (activeIcon ?? icon) : icon,
                    key: ValueKey<bool>(active),
                    size: 18,
                    color: color,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: color,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The lazy comments thread: first page of 20 from cache or network, load
/// more on demand, a 300 character composer and delete for the owner or an
/// admin. No Firestore listener stays open here.
class PostCommentsPanel extends ConsumerStatefulWidget {
  const PostCommentsPanel({
    required this.postId,
    required this.viewer,
    required this.isAdminViewer,
    required this.commentsBlocked,
    required this.onRequireSignIn,
    required this.onCountChanged,
    super.key,
  });

  final String postId;
  final AppUser? viewer;
  final bool isAdminViewer;
  final bool commentsBlocked;
  final VoidCallback? onRequireSignIn;
  final ValueChanged<int> onCountChanged;

  @override
  ConsumerState<PostCommentsPanel> createState() => _PostCommentsPanelState();
}

class _PostCommentsPanelState extends ConsumerState<PostCommentsPanel> {
  final TextEditingController _controller = TextEditingController();
  List<PostComment> _comments = <PostComment>[];
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _hasMore = false;
  bool _fromCache = false;
  bool _loading = true;
  bool _loadFailed = false;
  bool _loadingMore = false;
  bool _sending = false;
  bool _onCooldown = false;
  Timer? _cooldownTimer;
  String? _deletingId;

  PostService get _service => ref.read(postServiceProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_load(force: false));
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load({required bool force}) async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadFailed = false;
      });
    }
    try {
      final CommentsPage page = await _service.loadComments(
        widget.postId,
        forceRefresh: force,
      );
      if (!mounted) return;
      setState(() {
        _comments = page.comments;
        _cursor = page.cursor;
        _hasMore = page.hasMore;
        _fromCache = page.fromCache;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      if (_cursor == null && _fromCache) {
        final CommentsPage fresh = await _service.loadComments(
          widget.postId,
          forceRefresh: true,
        );
        if (!mounted) return;
        setState(() {
          _comments = fresh.comments;
          _cursor = fresh.cursor;
          _hasMore = fresh.hasMore;
          _fromCache = fresh.fromCache;
        });
      } else {
        final CommentsPage page = await _service.loadComments(
          widget.postId,
          cursor: _cursor,
        );
        if (!mounted) return;
        final Set<String> known = <String>{
          for (final PostComment comment in _comments) comment.id,
        };
        setState(() {
          for (final PostComment comment in page.comments) {
            if (known.add(comment.id)) _comments.add(comment);
          }
          _cursor = page.cursor;
          _hasMore = page.hasMore;
        });
      }
    } on Object {
      if (mounted) {
        AppToast.error(context, const ToastMessage(ToastKey.actionFailed));
      }
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _send() async {
    final AppUser? viewer = widget.viewer;
    if (viewer == null) {
      widget.onRequireSignIn?.call();
      return;
    }
    final String text = _controller.text.trim();
    if (text.isEmpty || _sending || _onCooldown) return;
    setState(() => _sending = true);
    try {
      await _service.addComment(
        actor: viewer,
        postId: widget.postId,
        text: text,
      );
      if (!mounted) return;
      _controller.clear();
      widget.onCountChanged(1);
      _startCooldown();
      await _load(force: true);
    } on CommentRejectedException catch (error) {
      if (!mounted) return;
      if (widget.commentsBlocked ||
          (error.code == 'permission-denied' && widget.commentsBlocked)) {
        AppToast.error(
          context,
          const ToastMessage(ToastKey.postCommentBlocked),
        );
      } else {
        AppToast.warning(
          context,
          const ToastMessage(ToastKey.postCommentTooFast),
        );
      }
    } on Object {
      if (mounted) {
        AppToast.error(context, const ToastMessage(ToastKey.actionFailed));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    if (mounted) setState(() => _onCooldown = true);
    _cooldownTimer = Timer(const Duration(seconds: 30), () {
      if (mounted) setState(() => _onCooldown = false);
    });
  }

  Future<void> _delete(PostComment comment) async {
    final AppUser? viewer = widget.viewer;
    if (viewer == null) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool? confirmed = await AppSheets.dialog<bool>(
      context,
      title: l10n.commentDeleteTitle,
      message: l10n.commentDeleteBody,
      secondaryLabel: l10n.cancel,
      secondaryValue: false,
      primaryLabel: l10n.deleteAction,
      primaryValue: true,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deletingId = comment.id);
    try {
      await _service.deleteComment(
        actor: viewer,
        postId: widget.postId,
        comment: comment,
        asAdmin: widget.isAdminViewer,
      );
      if (!mounted) return;
      setState(() {
        _comments = <PostComment>[
          for (final PostComment item in _comments)
            if (item.id != comment.id) item,
        ];
      });
      widget.onCountChanged(-1);
    } on Object {
      if (mounted) {
        AppToast.error(context, const ToastMessage(ToastKey.actionFailed));
      }
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppUser? viewer = widget.viewer;
    final bool canWrite = viewer != null && !widget.commentsBlocked;
    if (_loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: scheme.primary,
            ),
          ),
        ),
      );
    }
    if (_loadFailed) {
      return Row(
        children: <Widget>[
          Expanded(
            child: Text(
              l10n.errorLoad,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          TextButton(
            onPressed: () => unawaited(_load(force: true)),
            child: Text(l10n.retry),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_comments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Text(
              l10n.postCommentsEmpty,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final PostComment comment in _comments)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.sm),
              child: _CommentRow(
                comment: comment,
                canDelete:
                    viewer != null &&
                    (widget.isAdminViewer || comment.uid == viewer.id),
                deleting: _deletingId == comment.id,
                onDelete: () => unawaited(_delete(comment)),
              ),
            ),
        if (_hasMore)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: _loadingMore ? null : () => unawaited(_loadMore()),
              child: Text(_loadingMore ? l10n.loadingLabel : l10n.postShowMore),
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        if (viewer == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              label: l10n.signInAction,
              icon: AppIcons.user,
              compact: true,
              variant: AppButtonVariant.secondary,
              onPressed: widget.onRequireSignIn,
            ),
          )
        else if (widget.commentsBlocked)
          Text(
            l10n.postCommentBlocked,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _controller,
                  enabled: canWrite && !_sending && !_onCooldown,
                  maxLength: kPostCommentMaxLength,
                  maxLines: 3,
                  minLines: 1,
                  inputFormatters: <TextInputFormatter>[
                    LengthLimitingTextInputFormatter(kPostCommentMaxLength),
                  ],
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: l10n.postCommentHint,
                    counterText: '',
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                tooltip: l10n.postCommentSend,
                onPressed:
                    _sending ||
                        _onCooldown ||
                        _controller.text.trim().isEmpty
                    ? null
                    : () => unawaited(_send()),
                icon: _sending
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: scheme.primary,
                        ),
                      )
                    : const Icon(AppIcons.arrowRight),
              ),
            ],
          ),
      ],
    );
  }
}

class _CommentRow extends StatelessWidget {
  const _CommentRow({
    required this.comment,
    required this.canDelete,
    required this.deleting,
    required this.onDelete,
  });

  final PostComment comment;
  final bool canDelete;
  final bool deleting;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String time = postRelativeTime(context, l10n, comment.createdAt);
    return Opacity(
      opacity: deleting ? 0.4 : 1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          InkWell(
            borderRadius: AppRadii.pillShape,
            onTap: comment.uid.isEmpty
                ? null
                : () => context.push('/u/${comment.uid}'),
            child: AdminAvatar(
              avatarUrl: comment.avatar.isEmpty ? null : comment.avatar,
              displayName: comment.displayName.isNotEmpty
                  ? comment.displayName
                  : comment.username,
              isAdmin: false,
              size: 32,
              avatarFrame: comment.avatarFrame,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: CosmeticCommentBubble(
              stickerId: comment.commentSticker,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        if (kShopItemsById[comment.title]?.kind ==
                            ShopKind.title)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              end: AppSpacing.xs,
                            ),
                            child: CosmeticTitleBadge(
                              item: kShopItemsById[comment.title]!,
                              ar: l10n.localeName == 'ar',
                            ),
                          ),
                        Flexible(
                          child: InkWell(
                            borderRadius: AppRadii.pillShape,
                            onTap: comment.uid.isEmpty
                                ? null
                                : () => context.push('/u/${comment.uid}'),
                            child: Text(
                              comment.displayName.isNotEmpty
                                  ? comment.displayName
                                  : '@${comment.username}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: cosmeticNameColor(comment.nameColor),
                              ),
                            ),
                          ),
                        ),
                        if (time.isNotEmpty) ...<Widget>[
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            time,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (canDelete)
                          InkWell(
                            borderRadius: AppRadii.pillShape,
                            onTap: deleting ? null : onDelete,
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                AppIcons.trash,
                                size: 14,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      comment.text,
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The «الإعلانات» section under the library on the admin's public page.
class AdminPostsSection extends ConsumerStatefulWidget {
  const AdminPostsSection({required this.authorUid, super.key});

  final String authorUid;

  @override
  ConsumerState<AdminPostsSection> createState() => _AdminPostsSectionState();
}

class _AdminPostsSectionState extends ConsumerState<AdminPostsSection> {
  List<AdminPost> _posts = <AdminPost>[];
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _hasMore = false;
  bool _fromCache = false;
  bool _loading = true;
  bool _failed = false;
  bool _loadingMore = false;

  PostService get _service => ref.read(postServiceProvider);
  String get _scope => 'author.${widget.authorUid}';

  @override
  void initState() {
    super.initState();
    unawaited(_load(force: false));
  }

  Future<void> _load({required bool force}) async {
    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final PostPage page = await _service.loadPosts(
        scopeKey: _scope,
        authorUid: widget.authorUid,
        forceRefresh: force,
      );
      if (!mounted) return;
      setState(() {
        _posts = page.posts;
        _cursor = page.cursor;
        _hasMore = page.hasMore;
        _fromCache = page.fromCache;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      if (_cursor == null && _fromCache) {
        final PostPage fresh = await _service.loadPosts(
          scopeKey: _scope,
          authorUid: widget.authorUid,
          forceRefresh: true,
        );
        if (!mounted) return;
        setState(() {
          _posts = fresh.posts;
          _cursor = fresh.cursor;
          _hasMore = fresh.hasMore;
          _fromCache = fresh.fromCache;
        });
      } else {
        final PostPage page = await _service.loadPosts(
          scopeKey: _scope,
          authorUid: widget.authorUid,
          cursor: _cursor,
        );
        if (!mounted) return;
        final Set<String> known = <String>{
          for (final AdminPost post in _posts) post.id,
        };
        setState(() {
          for (final AdminPost post in page.posts) {
            if (known.add(post.id)) _posts.add(post);
          }
          _cursor = page.cursor;
          _hasMore = page.hasMore;
        });
      }
    } on Object {
      if (mounted) {
        AppToast.error(context, const ToastMessage(ToastKey.actionFailed));
      }
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppUser user =
        ref.watch(authControllerProvider).asData?.value ??
        const AppUser.guest();
    final AppUser? viewer = user.isGuest ? null : user;
    final bool isAdminViewer =
        ref.watch(isAdminProvider).asData?.value ?? false;
    final ModerationState? moderation =
        ref.watch(moderationSelfProvider).asData?.value;
    final bool blocked =
        moderation?.isCommentsBlockedAt(DateTime.now().toUtc()) ?? false;
    void requireSignIn() {
      context.push(AppRoutes.signIn);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            ),
          )
        else if (_failed)
          AppErrorState(
            icon: AppIcons.warningCircle,
            message: l10n.errorLoad,
            retryLabel: l10n.retry,
            onRetry: () => unawaited(_load(force: true)),
          )
        else if (_posts.isEmpty)
          AppEmptyState(
            icon: AppIcons.envelopeSimple,
            message: l10n.postsEmpty,
          )
        else ...<Widget>[
          for (final AdminPost post in _posts)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.sm),
              child: PostCard(
                key: ValueKey<String>(post.id),
                post: post,
                viewer: viewer,
                onRequireSignIn: requireSignIn,
                commentsBlocked: blocked,
                isAdminViewer: isAdminViewer,
              ),
            ),
          if (_hasMore)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
              child: Center(
                child: AppButton(
                  label: _loadingMore ? l10n.loadingLabel : l10n.postShowMore,
                  variant: AppButtonVariant.secondary,
                  compact: true,
                  onPressed: _loadingMore
                      ? null
                      : () => unawaited(_loadMore()),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
