import 'dart:async';
import 'dart:typed_data';

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_network_image.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/admin/presentation/user_report_action.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:anilord/features/game/presentation/game_art.dart';
import 'package:anilord/features/game/presentation/game_cosmetics.dart';
import 'package:anilord/features/posts/presentation/post_widgets.dart';
import 'package:anilord/features/public_profile/data/public_profile_images.dart';
import 'package:anilord/features/public_profile/data/public_profile_providers.dart';
import 'package:anilord/features/public_profile/data/public_profile_service.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
import 'package:anilord/features/public_profile/presentation/public_profile_skeleton.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The public page of one account: cover, avatar, identity, stats, top
/// genres, badges and the shared favourites.
class PublicProfileScreen extends ConsumerStatefulWidget {
  const PublicProfileScreen({required this.uid, super.key});

  final String uid;

  @override
  ConsumerState<PublicProfileScreen> createState() =>
      _PublicProfileScreenState();
}

class _PublicProfileScreenState extends ConsumerState<PublicProfileScreen> {
  bool _loading = true;
  bool _failed = false;
  bool _offline = false;
  PublicPageData? _data;
  Uint8List? _coverBytes;
  String? _loadedUid;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_load());
    });
  }

  @override
  void didUpdateWidget(covariant PublicProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _loadedUid = null;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final String uid = widget.uid;
    _loadedUid = uid;
    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final PublicPageData data = await ref
          .read(publicProfileServiceProvider)
          .loadPublicPage(uid: uid, now: DateTime.now().toUtc());
      if (!mounted || _loadedUid != uid) return;
      setState(() {
        _data = data;
        _coverBytes = bytesFromDataUrl(data.coverDataUrl);
        _loading = false;
        _failed = false;
        _offline = false;
      });
    } on Object catch (error) {
      if (!mounted || _loadedUid != uid) return;
      setState(() {
        _loading = false;
        _failed = true;
        _offline = _isOfflineError(error);
      });
    }
  }

  bool _isOfflineError(Object error) {
    if (error is FirebaseException && error.code == 'unavailable') return true;
    final String text = error.toString();
    return text.contains('unavailable') ||
        text.contains('SocketException') ||
        text.contains('Failed host lookup') ||
        text.contains('network');
  }

  String _formatHours(BuildContext context, int seconds) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppNumbers numbers = appNumbersOf(context);
    if (seconds < 3600) {
      return numbers.text(l10n.durationMinutesShort((seconds / 60).round()));
    }
    return numbers.text(l10n.durationHoursShort((seconds / 3600).floor()));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppUser user =
        ref.watch(authControllerProvider).asData?.value ?? const AppUser.guest();
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Set<String>? adminUids = ref
        .watch(adminUidSetProvider)
        .asData
        ?.value;
    final List<String>? liveBadges = ref
        .watch(publicUserBadgesProvider(widget.uid))
        .asData
        ?.value;
    final PublicProfile? headerProfile = _data?.closed == false
        ? _data?.profile
        : null;
    // The flag is visible at once, without waiting for the profile to load,
    // so any other account can be reported even when the page is slow.
    final bool canReport = widget.uid.isNotEmpty && widget.uid != user.id;

    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.settings),
        ),
        title: Text(l10n.publicPageTitle),
        actions: <Widget>[
          if (canReport)
            IconButton(
              key: const ValueKey<String>('report-user-flag'),
              tooltip: l10n.reportUserAction,
              onPressed: () => unawaited(
                showUserReportSheet(
                  context,
                  username: headerProfile?.username ?? '',
                ),
              ),
              icon: const Icon(AppIcons.flag),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Builder(
          builder: (BuildContext context) {
            if (_loading) {
              return LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) =>
                    PublicProfileSkeleton(
                      wide: constraints.maxWidth >= AppBreakpoints.tablet,
                    ),
              );
            }
            if (_failed) {
              return Center(
                child: AppErrorState(
                  icon: _offline ? AppIcons.wifiSlash : AppIcons.warningCircle,
                  message: _offline ? l10n.leaderboardOffline : l10n.errorLoad,
                  retryLabel: l10n.retry,
                  onRetry: () => unawaited(_load()),
                ),
              );
            }
            final PublicPageData? data = _data;
            final PublicProfile? profile = data?.profile;
            if (data == null || data.closed || profile == null) {
              if (user.isGuest) {
                return Center(
                  child: AppEmptyState(
                    icon: AppIcons.lockSimple,
                    message: l10n.publicSignInRequired,
                    actionLabel: l10n.signInAction,
                    onAction: () => context.push(AppRoutes.signIn),
                  ),
                );
              }
              return Center(
                child: AppEmptyState(
                  icon: AppIcons.eyeSlash,
                  message: l10n.publicPageClosed,
                ),
              );
            }
            final bool profileIsAdmin = user.isGuest
                ? data.isAdmin
                : (adminUids == null
                      ? data.isAdmin
                      : adminUids.contains(widget.uid));
            final ShopItemDef? coverItem = kShopItemsById[profile.cover];
            final bool hasCoverArt =
                _coverBytes == null &&
                coverItem != null &&
                coverItem.kind == ShopKind.cover;
            return CosmeticPageBackground(
              backgroundId: profile.profileBackground,
              child: Stack(
                children: <Widget>[
                  RefreshIndicator(
              onRefresh: _load,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final bool wide =
                      constraints.maxWidth >= AppBreakpoints.tablet;
                  final double coverHeight = wide ? 240 : 170;
                  final double avatarSize = wide ? 112 : 92;
                  return Align(
                    alignment: AlignmentDirectional.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSizes.maxContentWidth,
                      ),
                      child: ListView(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          AppSpacing.md,
                          AppSpacing.xs,
                          AppSpacing.md,
                          AppSpacing.xxl,
                        ),
                        children: <Widget>[
                          SizedBox(
                            height: coverHeight + avatarSize * 0.5 + 8,
                            child: Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.bottomCenter,
                              children: <Widget>[
                                Positioned.fill(
                                  bottom: avatarSize * 0.5 + 8,
                                  child: ClipRRect(
                                    borderRadius: AppRadii.extraLargeShape,
                                    child: ColoredBox(
                                      color: scheme.surfaceContainerHighest,
                                      child: _coverBytes != null
                                          ? Image.memory(
                                              _coverBytes!,
                                              fit: BoxFit.cover,
                                              width: double.infinity,
                                              gaplessPlayback: true,
                                              errorBuilder:
                                                  (
                                                    BuildContext context,
                                                    Object error,
                                                    StackTrace? stackTrace,
                                                  ) => _coverPlaceholder(
                                                    scheme,
                                                  ),
                                            )
                                          : hasCoverArt
                                          ? GameSceneArt(
                                              key: ValueKey<String>(
                                                'profile-cover-${coverItem.id}',
                                              ),
                                              item: coverItem,
                                            )
                                          : _coverPlaceholder(scheme),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: scheme.surface,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: AdminAvatar(
                                        avatarUrl: profile.avatar.isEmpty
                                            ? null
                                            : profile.avatar,
                                        displayName: profile.displayName,
                                        isAdmin: profileIsAdmin,
                                        size: avatarSize,
                                        avatarFrame: profile.avatarFrame,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          CosmeticNameRow(
                            username: profile.username,
                            isAdmin: profileIsAdmin,
                            nameColor: profile.nameColor,
                            title: profile.title,
                            pinnedBadge: profile.pinnedBadge,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            profile.displayName,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: cosmeticNameColor(profile.nameColor),
                            ),
                          ),
                          if (profile.bio.isNotEmpty) ...<Widget>[
                            const SizedBox(height: AppSpacing.xs),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.lg,
                              ),
                              child: Text(
                                profile.bio,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                          if (profile.joinedAt != null) ...<Widget>[
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              l10n.publicJoinedSince(
                                appNumbersOf(context).date(
                                  profile.joinedAt!.toLocal(),
                                ),
                              ),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.lg),
                          _statsBox(
                            context,
                            profile: profile,
                            rank: data.rank,
                            rankFailed: data.rankFailed,
                            onRetryRank: () => unawaited(_load()),
                          ),
                          if (data.compatibility != null) ...<Widget>[
                            const SizedBox(height: AppSpacing.md),
                            _compatibilityCard(
                              context,
                              data,
                              l10n,
                            ),
                          ],
                          if (profile.topGenres.isNotEmpty) ...<Widget>[
                            const SizedBox(height: AppSpacing.lg),
                            _sectionTitle(context, l10n.publicTopGenres),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: <Widget>[
                                for (final String genre in profile.topGenres)
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: scheme.surfaceContainerHighest,
                                      borderRadius: AppRadii.pillShape,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: 6,
                                      ),
                                      child: Text(
                                        genre,
                                        style: theme.textTheme.labelMedium,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          if (data.winnerWeekKey != null ||
                              profileIsAdmin ||
                              _badgesOf(profile, liveBadges).isNotEmpty) ...<Widget>[
                            const SizedBox(height: AppSpacing.lg),
                            _sectionTitle(context, l10n.publicBadgesTitle),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                if (profileIsAdmin)
                                  const AdminVerifiedBadge(isAdmin: true, size: 28),
                                for (final String badge
                                    in _badgesOf(profile, liveBadges))
                                  UserBadgeChip(badgeId: badge),
                                if (data.winnerWeekKey != null)
                                  _weeklyBadge(context, l10n),
                              ],
                            ),
                          ],
                          if (profile.showLibrary) ...<Widget>[
                            const SizedBox(height: AppSpacing.lg),
                            _sectionTitle(context, l10n.publicFavoritesTitle),
                            const SizedBox(height: AppSpacing.sm),
                            if (data.favorites.isEmpty)
                              AppEmptyState(
                                icon: AppIcons.books,
                                message: l10n.publicFavoritesEmpty,
                              )
                            else
                              _favoritesRow(context, data.favorites),
                          ],
                          if (profileIsAdmin) ...<Widget>[
                            const SizedBox(height: AppSpacing.lg),
                            _sectionTitle(context, l10n.postsTitle),
                            const SizedBox(height: AppSpacing.sm),
                            AdminPostsSection(authorUid: widget.uid),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: CosmeticEntryEffect(
                          effectId: profile.entryEffect,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _coverPlaceholder(ColorScheme scheme) {
    return Center(
      child: Icon(
        AppIcons.image,
        size: 36,
        color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );
  }

  Widget _statsBox(
    BuildContext context, {
    required PublicProfile profile,
    required int? rank,
    bool rankFailed = false,
    VoidCallback? onRetryRank,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppNumbers numbers = appNumbersOf(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: AppRadii.largeShape,
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: _statColumn(
                context,
                label: l10n.publicStatRank,
                value: rank == null ? '—' : '#${numbers.integer(rank)}',
              ),
            ),
            if (rank == null && rankFailed && onRetryRank != null)
              IconButton(
                key: const ValueKey<String>('public-rank-retry'),
                tooltip: l10n.retry,
                visualDensity: VisualDensity.compact,
                onPressed: onRetryRank,
                icon: const Icon(AppIcons.arrowClockwise),
              ),
            Expanded(
              child: _statColumn(
                context,
                label: l10n.publicStatEpisodes,
                value: numbers.count(profile.totalEpisodes),
              ),
            ),
            Expanded(
              child: _statColumn(
                context,
                label: l10n.publicStatHours,
                value: _formatHours(context, profile.totalSeconds),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statColumn(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  List<String> _badgesOf(PublicProfile profile, List<String>? liveBadges) {
    return liveBadges ?? profile.badges;
  }

  Widget _weeklyBadge(BuildContext context, AppLocalizations l10n) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return GestureDetector(
      onLongPress: () => showBadgeInfo(
        context,
        title: l10n.badgeWeeklyName,
        description: l10n.badgeWeeklyDesc,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: AppRadii.pillShape,
          border: Border.all(
            color: AppColors.rating.withValues(alpha: 0.4),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                AppIcons.starFilled,
                size: 15,
                color: AppColors.rating,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                l10n.publicWeeklyChampion,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _compatibilityCard(
    BuildContext context,
    PublicPageData data,
    AppLocalizations l10n,
  ) {
    final CompatibilityResult result = data.compatibility!;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: AppRadii.largeShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openSharedWorks(context, data, l10n),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l10n.publicCompatibilityTitle,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    l10n.publicCompatibility(
                      appNumbersOf(context).integer(result.percent),
                    ),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ClipRRect(
                borderRadius: AppRadii.pillShape,
                child: LinearProgressIndicator(
                  value: result.percent / 100,
                  minHeight: 8,
                  backgroundColor: scheme.surfaceContainerLow,
                  valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.publicSharedWorks,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openSharedWorks(
    BuildContext context,
    PublicPageData data,
    AppLocalizations l10n,
  ) {
    final ThemeData theme = Theme.of(context);
    return AppSheets.show<void>(
      context,
      title: l10n.publicSharedWorks,
      body: data.sharedFavorites.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: AppEmptyState(
                icon: AppIcons.books,
                message: l10n.publicSharedWorksEmpty,
              ),
            )
          : SizedBox(
              height: 380,
              child: ListView.separated(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                itemCount: data.sharedFavorites.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                itemBuilder: (BuildContext itemContext, int index) {
                  final PublicFavorite favorite =
                      data.sharedFavorites[index];
                  return InkWell(
                    borderRadius: AppRadii.mediumShape,
                    onTap: () {
                      Navigator.of(itemContext).pop();
                      context.push('/anime/${favorite.refOpaque}');
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: 46,
                            child: AspectRatio(
                              aspectRatio: AppSizes.posterAspectRatio,
                              child: AppNetworkImage(
                                url: favorite.coverUrl,
                                radius: AppRadii.small,
                                cacheWidth: 160,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              favorite.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  Widget _favoritesRow(
    BuildContext context,
    List<PublicFavorite> favorites,
  ) {
    final ThemeData theme = Theme.of(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= AppBreakpoints.tablet;
        final double cardWidth = wide ? 136 : 112;
        final double rowHeight =
            cardWidth / AppSizes.posterAspectRatio + 46;
        // Five or more titles repeat forever while swiping sideways; fewer
        // titles stay as a single, non-repeating row.
        final bool repeat = favorites.length >= 5;
        final int count = repeat ? 100000 : favorites.length;
        return SizedBox(
          height: rowHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: count,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (BuildContext context, int index) {
              final PublicFavorite favorite = favorites[index % favorites.length];
              return SizedBox(
                width: cardWidth,
                child: InkWell(
                  borderRadius: AppRadii.mediumShape,
                  onTap: () => context.push('/anime/${favorite.refOpaque}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      AspectRatio(
                        aspectRatio: AppSizes.posterAspectRatio,
                        child: AppNetworkImage(
                          url: favorite.coverUrl,
                          radius: AppRadii.medium,
                          cacheWidth: 260,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        favorite.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
