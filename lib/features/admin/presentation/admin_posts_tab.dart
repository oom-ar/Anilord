import 'dart:async';
import 'dart:typed_data';

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/posts/data/post_images.dart';
import 'package:anilord/features/posts/data/post_providers.dart';
import 'package:anilord/features/posts/data/post_service.dart';
import 'package:anilord/features/posts/domain/post_models.dart';
import 'package:anilord/features/posts/presentation/post_widgets.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

AppUser? _adminActor(WidgetRef ref) {
  final AppUser? user = ref.read(authControllerProvider).asData?.value;
  if (user == null || user.isGuest) return null;
  return user;
}

void _showError(BuildContext context) {
  AppToast.error(context, const ToastMessage(ToastKey.actionFailed));
}

/// The admin «المنشورات» tab: create, preview, edit, delete, pin, poll results
/// and comment management. All admins see every post; only the author sees
/// edit, pin and delete for their own posts. Rules enforce the same limit.
class AdminPostsTab extends ConsumerStatefulWidget {
  const AdminPostsTab({super.key});

  @override
  ConsumerState<AdminPostsTab> createState() => _AdminPostsTabState();
}

class _AdminPostsTabState extends ConsumerState<AdminPostsTab> {
  static const String _scope = 'adminAll';
  List<AdminPost> _posts = <AdminPost>[];
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _hasMore = false;
  bool _fromCache = false;
  bool _loading = true;
  bool _failed = false;
  bool _loadingMore = false;

  PostService get _service => ref.read(postServiceProvider);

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

  Future<void> _refresh() => _load(force: true);

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      if (_cursor == null && _fromCache) {
        await _load(force: true);
      } else {
        final PostPage page = await _service.loadPosts(
          scopeKey: _scope,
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
      if (mounted) _showError(context);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _openEditor(AdminPost? post) async {
    String? imageDataUrl;
    if (post != null && post.type == AdminPostType.image) {
      imageDataUrl = await _service.loadMedia(post.id);
      if (!mounted) return;
    }
    if (!mounted) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool? saved = await AppSheets.show<bool>(
      context,
      title: post == null ? l10n.adminPostsCreate : l10n.adminPostsEdit,
      body: PostEditorSheet(
        post: post,
        initialImageDataUrl: imageDataUrl,
      ),
    );
    if (saved == true && mounted) {
      await _load(force: true);
    }
  }

  Future<void> _openModeration(AdminPost post, bool hide) async {
    final AppUser? actor = _adminActor(ref);
    if (actor == null) return;
    try {
      await _service.setPinned(
        actor: actor,
        post: post.copyWith(pinned: !post.pinned),
        pinned: hide,
      );
      await _load(force: true);
    } on Object {
      if (mounted) _showError(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppUser? actor = ref
        .watch(authControllerProvider)
        .asData
        ?.value;
    final AppUser? signedIn = actor == null || actor.isGuest ? null : actor;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.adminTabPosts,
                  style: Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              AppButton(
                label: l10n.adminPostsCreate,
                icon: AppIcons.plus,
                compact: true,
                onPressed: () => unawaited(_openEditor(null)),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                )
              : _failed
              ? Center(
                  child: AppErrorState(
                    icon: AppIcons.warningCircle,
                    message: l10n.errorLoad,
                    retryLabel: l10n.retry,
                    onRetry: () => unawaited(_load(force: true)),
                  ),
                )
              : _posts.isEmpty
              ? Center(
                  child: AppEmptyState(
                    icon: AppIcons.fileText,
                    message: l10n.adminPostsEmpty,
                    actionLabel: l10n.adminPostsCreate,
                    onAction: () => unawaited(_openEditor(null)),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.md,
                      AppSpacing.xs,
                      AppSpacing.md,
                      AppSpacing.xxl,
                    ),
                    children: <Widget>[
                      for (final AdminPost post in _posts)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            bottom: AppSpacing.sm,
                          ),
                          child: _AdminPostCard(
                            key: ValueKey<String>('admin-${post.id}'),
                            post: post,
                            actor: signedIn,
                            onRefresh: () => unawaited(_load(force: true)),
                            onEdit: () => unawaited(_openEditor(post)),
                            onPinToggle: () => unawaited(
                              _openModeration(post, !post.pinned),
                            ),
                          ),
                        ),
                      if (_hasMore)
                        Center(
                          child: AppButton(
                            label: _loadingMore
                                ? l10n.loadingLabel
                                : l10n.postShowMore,
                            variant: AppButtonVariant.secondary,
                            compact: true,
                            onPressed: _loadingMore
                                ? null
                                : () => unawaited(_loadMore()),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _AdminPostCard extends ConsumerStatefulWidget {
  const _AdminPostCard({
    required this.post,
    required this.actor,
    required this.onRefresh,
    required this.onEdit,
    required this.onPinToggle,
    super.key,
  });

  final AdminPost post;
  final AppUser? actor;
  final VoidCallback onRefresh;
  final VoidCallback onEdit;
  final VoidCallback onPinToggle;

  @override
  ConsumerState<_AdminPostCard> createState() => _AdminPostCardState();
}

class _AdminPostCardState extends ConsumerState<_AdminPostCard> {
  bool _busy = false;
  bool _showResults = false;
  bool _showComments = false;
  Future<PollResults>? _pollFuture;
  Future<String?>? _mediaFuture;

  PostService get _service => ref.read(postServiceProvider);

  @override
  void initState() {
    super.initState();
    if (widget.post.type == AdminPostType.image) {
      _mediaFuture = _service.loadMedia(widget.post.id);
    }
  }

  bool get _isMine =>
      widget.actor != null && widget.actor!.id == widget.post.authorUid;

  Future<void> _delete() async {
    final AppUser? actor = widget.actor;
    if (actor == null || !_isMine || _busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool? confirmed = await AppSheets.dialog<bool>(
      context,
      title: l10n.postDeleteTitle,
      message: l10n.postDeleteBody,
      secondaryLabel: l10n.cancel,
      secondaryValue: false,
      primaryLabel: l10n.deleteAction,
      primaryValue: true,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.deletePost(actor: actor, post: widget.post);
      if (mounted) widget.onRefresh();
    } on Object {
      if (mounted) _showError(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggleResults() {
    final bool next = !_showResults;
    setState(() {
      _showResults = next;
      if (next) {
        _pollFuture = _service.loadPollResults(
          postId: widget.post.id,
          optionCount: widget.post.pollOptions.length,
          viewerUid: widget.actor?.id,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool dark = theme.brightness == Brightness.dark;
    final AdminPost post = widget.post;
    final String time = postRelativeTime(context, l10n, post.createdAt);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow,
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
                AdminAvatar(
                  avatarUrl: post.authorAvatar.isEmpty
                      ? null
                      : post.authorAvatar,
                  displayName: post.authorDisplayName.isNotEmpty
                      ? post.authorDisplayName
                      : post.authorUsername,
                  isAdmin: true,
                  size: 40,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      AdminUsername(
                        username: post.authorUsername,
                        isAdmin: true,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (post.authorDisplayName.isNotEmpty || time.isNotEmpty)
                        Text(
                          post.authorDisplayName.isNotEmpty && time.isNotEmpty
                              ? '${post.authorDisplayName} · $time'
                              : (post.authorDisplayName.isNotEmpty
                                    ? post.authorDisplayName
                                    : time),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                _AdminPill(label: postTypeLabel(l10n, post.type)),
                if (post.pinned) _AdminPill(label: l10n.adminPostPinned),
                if (post.notifyUsers)
                  _AdminPill(label: l10n.adminNotifyPill),
                if (!_isMine) _AdminPill(label: l10n.adminPostOtherAdmin),
              ],
            ),
            if (post.text.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text(
                post.text.trim(),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
              ),
            ],
            if (post.type == AdminPostType.image) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              FutureBuilder<String?>(
                future: _mediaFuture,
                builder: (BuildContext context, AsyncSnapshot<String?> snap) {
                  final Uint8List? bytes = postBytesFromDataUrl(snap.data);
                  if (bytes == null) {
                    return Row(
                      children: <Widget>[
                        Icon(
                          AppIcons.image,
                          size: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          l10n.adminPostTypeImage,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    );
                  }
                  return ClipRRect(
                    borderRadius: AppRadii.mediumShape,
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.memory(bytes, fit: BoxFit.cover),
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                if (_isMine)
                  AppButton(
                    label: post.pinned
                        ? l10n.adminPostUnpin
                        : l10n.adminPostPin,
                    icon: AppIcons.bookmarkSimple,
                    compact: true,
                    variant: AppButtonVariant.secondary,
                    onPressed: _busy ? null : widget.onPinToggle,
                  ),
                if (_isMine)
                  AppButton(
                    label: l10n.adminPostsEdit,
                    icon: AppIcons.pencilSimple,
                    compact: true,
                    variant: AppButtonVariant.secondary,
                    onPressed: _busy ? null : widget.onEdit,
                  ),
                if (_isMine)
                  AppButton(
                    label: l10n.adminPostDelete,
                    icon: AppIcons.trash,
                    compact: true,
                    variant: AppButtonVariant.destructive,
                    onPressed: _busy ? null : () => unawaited(_delete()),
                  ),
                if (post.type == AdminPostType.poll)
                  AppButton(
                    label: l10n.adminPostPollResults,
                    icon: AppIcons.chartBar,
                    compact: true,
                    variant: AppButtonVariant.secondary,
                    onPressed: _toggleResults,
                  ),
                AppButton(
                  label: l10n.adminPostCommentsManage,
                  icon: AppIcons.envelopeSimple,
                  compact: true,
                  variant: AppButtonVariant.secondary,
                  onPressed: () {
                    setState(() => _showComments = !_showComments);
                  },
                ),
              ],
            ),
            if (_showResults && post.type == AdminPostType.poll) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Divider(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.16),
              ),
              const SizedBox(height: AppSpacing.sm),
              FutureBuilder<PollResults>(
                future: _pollFuture,
                builder:
                    (
                      BuildContext context,
                      AsyncSnapshot<PollResults> snap,
                    ) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(AppSpacing.sm),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        );
                      }
                      if (snap.hasError || snap.data == null) {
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
                              onPressed: _toggleResults,
                              child: Text(l10n.retry),
                            ),
                          ],
                        );
                      }
                      final PollResults results = snap.data!;
                      final AppNumbers numbers = appNumbersOf(context);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          for (
                            int i = 0;
                            i < post.pollOptions.length;
                            i++
                          )
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                bottom: AppSpacing.xs,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      if (results.myVote == i)
                                        Padding(
                                          padding:
                                              const EdgeInsetsDirectional.only(
                                                end: 4,
                                              ),
                                          child: Icon(
                                            AppIcons.checkCircleFill,
                                            size: 14,
                                            color: scheme.primary,
                                          ),
                                        ),
                                      Expanded(
                                        child: Text(
                                          post.pollOptions[i],
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        '${numbers.count(i < results.counts.length ? results.counts[i] : 0)} · ${numbers.integer((results.share(i) * 100).round())}%',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  ClipRRect(
                                    borderRadius: AppRadii.pillShape,
                                    child: LinearProgressIndicator(
                                      value: results.share(i).clamp(0.0, 1.0),
                                      minHeight: 6,
                                      color: scheme.primary,
                                      backgroundColor:
                                          scheme.surfaceContainerHighest,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Row(
                            children: <Widget>[
                              if (post.isPollEndedAt(DateTime.now().toUtc()))
                                Text(
                                  l10n.postPollEnded,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              const Spacer(),
                              Text(
                                numbers.text(
                                  l10n.postPollVotes(results.total),
                                ),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
              ),
            ],
            if (_showComments) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Divider(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.16),
              ),
              const SizedBox(height: AppSpacing.sm),
              PostCommentsPanel(
                postId: post.id,
                viewer: widget.actor,
                isAdminViewer: true,
                commentsBlocked: false,
                onRequireSignIn: () {},
                onCountChanged: (_) {},
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AdminPill extends StatelessWidget {
  const _AdminPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: AppRadii.pillShape,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 4,
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// The post editor sheet with a live preview before publishing. Used for both
/// creating and editing; the service writes the audit row in the same batch.
class PostEditorSheet extends ConsumerStatefulWidget {
  const PostEditorSheet({
    this.post,
    this.initialImageDataUrl,
    super.key,
  });

  final AdminPost? post;
  final String? initialImageDataUrl;

  @override
  ConsumerState<PostEditorSheet> createState() => _PostEditorSheetState();
}

class _PostEditorSheetState extends ConsumerState<PostEditorSheet> {
  late AdminPostType _type;
  late final TextEditingController _text;
  final List<TextEditingController> _options = <TextEditingController>[];
  int? _durationDays;
  String? _imageDataUrl;
  bool _imageChanged = false;
  bool _removeImage = false;
  bool _notifyUsers = false;
  bool _saving = false;
  bool _preview = false;

  bool get _isEdit => widget.post != null;

  @override
  void initState() {
    super.initState();
    final AdminPost? post = widget.post;
    _type = post?.type ?? AdminPostType.text;
    _text = TextEditingController(text: post?.text ?? '');
    _notifyUsers = post?.notifyUsers ?? false;
    _imageDataUrl = widget.initialImageDataUrl;
    if (_type == AdminPostType.poll && (post?.pollOptions.length ?? 0) >= 2) {
      for (final String option in post!.pollOptions.take(4)) {
        _options.add(TextEditingController(text: option));
      }
    } else {
      _options.add(TextEditingController());
      _options.add(TextEditingController());
    }
    if (post != null && post.pollEndsAt != null) {
      final Duration left = post.pollEndsAt!.toUtc().difference(
        DateTime.now().toUtc(),
      );
      if (left > Duration.zero) {
        final int days = left.inDays.clamp(1, 7);
        if (days == 1 || days == 3 || days == 7) _durationDays = days;
      }
    }
  }

  @override
  void dispose() {
    _text.dispose();
    for (final TextEditingController option in _options) {
      option.dispose();
    }
    super.dispose();
  }

  void _setType(AdminPostType type) {
    setState(() {
      _type = type;
      if (type == AdminPostType.poll && _options.length < 2) {
        while (_options.length < 2) {
          _options.add(TextEditingController());
        }
      }
    });
  }

  Future<void> _pickImage() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final String? data = await pickAndCompressPostImage(context, l10n: l10n);
      if (data == null || !mounted) return;
      setState(() {
        _imageDataUrl = data;
        _imageChanged = true;
        _removeImage = false;
      });
    } on PostImageTooLargeException {
      if (mounted) {
        AppToast.error(context, const ToastMessage(ToastKey.photoTooLarge));
      }
    } on Object {
      if (mounted) _showError(context);
    }
  }

  DateTime? _computedPollEndsAt() {
    final int? days = _durationDays;
    if (_type != AdminPostType.poll || days == null) return null;
    if (_isEdit &&
        widget.post!.pollEndsAt != null &&
        _matchesExistingDuration(widget.post!.pollEndsAt!)) {
      return widget.post!.pollEndsAt;
    }
    return DateTime.now().toUtc().add(Duration(days: days));
  }

  bool _matchesExistingDuration(DateTime endsAt) {
    final Duration left = endsAt.toUtc().difference(DateTime.now().toUtc());
    if (left <= Duration.zero || _durationDays == null) return false;
    final int days = _durationDays!;
    return (left.inHours - days * 24).abs() <= 2;
  }

  bool _validate(AppLocalizations l10n) {
    if (_type == AdminPostType.text && _text.text.trim().isEmpty) {
      AppToast.warning(context, const ToastMessage(ToastKey.postTextRequired));
      return false;
    }
    if (_text.text.trim().length > kPostTextMaxLength) {
      AppToast.warning(context, const ToastMessage(ToastKey.postTextRequired));
      return false;
    }
    if (_type == AdminPostType.image &&
        (_imageDataUrl == null || _removeImage)) {
      AppToast.warning(context, const ToastMessage(ToastKey.postImageRequired));
      return false;
    }
    if (_type == AdminPostType.poll) {
      final List<String> cleaned = <String>[
        for (final TextEditingController c in _options) c.text.trim(),
      ];
      if (cleaned.length < 2 ||
          cleaned.length > 4 ||
          cleaned.any(
            (String o) => o.isEmpty || o.length > kPostPollOptionMaxLength,
          )) {
        AppToast.warning(context, const ToastMessage(ToastKey.postPollInvalid));
        return false;
      }
    }
    return true;
  }

  Future<void> _save() async {
    final AppUser? actor = _adminActor(ref);
    if (actor == null || _saving) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (!_validate(l10n)) return;
    setState(() => _saving = true);
    final List<String> options = _type == AdminPostType.poll
        ? <String>[for (final TextEditingController c in _options) c.text.trim()]
        : const <String>[];
    final DateTime? endsAt = _computedPollEndsAt();
    final String? imageData = _type == AdminPostType.image && _imageChanged
        ? _imageDataUrl
        : null;
    try {
      final PostService service = ref.read(postServiceProvider);
      final AdminPost? existing = widget.post;
      if (existing == null) {
        await service.createPost(
          actor: actor,
          type: _type,
          text: _text.text,
          pollOptions: options,
          pollEndsAt: endsAt,
          notifyUsers: _notifyUsers,
          imageDataUrl: _type == AdminPostType.image ? _imageDataUrl : null,
        );
      } else {
        await service.updatePost(
          actor: actor,
          post: existing,
          type: _type,
          text: _text.text,
          pollOptions: options,
          pollEndsAt: endsAt,
          imageDataUrl: imageData,
          removeImage: _removeImage || _type != AdminPostType.image,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on Object {
      if (mounted) {
        _showError(context);
        setState(() => _saving = false);
      }
    }
  }

  AdminPost _previewPost(AppUser? actor) {
    final List<String> options = _type == AdminPostType.poll
        ? <String>[for (final TextEditingController c in _options) c.text.trim()]
        : const <String>[];
    return AdminPost(
      id: 'preview',
      authorUid: actor?.id ?? '',
      authorUsername: (actor?.username ?? '').isEmpty
          ? 'admin'
          : actor!.username!,
      authorDisplayName: actor?.displayName.trim() ?? '',
      authorAvatar: '',
      type: _type,
      text: _text.text.trim(),
      pollOptions: options.where((String o) => o.isNotEmpty).toList(),
      pollEndsAt: _computedPollEndsAt(),
      pinned: widget.post?.pinned ?? false,
      notifyUsers: _notifyUsers,
      createdAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppUser? actor = ref
        .watch(authControllerProvider)
        .asData
        ?.value;
    final Uint8List? imageBytes = _removeImage
        ? null
        : postBytesFromDataUrl(_imageDataUrl);
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_preview) ...<Widget>[
            Text(
              l10n.adminPostPreview,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            PostCard(
              post: _previewPost(actor),
              preview: true,
              previewImageDataUrl: _removeImage ? null : _imageDataUrl,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Text(
            l10n.adminPostTypeLabel,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final AdminPostType type in AdminPostType.values)
                ChoiceChip(
                  label: Text(postTypeLabel(l10n, type)),
                  selected: _type == type,
                  onSelected: (_) => _setType(type),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _text,
            maxLines: 5,
            minLines: 3,
            maxLength: kPostTextMaxLength,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(kPostTextMaxLength),
            ],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l10n.adminPostTextLabel,
              hintText: _type == AdminPostType.image
                  ? l10n.adminPostImageHint
                  : l10n.adminPostTextHint,
              border: const OutlineInputBorder(),
            ),
          ),
          if (_type == AdminPostType.image) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            if (imageBytes != null)
              ClipRRect(
                borderRadius: AppRadii.mediumShape,
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Image.memory(imageBytes, fit: BoxFit.cover),
                ),
              )
            else
              AspectRatio(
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
              ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                AppButton(
                  label: imageBytes == null
                      ? l10n.adminPostImageAdd
                      : l10n.adminPostImageChange,
                  icon: AppIcons.image,
                  compact: true,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => unawaited(_pickImage()),
                ),
                if (imageBytes != null)
                  AppButton(
                    label: l10n.adminPostImageRemove,
                    icon: AppIcons.trash,
                    compact: true,
                    variant: AppButtonVariant.destructive,
                    onPressed: () {
                      setState(() {
                        _removeImage = true;
                        _imageChanged = true;
                      });
                    },
                  ),
              ],
            ),
          ],
          if (_type == AdminPostType.poll) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.adminPostPollOptionsLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (int i = 0; i < _options.length; i++)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _options[i],
                        maxLength: kPostPollOptionMaxLength,
                        inputFormatters: <TextInputFormatter>[
                          LengthLimitingTextInputFormatter(
                            kPostPollOptionMaxLength,
                          ),
                        ],
                        decoration: InputDecoration(
                          hintText: l10n.adminPostPollOptionHint('${i + 1}'),
                          counterText: '',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    if (_options.length > 2)
                      IconButton(
                        tooltip: l10n.cancel,
                        onPressed: () {
                          setState(() {
                            _options.removeAt(i).dispose();
                          });
                        },
                        icon: const Icon(AppIcons.x),
                      ),
                  ],
                ),
              ),
            if (_options.length < 4)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton(
                  label: l10n.adminPostAddOption,
                  icon: AppIcons.plus,
                  compact: true,
                  variant: AppButtonVariant.secondary,
                  onPressed: () {
                    setState(() {
                      _options.add(TextEditingController());
                    });
                  },
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.adminPostPollDuration,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final (String label, int? days) option
                    in <(String, int?)>[
                      (l10n.adminPostPollNoEnd, null),
                      (l10n.adminPostPoll1Day, 1),
                      (l10n.adminPostPoll3Days, 3),
                      (l10n.adminPostPoll7Days, 7),
                    ])
                  ChoiceChip(
                    label: Text(option.$1),
                    selected: _durationDays == option.$2,
                    onSelected: (_) =>
                        setState(() => _durationDays = option.$2),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.adminPostNotifyUsers),
            subtitle: Text(l10n.adminPostNotifyHint),
            value: _notifyUsers,
            onChanged: _isEdit
                ? null
                : (bool value) => setState(() => _notifyUsers = value),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              AppButton(
                label: _preview ? l10n.adminPostHidePreview : l10n.adminPostPreview,
                icon: AppIcons.eye,
                compact: true,
                variant: AppButtonVariant.secondary,
                onPressed: () => setState(() => _preview = !_preview),
              ),
              AppButton(
                label: _isEdit ? l10n.adminPostSave : l10n.adminPostPublish,
                icon: _isEdit ? AppIcons.check : AppIcons.cloudArrowUp,
                loading: _saving,
                onPressed: _saving ? null : () => unawaited(_save()),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }
}
