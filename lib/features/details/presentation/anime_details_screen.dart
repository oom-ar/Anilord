import 'dart:async';
import 'dart:io' show File;
import 'dart:ui' show ImageFilter;

import 'package:anilord/core/constants/app_links.dart';
import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/navigation/navigation_guard.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/settings/available_sources.dart';
import 'package:anilord/core/sources/anime_repository.dart';
import 'package:anilord/core/sources/failures/anime_failure.dart';
import 'package:anilord/core/sources/models/anime_details.dart';
import 'package:anilord/core/sources/models/anime_filters.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/sources/providers.dart';
import 'package:anilord/core/sources/support/title_normalization.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_surfaces.dart';
import 'package:anilord/core/theme/app_text_styles.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/utils/copy_title.dart';
import 'package:anilord/core/utils/motion.dart';
import 'package:anilord/core/widgets/anime_list_card.dart';
import 'package:anilord/core/widgets/anime_type_badge.dart';
import 'package:anilord/core/widgets/app_divider.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_title_text.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/balanced_text.dart';
import 'package:anilord/core/widgets/episode_cover.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/core/widgets/rating_star.dart';
import 'package:anilord/core/widgets/section_header.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/auth/presentation/widgets/guest_prompt.dart';
import 'package:anilord/features/details/domain/details_format.dart';
import 'package:anilord/features/details/presentation/share_card.dart';
import 'package:anilord/features/downloads/presentation/widgets/download_button.dart';
import 'package:anilord/features/downloads/presentation/widgets/download_sheets.dart';
import 'package:anilord/features/explore/domain/explore_request.dart';
import 'package:anilord/features/library/data/library_providers.dart';
import 'package:anilord/features/library/domain/library_entry.dart';
import 'package:anilord/features/library/domain/library_section.dart';
import 'package:anilord/features/library/domain/watch_progress.dart';
import 'package:anilord/features/library/presentation/library_labels.dart';
import 'package:anilord/features/library/presentation/widgets/library_sheet.dart';
import 'package:anilord/features/player/domain/player_launch.dart';
import 'package:anilord/features/settings/presentation/widgets/problem_report_sheet.dart';
import 'package:avatar_glow/avatar_glow.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skeletonizer/skeletonizer.dart';

const int _episodesPerRange = 50;
const double _posterWidth = 110;
const double _posterHeight = 165;

/// The title page: a collapsing banner hero, its actions, information, the
/// episode shelf and related titles, all reading through the repository and
/// the local library.
class AnimeDetailsScreen extends ConsumerStatefulWidget {
  const AnimeDetailsScreen({this.opaque, super.key});

  final String? opaque;

  @override
  ConsumerState<AnimeDetailsScreen> createState() => _AnimeDetailsScreenState();
}

class _AnimeDetailsScreenState extends ConsumerState<AnimeDetailsScreen> {
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<bool> _collapsed = ValueNotifier<bool>(false);

  bool _expandedSynopsis = false;
  bool _ascending = true;
  int? _rangeIndex;
  bool _relatedRequested = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _collapsed.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!mounted || !_scroll.hasClients) return;
    final double threshold =
        MediaQuery.sizeOf(context).height * 0.35 - kToolbarHeight - 40;
    _collapsed.value = _scroll.offset > threshold;
    _requestRelatedNearViewport();
  }

  /// Loads the recommendation shelf only when the page approaches its end.
  void _requestRelatedNearViewport() {
    if (_relatedRequested || !mounted || !_scroll.hasClients) return;
    final ScrollPosition position = _scroll.position;
    if (position.maxScrollExtent - position.pixels <= 700 ||
        position.maxScrollExtent <= position.viewportDimension) {
      setState(() => _relatedRequested = true);
    }
  }

  void _scheduleRelatedCheck() {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _requestRelatedNearViewport(),
    );
  }

  AnimeRef? get _ref {
    final String? raw =
        widget.opaque ?? GoRouterState.of(context).pathParameters['ref'];
    return AnimeRef.parse(raw);
  }

  AnimeSummary? get _known {
    final Object? extra = GoRouterState.of(context).extra;
    return extra is AnimeSummary ? extra : null;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AnimeRef? animeRef = _ref;
    if (animeRef == null) {
      return Scaffold(
        body: SafeArea(
          child: AppErrorState(
            icon: AppIcons.warningCircle,
            message: l10n.errorNotFound,
            retryLabel: l10n.backLabel,
            onRetry: () => context.go(AppRoutes.latest),
          ),
        ),
      );
    }

    // A saved handle from the removed catalogue never touches the network:
    // the page explains the state and offers to remove it from the library.
    if (!isAvailableSourceId(animeRef.sourceId)) {
      return _unavailable(l10n, animeRef);
    }

    final AsyncValue<AnimeDetails> detailsAsync = ref.watch(
      animeDetailsProvider(animeRef),
    );
    // Any route can carry a handle: a deep link, a notification, a stored
    // search. The gate answers here, so the page never even paints.
    if (detailsAsync.error is RestrictedContentFailure) {
      return _blocked(l10n);
    }
    final AsyncValue<List<Episode>> episodesAsync = ref.watch(
      animeEpisodesProvider(animeRef),
    );
    final List<LibraryEntry> entries =
        ref.watch(libraryEntriesProvider).asData?.value ??
        const <LibraryEntry>[];
    final List<WatchProgress> progress =
        ref.watch(watchProgressProvider).asData?.value ??
        const <WatchProgress>[];

    final AnimeDetails? details = detailsAsync.asData?.value;
    final List<Episode> episodes =
        episodesAsync.asData?.value ?? const <Episode>[];
    final AnimeSummary? known = _known;
    final LibraryEntry? entry = _entryOf(entries, animeRef);

    if (details != null) {
      _refreshSnapshot(details, entry);
    }

    if (details == null) {
      if (detailsAsync.hasError && known == null) {
        return Scaffold(
          body: SafeArea(
            child: AppErrorState(
              icon: AppIcons.wifiSlash,
              message: l10n.errorLoad,
              retryLabel: l10n.retry,
              onRetry: () => ref.invalidate(animeDetailsProvider(animeRef)),
            ),
          ),
        );
      }
      if (detailsAsync.hasError) {
        return _shell(
          summary: known!,
          sliver: SliverFillRemaining(
            hasScrollBody: false,
            child: AppErrorState(
              icon: AppIcons.wifiSlash,
              message: l10n.errorLoad,
              retryLabel: l10n.retry,
              onRetry: () => ref.invalidate(animeDetailsProvider(animeRef)),
            ),
          ),
        );
      }
      if (known != null) {
        return _loadingKnown(
          known,
          animeRef,
          episodesAsync,
          episodes,
          progress,
          l10n,
        );
      }
      return const _DetailsSkeleton();
    }

    final AnimeSummary summary = details.summary;
    final List<WatchProgress> progresses =
        <WatchProgress>[
          for (final WatchProgress item in progress)
            if (item.animeRef == animeRef) item,
        ]..sort(
          (WatchProgress a, WatchProgress b) =>
              b.updatedAt.compareTo(a.updatedAt),
        );

    final bool isMovie = summary.type == AnimeType.movie;
    // A work that is still marked upcoming and has no episode yet shows the
    // reminder state; as soon as one episode exists it behaves as normal.
    final bool upcoming =
        isUpcoming(status: summary.status, title: summary.title) &&
        episodes.isEmpty;
    final _WatchPlan? plan = _plan(episodes, progresses);
    final List<Episode> chronological = <Episode>[...episodes]
      ..sort((Episode a, Episode b) => a.number.compareTo(b.number));
    final int rangeCount = chronological.isEmpty
        ? 0
        : (chronological.length / _episodesPerRange).ceil();
    final int activeRange =
        _rangeIndex ?? _defaultRange(chronological, plan?.number, rangeCount);
    final List<Episode> range = chronological.isEmpty
        ? const <Episode>[]
        : chronological.sublist(
            activeRange * _episodesPerRange,
            ((activeRange + 1) * _episodesPerRange).clamp(
              0,
              chronological.length,
            ),
          );
    final List<Episode> visible = _ascending
        ? range
        : range.reversed.toList(growable: false);

    return _shell(
      summary: summary,
      header: _identity(summary, details, upcoming: upcoming),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _actions(
                    summary,
                    details,
                    plan,
                    entry,
                    progresses,
                    chronological,
                    isMovie: isMovie,
                    upcoming: upcoming,
                  ),
                  if (summary.genres.isNotEmpty) _genres(summary, l10n),
                  if (details.synopsis != null &&
                      details.synopsis!.trim().isNotEmpty)
                    _synopsis(details.synopsis!, l10n),
                  if (_infoRows(
                    details,
                    isMovie: isMovie,
                    upcoming: upcoming,
                  ).isNotEmpty)
                    _infoCard(details, l10n, isMovie: isMovie, upcoming: upcoming),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Image.asset(
                        'assets/branding/logo_mark.png',
                        height: 28,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  if (!upcoming) ...<Widget>[
                    if (!_episodesLoading(episodesAsync, episodes))
                      _episodesHeader(
                        episodes.length,
                        visible,
                        summary,
                        l10n,
                        isMovie: isMovie,
                      ),
                    if (rangeCount > 1 && !isMovie)
                      _ranges(chronological, activeRange, rangeCount, l10n),
                    _episodesBody(
                      animeRef: animeRef,
                      episodesAsync: episodesAsync,
                      episodes: episodes,
                      visible: visible,
                      summary: summary,
                      progresses: progresses,
                      l10n: l10n,
                      isMovie: isMovie,
                    ),
                  ],
                  _relatedSection(animeRef, l10n),
                  SizedBox(
                    height:
                        MediaQuery.viewPaddingOf(context).bottom +
                        AppSpacing.xl,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _unavailable(AppLocalizations l10n, AnimeRef animeRef) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.transparent,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
          child: _BackButton(onPressed: _back),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppBreakpoints.dialogMaxWidth,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    AppIcons.eyeSlash,
                    size: AppSizes.iconXLarge,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    l10n.detailsUnavailableTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    l10n.detailsUnavailableBody,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  FilledButton(
                    onPressed: () async {
                      await ref
                          .read(libraryRepositoryProvider)
                          .remove(animeRef);
                      if (!mounted) return;
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(AppRoutes.library);
                      }
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, AppSizes.buttonHeight),
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadii.pillShape,
                      ),
                      textStyle: theme.textTheme.labelLarge,
                    ),
                    child: Text(l10n.removeFromLibrary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _refreshSnapshot(AnimeDetails details, LibraryEntry? entry) {
    if (entry == null || entry.snapshot == details.summary) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(libraryRepositoryProvider).refreshSnapshot(details.summary),
      );
    });
  }

  LibraryEntry? _entryOf(List<LibraryEntry> entries, AnimeRef animeRef) {
    for (final LibraryEntry entry in entries) {
      if (entry.animeRef == animeRef) return entry;
    }
    return null;
  }

  int _defaultRange(
    List<Episode> chronological,
    int? continueNumber,
    int rangeCount,
  ) {
    if (rangeCount <= 0 || continueNumber == null) return 0;
    final int index = chronological.indexWhere(
      (Episode episode) => episode.number == continueNumber,
    );
    if (index < 0) return 0;
    return index ~/ _episodesPerRange;
  }

  _WatchPlan? _plan(List<Episode> episodes, List<WatchProgress> progresses) {
    if (episodes.isEmpty) return null;
    final List<Episode> chronological = <Episode>[...episodes]
      ..sort((Episode a, Episode b) => a.number.compareTo(b.number));

    for (final WatchProgress item in progresses) {
      if (!item.isWatched) {
        return (
          number: item.episodeNumber,
          ref: item.episodeRef,
          started: true,
        );
      }
    }

    if (progresses.isNotEmpty) {
      final int next = progresses.first.episodeNumber + 1;
      for (final Episode episode in chronological) {
        if (episode.number == next) {
          return (number: next, ref: episode.ref, started: true);
        }
      }
    }

    final Episode first = chronological.first;
    return (number: first.number, ref: first.ref, started: false);
  }

  double? _fractionOf(List<WatchProgress> progresses, EpisodeRef episodeRef) {
    for (final WatchProgress item in progresses) {
      if (item.episodeRef == episodeRef) return item.fraction;
    }
    return null;
  }

  // ---------------------------------------------------------------- header

  /// The banner and the identity block as one non-clipping stack, so the
  /// poster is drawn on top of the artwork and never cut by a header clip.
  Widget _header(AnimeSummary summary, Widget? identity) {
    final double width = MediaQuery.sizeOf(context).width;
    final double top = MediaQuery.paddingOf(context).top;
    final double bannerHeight = MediaQuery.sizeOf(context).height * 0.35 + top;
    const double overhang = 44;

    return SizedBox(
      height: bannerHeight + overhang,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: bannerHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                EpisodeCover(
                  wideUrl: summary.bannerUrl,
                  posterUrl: summary.coverUrl,
                  sourceId: summary.ref.sourceId,
                  animeKey: summary.ref.key,
                  radius: 0,
                  width: width,
                  height: bannerHeight,
                ),
                // Keeps the status icons readable over a bright artwork.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppSurfaces.of(context).heroTopFade,
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppSurfaces.of(context).heroBottomFade,
                  ),
                ),
              ],
            ),
          ),
          if (identity != null)
            PositionedDirectional(start: 0, end: 0, bottom: 0, child: identity),
        ],
      ),
    );
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.latest);
    }
  }

  Widget _blocked(AppLocalizations l10n) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  AppIcons.shieldCheck,
                  size: 42,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  l10n.contentBlockedTitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  l10n.contentBlockedBody,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                OutlinedButton(
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go(AppRoutes.latest),
                  style: OutlinedButton.styleFrom(
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadii.pillShape,
                    ),
                  ),
                  child: Text(l10n.backLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _shell({
    required AnimeSummary summary,
    required Widget sliver,
    Widget? header,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: AppColors.transparent,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
          child: _BackButton(onPressed: _back),
        ),
        flexibleSpace: ValueListenableBuilder<bool>(
          valueListenable: _collapsed,
          builder: (BuildContext context, bool collapsed, Widget? child) =>
              AnimatedContainer(
                duration: motionDuration(context, AppDurations.fast),
                curve: AppCurves.standard,
                color: collapsed ? scheme.surface : AppColors.transparent,
              ),
        ),
        title: ValueListenableBuilder<bool>(
          valueListenable: _collapsed,
          builder: (BuildContext context, bool collapsed, Widget? child) =>
              AnimatedOpacity(
                opacity: collapsed ? 1 : 0,
                duration: motionDuration(context, AppDurations.fast),
                curve: AppCurves.standard,
                child: AppTitleText(
                  summary.title,
                  maxLines: 1,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
            child: _CircleIconButton(
              icon: AppIcons.flag,
              tooltip: AppLocalizations.of(context).reportProblemAction,
              onPressed: () {
                unawaited(
                  AppSheets.raw<void>(
                    context,
                    builder: (BuildContext ctx) =>
                        ProblemReportSheet(animeTitle: summary.title),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverToBoxAdapter(child: _header(summary, header)),
          sliver,
        ],
      ),
    );
  }

  Widget _identity(
    AnimeSummary summary,
    AnimeDetails? details, {
    bool upcoming = false,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    final AppNumbers numbers = ref.watch(appNumbersProvider);

    final bool arabic = l10n.localeName.startsWith('ar');
    final String? season = details?.season == null
        ? null
        : formatSeasonYear(details!.season, summary.year, arabic: arabic);
    final List<String> meta = <String>[
      // The year is a plain number («2026»), and with a season it reads
      // «خريف 2026» / «Fall 2026».
      if (season != null && season.trim().isNotEmpty)
        numbers.text(season)
      else if (summary.year != null)
        formatYearPlain(summary.year, numbers),
      if (summary.type != AnimeType.unknown) _typeLabel(l10n, summary.type),
      if (summary.type != AnimeType.movie && details?.totalEpisodes != null)
        numbers.text(l10n.episodeCountLabel(details!.totalEpisodes!)),
    ];

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: AppRadii.largeShape,
              boxShadow: AppShadows.raised(theme.brightness),
            ),
            child: Hero(
              tag: 'hero-poster:${summary.ref.opaque}',
              child: EpisodeCover(
                episodeUrl: summary.coverUrl,
                wideUrl: summary.bannerUrl,
                sourceId: summary.ref.sourceId,
                animeKey: summary.ref.key,
                width: _posterWidth,
                height: _posterHeight,
                radius: AppRadii.large,
                cacheWidth: (_posterWidth * ratio).round(),
                cacheHeight: (_posterHeight * ratio).round(),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => _showFullTitle(summary),
                    onLongPress: () => copyAnimeTitle(context, summary.title),
                    child: BalancedText(
                      AppTitleText.isolate(summary.title),
                      maxLines: 4,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        // A long title steps down instead of being cut.
                        fontSize: titleFontSize(
                          theme.textTheme.headlineSmall?.fontSize ?? 24,
                          summary.title,
                        ),
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                      textDirection: AppTitleText.directionOf(summary.title),
                      semanticsLabel: summary.title,
                    ),
                  ),
                  if (summary.alternativeTitle != null &&
                      summary.alternativeTitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    AppTitleText(
                      summary.alternativeTitle!,
                      maxLines: 1,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (summary.rating != null || meta.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (summary.rating != null) ...<Widget>[
                          Padding(
                            padding: const EdgeInsetsDirectional.only(top: 1),
                            child: RatingStar(
                              rating: summary.rating,
                              size: 14,
                              valueStyle: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (meta.isNotEmpty)
                            const SizedBox(width: AppSpacing.xs),
                        ],
                        if (meta.isNotEmpty)
                          Flexible(
                            child: Text(
                              meta.join(' • '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.numeric(
                                theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  // An upcoming work always carries the «قريبًا» badge, even
                  // when only its title says so.
                  if (upcoming || summary.status != AnimeStatus.unknown) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AnimeStatusPill(
                        status: upcoming
                            ? AnimeStatus.upcoming
                            : summary.status,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Shows the whole title, also the alternative one, when the title is
  /// tapped. No title is ever cut without a way to read it in full.
  Future<void> _showFullTitle(AnimeSummary summary) async {
    final ThemeData theme = Theme.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? alternative = summary.alternativeTitle?.trim();
    await AppSheets.raw<void>(
      context,
      builder: (BuildContext ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppTitleText(
                summary.title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
              if (alternative != null && alternative.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                AppTitleText(
                  alternative,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(l10n.cancel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Adds an upcoming work to the library under «سأشاهده قريباً»; the library
  /// alerts then notify the first episode when it appears.
  Future<void> _remind(AnimeSummary summary, bool alreadySet) async {
    if (alreadySet) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool blocked = await showGuestAccountPrompt(context, ref);
    if (blocked || !mounted) return;
    try {
      await ref
          .read(libraryRepositoryProvider)
          .add(summary, LibrarySection.soon);
      if (!mounted) return;
      await HapticFeedback.selectionClick();
      if (!mounted) return;
      AppToast.success(
        context,
        ToastMessage(ToastKey.libraryAddedTo, arg: l10n.sectionSoon),
      );
    } on Object {
      if (!mounted) return;
      AppToast.error(context, const ToastMessage(ToastKey.librarySaveFailed));
    }
  }

  Widget _actions(
    AnimeSummary summary,
    AnimeDetails details,
    _WatchPlan? plan,
    LibraryEntry? entry,
    List<WatchProgress> progresses,
    List<Episode> episodes, {
    required bool isMovie,
    required bool upcoming,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppNumbers numbers = appNumbersOf(context);
    final double? fraction = plan == null
        ? null
        : _fractionOf(progresses, plan.ref);
    final bool continued = plan?.started ?? false;
    final String label = continued && plan != null
        ? numbers.text(l10n.continueWatching(plan.number))
        : l10n.watchNow;

    final Widget watchButton = FilledButton(
      onPressed: plan == null
          ? null
          : () => AppNavigation.pushOnce(
              context,
              '/watch/${plan.ref.opaque}',
              extra: PlayerLaunch(
                anime: summary,
                episodeRef: plan.ref,
                episodeNumber: plan.number,
              ),
            ),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.pillShape),
        textStyle: theme.textTheme.labelLarge,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(AppIcons.playFill, size: 18),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (fraction != null && fraction > 0) ...[
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: AppRadii.pillShape,
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 2,
                backgroundColor: scheme.onPrimary.withValues(alpha: 0.24),
                color: scheme.onPrimary,
              ),
            ),
          ],
        ],
      ),
    );

    // An upcoming work offers «ذكّرني» instead of «شاهد الآن» and does not
    // pulse: there is nothing to watch yet.
    final bool reminded = entry != null;
    final Widget button = upcoming
        ? FilledButton.icon(
            onPressed: () => unawaited(_remind(summary, reminded)),
            icon: Icon(
              reminded ? AppIcons.bellRinging : AppIcons.bell,
              size: 18,
            ),
            label: Text(
              reminded ? l10n.reminderSet : l10n.remindMe,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 52),
              shape: const RoundedRectangleBorder(
                borderRadius: AppRadii.pillShape,
              ),
              textStyle: theme.textTheme.labelLarge,
            ),
          )
        : watchButton;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: upcoming
                ? button
                : AvatarGlow(
                    glowColor: scheme.primary,
                    glowRadiusFactor: 0.12,
                    glowCount: 2,
                    duration: const Duration(seconds: 3),
                    repeat: true,
                    animate: !prefersReducedMotion(context),
                    child: button,
                  ),
          ),
          const SizedBox(width: AppSpacing.sm),
          _RoundAction(
            tooltip: l10n.librarySheetTitle,
            icon: entry == null
                ? AppIcons.bookmarkSimple
                : entry.section.activeIcon,
            active: entry != null,
            onPressed: () {
              unawaited(() async {
                final blocked = await showGuestAccountPrompt(context, ref);
                if (blocked || !mounted) return;
                await showLibrarySheet(context, summary);
              }());
            },
          ),
          if (!upcoming) ...<Widget>[
            const SizedBox(width: AppSpacing.xs),
            // A film has one episode: the top button carries that episode's
            // download state, exactly like the card button below it.
            if (isMovie && episodes.isNotEmpty)
              SizedBox(
                width: 52,
                height: 52,
                child: Material(
                  color: scheme.surfaceContainerHighest,
                  shape: const CircleBorder(),
                  child: Center(
                    child: DownloadButton(
                      anime: summary,
                      episode: episodes.first,
                      size: 22,
                    ),
                  ),
                ),
              )
            else
              _RoundAction(
                tooltip: l10n.downloadAction,
                icon: AppIcons.downloadSimple,
                onPressed: () => showEpisodeDownloadMenu(
                  context,
                  summary,
                  episodes,
                  plan?.number,
                ),
              ),
          ],
          const SizedBox(width: AppSpacing.xs),
          _RoundAction(
            tooltip: l10n.shareAction,
            icon: AppIcons.shareNetwork,
            onPressed: () => _share(summary, l10n),
          ),
        ],
      ),
    );
  }

  Widget _genres(AnimeSummary summary, AppLocalizations l10n) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          for (final String genre in summary.genres)
            ActionChip(
              onPressed: () => _openGenre(genre),
              label: Text(genre),
              backgroundColor: scheme.surfaceContainerHighest,
              side: BorderSide.none,
              shape: const RoundedRectangleBorder(
                borderRadius: AppRadii.pillShape,
              ),
              visualDensity: VisualDensity.compact,
              labelStyle: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }

  void _openGenre(String genre) {
    ref
        .read(exploreRequestProvider.notifier)
        .request(AnimeFilters(genres: <String>[genre]));
    HapticFeedback.selectionClick();
    context.go(AppRoutes.explore);
  }

  Widget _synopsis(String synopsis, AppLocalizations l10n) {
    final ThemeData theme = Theme.of(context);
    final bool long = synopsis.length > 140;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSize(
            duration: AppDurations.normal,
            curve: AppCurves.standard,
            alignment: AlignmentDirectional.topStart,
            child: Directionality(
              // Arabic text with English names or numbers keeps its right
              // reading direction with mixed digits in the right order.
              textDirection: AppTitleText.directionOf(synopsis),
              child: Text(
                synopsis,
                textAlign: TextAlign.start,
                maxLines: _expandedSynopsis ? null : 3,
                overflow: _expandedSynopsis
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  height: 1.55,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          if (long)
            TextButton(
              onPressed: () =>
                  setState(() => _expandedSynopsis = !_expandedSynopsis),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: theme.textTheme.labelMedium,
              ),
              child: Text(_expandedSynopsis ? l10n.showLess : l10n.showMore),
            ),
        ],
      ),
    );
  }

  /// Only fields with a real value: an empty, zero or placeholder value from
  /// the source is left out instead of shown as an empty row.
  List<(String, String)> _infoRows(
    AnimeDetails details, {
    required bool isMovie,
    required bool upcoming,
  }) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppNumbers numbers = appNumbersOf(context);
    final String? studio = details.studio?.trim();
    final String? season = details.season == null
        ? null
        : formatSeasonYear(
            details.season,
            details.summary.year,
            arabic: l10n.localeName.startsWith('ar'),
          );
    final Duration? duration = details.episodeDuration;
    return <(String, String)>[
      if (studio != null && studio.isNotEmpty) (l10n.infoStudio, studio),
      if (season != null && season.trim().isNotEmpty)
        (l10n.infoSeason, numbers.text(season)),
      if (!upcoming && duration != null && duration > Duration.zero)
        (
          isMovie ? l10n.infoMovieDuration : l10n.infoEpisodeDuration,
          formatEpisodeDuration(duration, l10n, numbers, isMovie: isMovie),
        ),
    ];
  }

  Widget _infoCard(
    AnimeDetails details,
    AppLocalizations l10n, {
    required bool isMovie,
    required bool upcoming,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final List<(String, String)> rows = _infoRows(
      details,
      isMovie: isMovie,
      upcoming: upcoming,
    );

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: AppRadii.largeShape,
        ),
        child: Column(
          children: [
            for (int index = 0; index < rows.length; index++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Row(
                  children: [
                    Text(
                      rows[index].$1,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        rows[index].$2,
                        maxLines: 2,
                        textAlign: TextAlign.end,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (index != rows.length - 1)
                const AppDivider(
                  indent: AppSpacing.md,
                  endIndent: AppSpacing.md,
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// True while the episodes are being fetched for the first time.
  static bool _episodesLoading(
    AsyncValue<List<Episode>> episodesAsync,
    List<Episode> episodes,
  ) =>
      episodes.isEmpty && episodesAsync.isLoading && !episodesAsync.hasValue;

  /// The episodes shelf: a skeleton while loading, a retry on error, an empty
  /// state when the source has none, and the cards once episodes arrive.
  Widget _episodesBody({
    required AnimeRef animeRef,
    required AsyncValue<List<Episode>> episodesAsync,
    required List<Episode> episodes,
    required List<Episode> visible,
    required AnimeSummary summary,
    required List<WatchProgress> progresses,
    required AppLocalizations l10n,
    required bool isMovie,
  }) {
    return AppStateSwitcher(
      child: _episodesLoading(episodesAsync, episodes)
          ? const Padding(
              key: ValueKey<String>('episodes-loading'),
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: _EpisodeSkeletonList(),
            )
          : episodes.isEmpty && episodesAsync.hasError
          ? AppErrorState(
              key: const ValueKey<String>('episodes-error'),
              icon: AppIcons.wifiSlash,
              message: l10n.errorLoad,
              retryLabel: l10n.retry,
              onRetry: () => ref.invalidate(animeEpisodesProvider(animeRef)),
            )
          : episodes.isEmpty
          ? AppEmptyState(
              key: const ValueKey<String>('episodes-empty'),
              icon: AppIcons.playCircle,
              message: l10n.detailsNoEpisodes,
            )
          : Column(
              key: const ValueKey<String>('episodes-list'),
              children: <Widget>[
                if (isMovie)
                  _movieCard(visible.first, summary, progresses, l10n)
                else
                  for (final Episode episode in visible)
                    _episodeTile(episode, summary, progresses, l10n),
              ],
            ),
    );
  }

  Widget _episodesHeader(
    int count,
    List<Episode> visible,
    AnimeSummary summary,
    AppLocalizations l10n, {
    required bool isMovie,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.xxs,
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              // A film has one card titled «الفيلم», with no count.
              isMovie
                  ? l10n.movieSectionTitle
                  : ref
                        .watch(appNumbersProvider)
                        .text(l10n.episodesTitle(count)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          // One film card needs neither «download all» nor a sort button.
          if (!isMovie) ...<Widget>[
            IconButton(
              onPressed: visible.isEmpty
                  ? null
                  : () {
                      unawaited(() async {
                        final blocked = await showGuestAccountPrompt(
                          context,
                          ref,
                        );
                        if (blocked || !mounted) return;
                        await showDownloadAllRange(context, summary, visible);
                      }());
                    },
              tooltip: l10n.downloadAll,
              icon: const Icon(AppIcons.downloadSimple),
            ),
            IconButton(
              onPressed: () => setState(() => _ascending = !_ascending),
              tooltip: l10n.episodeSort,
              icon: AnimatedRotation(
                turns: _ascending ? 0 : 0.5,
                duration: motionDuration(context, AppDurations.fast),
                curve: AppCurves.standard,
                child: const Icon(AppIcons.sortAscending),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _ranges(
    List<Episode> chronological,
    int activeRange,
    int rangeCount,
    AppLocalizations l10n,
  ) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppNumbers numbers = appNumbersOf(context);

    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: rangeCount,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(width: AppSpacing.xs),
        itemBuilder: (BuildContext context, int index) {
          final int start = index * _episodesPerRange;
          final int end = ((index + 1) * _episodesPerRange).clamp(
            0,
            chronological.length,
          );
          final bool selected = index == activeRange;

          return ChoiceChip(
            label: Text(
              '${numbers.integer(chronological[start].number)}–'
              '${numbers.integer(chronological[end - 1].number)}',
            ),
            selected: selected,
            onSelected: (_) => setState(() => _rangeIndex = index),
            showCheckmark: false,
            selectedColor: scheme.primary,
            backgroundColor: AppColors.transparent,
            side: BorderSide(
              color: selected ? AppColors.transparent : scheme.outlineVariant,
            ),
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadii.pillShape,
            ),
            visualDensity: VisualDensity.compact,
            labelStyle: theme.textTheme.labelSmall?.copyWith(
              color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          );
        },
      ),
    );
  }

  Widget _episodeTile(
    Episode episode,
    AnimeSummary summary,
    List<WatchProgress> progresses,
    AppLocalizations l10n,
  ) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final double ratio = MediaQuery.devicePixelRatioOf(context);

    WatchProgress? current;
    for (final WatchProgress item in progresses) {
      if (item.episodeRef == episode.ref) {
        current = item;
        break;
      }
    }
    final bool started = current != null && !current.isWatched;
    final bool highlighted = started;
    final Widget thumbnail = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.medium),
      child: SizedBox(
        width: 128,
        height: 72,
        child: Stack(
          fit: StackFit.expand,
          children: [
            EpisodeCover(
              episodeUrl: episode.thumbnailUrl,
              wideUrl: summary.bannerUrl,
              posterUrl: summary.coverUrl,
              sourceId: summary.ref.sourceId,
              animeKey: summary.ref.key,
              radius: 0,
              cacheWidth: (128 * ratio).round(),
              cacheHeight: (72 * ratio).round(),
            ),
            if (episode.thumbnailUrl == null)
              Container(
                color: AppColors.mediaScrim.withValues(alpha: 0.45),
                alignment: Alignment.center,
                child: Text(
                  appNumbersOf(context).integer(episode.number),
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppColors.mediaWhite,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (current != null)
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: 0,
                child: LinearProgressIndicator(
                  value: current.isWatched ? 1 : current.fraction,
                  minHeight: 3,
                  backgroundColor: AppColors.transparent,
                  color: scheme.primary,
                ),
              ),
          ],
        ),
      ),
    );

    final Widget tile = InkWell(
      onTap: () => AppNavigation.pushOnce(
        context,
        '/watch/${episode.ref.opaque}',
        extra: PlayerLaunch(
          anime: summary,
          episodeRef: episode.ref,
          episodeNumber: episode.number,
          episodeTitle: episode.title,
        ),
      ),
      onLongPress: () => _episodeActions(episode),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            thumbnail,
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          ref
                              .watch(appNumbersProvider)
                              .text(l10n.episodeBadge(episode.number)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: current?.isWatched ?? false
                                ? scheme.onSurfaceVariant
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                      if (current?.isWatched ?? false) ...[
                        const SizedBox(width: AppSpacing.xxs),
                        Icon(
                          AppIcons.checkCircleFill,
                          size: 16,
                          color: animeStatusColor(AnimeStatus.ongoing, scheme),
                        ),
                      ],
                    ],
                  ),
                  if (episode.title != null &&
                      episode.title!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    AppTitleText(
                      episode.title!,
                      maxLines: 2,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (episode.duration != null &&
                      episode.duration! > Duration.zero) ...[
                    const SizedBox(height: 2),
                    Text(
                      formatEpisodeDuration(
                        episode.duration,
                        l10n,
                        appNumbersOf(context),
                        isMovie: false,
                      ),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xxs),
            DownloadButton(anime: summary, episode: episode),
          ],
        ),
      ),
    );

    if (!highlighted) return tile;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.06),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.6)),
        borderRadius: AppRadii.largeShape,
      ),
      child: tile,
    );
  }

  /// The single card of a film: a wide cover that fills its frame without
  /// stretching, the title, its length («2 س 35 د») and the download button
  /// that shares its state with the top download button.
  Widget _movieCard(
    Episode episode,
    AnimeSummary summary,
    List<WatchProgress> progresses,
    AppLocalizations l10n,
  ) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppNumbers numbers = appNumbersOf(context);
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    final double width = MediaQuery.sizeOf(context).width - AppSpacing.md * 2;
    final String duration = formatEpisodeDuration(
      episode.duration,
      l10n,
      numbers,
      isMovie: true,
    );
    WatchProgress? current;
    for (final WatchProgress item in progresses) {
      if (item.episodeRef == episode.ref) {
        current = item;
        break;
      }
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Material(
        color: scheme.surfaceContainerHigh,
        borderRadius: AppRadii.largeShape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => AppNavigation.pushOnce(
            context,
            '/watch/${episode.ref.opaque}',
            extra: PlayerLaunch(
              anime: summary,
              episodeRef: episode.ref,
              episodeNumber: episode.number,
              episodeTitle: episode.title,
            ),
          ),
          onLongPress: () => _episodeActions(episode),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    EpisodeCover(
                      episodeUrl: episode.thumbnailUrl,
                      wideUrl: summary.bannerUrl,
                      posterUrl: summary.coverUrl,
                      sourceId: summary.ref.sourceId,
                      animeKey: summary.ref.key,
                      radius: 0,
                      cacheWidth: (width * ratio).round(),
                    ),
                    if (current != null)
                      PositionedDirectional(
                        start: 0,
                        end: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(
                          value: current.isWatched ? 1 : current.fraction,
                          minHeight: 3,
                          backgroundColor: AppColors.transparent,
                          color: scheme.primary,
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.xs,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          AppTitleText(
                            summary.title,
                            maxLines: 2,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (duration.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 2),
                            Text(
                              duration,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    DownloadButton(anime: summary, episode: episode),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _episodeActions(Episode episode) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final WatchProgress? progress = ref
        .read(watchProgressRepositoryProvider)
        .progress(episode.ref);
    final bool watched = progress?.isWatched ?? false;

    final bool? mark = await AppSheets.raw<bool>(
      context,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: 32,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: AppRadii.pillShape,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            ListTile(
              leading: Icon(watched ? AppIcons.xCircle : AppIcons.checkCircle),
              title: Text(
                watched ? l10n.markUnwatched : l10n.markWatched,
                style: theme.textTheme.bodyLarge,
              ),
              onTap: () => Navigator.of(context).pop(!watched),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ),
      ),
    );

    if (mark == null || !mounted) return;
    await HapticFeedback.selectionClick();
    if (!mounted) return;
    final repo = ref.read(watchProgressRepositoryProvider);
    if (mark) {
      await repo.markWatched(episode.ref);
    } else {
      await repo.markUnwatched(episode.ref);
    }
  }

  Widget _relatedSection(AnimeRef animeRef, AppLocalizations l10n) {
    if (!_relatedRequested) {
      _scheduleRelatedCheck();
      return const SizedBox.shrink();
    }
    final AsyncValue<RecommendationsSnapshot> snapshot = ref.watch(
      recommendationsProvider(animeRef),
    );
    final RecommendationsSnapshot? data = snapshot.asData?.value;
    final List<AnimeSummary>? items = data?.items;
    final bool loading = data == null && snapshot.isLoading;
    if (items == null && !loading) return const SizedBox.shrink();
    if (items != null && items.isEmpty && (data?.done ?? false)) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: l10n.relatedTitle),
        if (items == null || items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: SizedBox(height: 190, child: _RelatedSkeleton()),
          )
        else
          SizedBox(
            height: 235,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              itemCount: items.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(width: AppSpacing.sm),
              itemBuilder: (BuildContext context, int index) {
                final AnimeSummary item = items[index];
                return _RelatedCard(
                  key: ValueKey<String>(item.ref.opaque),
                  anime: item,
                  onTap: () => AppNavigation.pushOnce(
                    context,
                    '/anime/${item.ref.opaque}',
                    extra: item,
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  /// Shares the cover as the picture, and the title, story, episodes (or
  /// «فيلم»), rating and the call to action as the message text.
  Future<void> _share(AnimeSummary summary, AppLocalizations l10n) async {
    final AppNumbers numbers = ref.read(appNumbersProvider);
    final AnimeDetails? details = ref
        .read(animeDetailsProvider(summary.ref))
        .asData
        ?.value;
    final List<Episode> episodes =
        ref.read(animeEpisodesProvider(summary.ref)).asData?.value ??
        const <Episode>[];
    final int? count =
        summary.totalEpisodes ??
        details?.totalEpisodes ??
        (episodes.isEmpty ? null : episodes.length);
    final bool isMovie = summary.type == AnimeType.movie;
    final List<String> info = <String>[
      if (isMovie)
        l10n.typeMovie
      else if (count != null && count > 0)
        l10n.episodeCountLabel(count),
      if (summary.rating != null && summary.rating! > 0)
        l10n.shareCardRating(numbers.decimal(summary.rating!)),
    ];
    final String? synopsis = details?.synopsis?.trim();
    final String? link = shareTitleBaseUrl.isEmpty
        ? null
        : '$shareTitleBaseUrl${summary.ref.opaque}';
    final String caption = numbers.text(
      <String>[
        isolatedTitle(summary.title),
        if (synopsis != null && synopsis.isNotEmpty) synopsis,
        if (info.isNotEmpty) info.join(' • '),
        l10n.shareCardWatch,
        ?link,
      ].join('\n'),
    );

    final File? card = await buildShareCard(
      summary.coverUrl,
      wideUrl: summary.bannerUrl,
      sourceId: summary.ref.sourceId,
      animeKey: summary.ref.key,
    );

    await SharePlus.instance.share(
      ShareParams(
        text: caption,
        files: card == null ? null : <XFile>[XFile(card.path)],
      ),
    );
  }

  static String _typeLabel(AppLocalizations l10n, AnimeType type) =>
      switch (type) {
        AnimeType.tv => l10n.typeTv,
        AnimeType.movie => l10n.typeMovie,
        AnimeType.ova => l10n.typeOva,
        AnimeType.ona => l10n.typeOna,
        AnimeType.special => l10n.typeSpecial,
        AnimeType.unknown => l10n.typeTv,
      };

  // ---------------------------------------------------------- known states

  Widget _loadingKnown(
    AnimeSummary summary,
    AnimeRef animeRef,
    AsyncValue<List<Episode>> episodesAsync,
    List<Episode> episodes,
    List<WatchProgress> progresses,
    AppLocalizations l10n,
  ) {
    final bool isMovie = summary.type == AnimeType.movie;
    final bool upcoming =
        isUpcoming(status: summary.status, title: summary.title) &&
        episodes.isEmpty;
    final List<Episode> chronological = <Episode>[...episodes]
      ..sort((Episode a, Episode b) => a.number.compareTo(b.number));
    final List<Episode> visible = chronological.length <= _episodesPerRange
        ? chronological
        : chronological.sublist(0, _episodesPerRange);
    return _shell(
      summary: summary,
      sliver: SliverToBoxAdapter(
        child: Transform.translate(
          offset: const Offset(0, -44),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _identity(summary, null, upcoming: upcoming),
              const Skeletonizer(
                ignorePointers: true,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: _DetailLines(),
                ),
              ),
              if (!upcoming) ...<Widget>[
                if (!_episodesLoading(episodesAsync, episodes))
                  _episodesHeader(
                    episodes.length,
                    visible,
                    summary,
                    l10n,
                    isMovie: isMovie,
                  ),
                _episodesBody(
                  animeRef: animeRef,
                  episodesAsync: episodesAsync,
                  episodes: episodes,
                  visible: visible,
                  summary: summary,
                  progresses: progresses,
                  l10n: l10n,
                  isMovie: isMovie,
                ),
              ],
              SizedBox(
                height:
                    MediaQuery.viewPaddingOf(context).bottom + AppSpacing.xl,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef _WatchPlan = ({int number, EpisodeRef ref, bool started});

/// A round blurred button over the banner artwork: the back button and the
/// report button share it, so both carry the same circle.
class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Center(
      child: Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          child: ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: InkWell(
                onTap: onPressed,
                customBorder: const CircleBorder(),
                child: Container(
                  width: AppSizes.touchTarget,
                  height: AppSizes.touchTarget,
                  alignment: Alignment.center,
                  color: scheme.surface.withValues(alpha: 0.35),
                  child: Icon(icon, size: 20, color: scheme.onSurface),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return _CircleIconButton(
      icon: AppIcons.arrowLeft,
      tooltip: AppLocalizations.of(context).backLabel,
      onPressed: onPressed,
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.active = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 52,
        height: 52,
        child: Material(
          color: scheme.surfaceContainerHighest,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: Icon(
              icon,
              size: 22,
              color: active ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _RelatedCard extends StatelessWidget {
  const _RelatedCard({required this.anime, required this.onTap, super.key});

  final AnimeSummary anime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final double ratio = MediaQuery.devicePixelRatioOf(context);

    return SizedBox(
      width: _posterWidth,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.medium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Hero(
                  tag: 'anime-cover:${anime.ref.opaque}',
                  child: EpisodeCover(
                    episodeUrl: anime.coverUrl,
                    wideUrl: anime.bannerUrl,
                    sourceId: anime.ref.sourceId,
                    animeKey: anime.ref.key,
                    width: _posterWidth,
                    height: _posterHeight,
                    radius: AppRadii.medium,
                    cacheWidth: (_posterWidth * ratio).round(),
                    cacheHeight: (_posterHeight * ratio).round(),
                  ),
                ),
                PositionedDirectional(
                  top: AppSpacing.xs,
                  start: AppSpacing.xs,
                  child: AnimeTypeBadge.forAnime(anime, compact: true),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            AppTitleText(
              anime.title,
              maxLines: 2,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RelatedSkeleton extends StatelessWidget {
  const _RelatedSkeleton();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Skeletonizer(
      ignorePointers: true,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 4,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(width: AppSpacing.sm),
        itemBuilder: (BuildContext context, int index) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: _posterWidth,
              height: _posterHeight,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadii.medium),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Container(
              width: 80,
              height: 10,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailLines extends StatelessWidget {
  const _DetailLines();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _line(scheme, width: 240),
        const SizedBox(height: AppSpacing.xs),
        _line(scheme, width: 180),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            _line(scheme, width: 120, height: 44, radius: AppRadii.pill),
            const SizedBox(width: AppSpacing.sm),
            _line(scheme, width: 44, height: 44, radius: AppRadii.pill),
            const SizedBox(width: AppSpacing.sm),
            _line(scheme, width: 44, height: 44, radius: AppRadii.pill),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _line(scheme, width: 90),
        const SizedBox(height: AppSpacing.xs),
        _line(scheme, width: double.infinity),
        const SizedBox(height: AppSpacing.xxs),
        _line(scheme, width: double.infinity),
      ],
    );
  }

  Widget _line(
    ColorScheme scheme, {
    required double width,
    double height = 12,
    double radius = AppSpacing.xxs,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class _EpisodeSkeletonList extends StatelessWidget {
  const _EpisodeSkeletonList();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Skeletonizer(
      ignorePointers: true,
      child: Column(
        children: [
          for (int index = 0; index < 5; index++)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Container(
                    width: 128,
                    height: 72,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadii.medium),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 100,
                          height: 12,
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Container(
                          width: 160,
                          height: 10,
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailsSkeleton extends StatelessWidget {
  const _DetailsSkeleton();

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Stack(
        children: [
          Skeletonizer(
            ignorePointers: true,
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                Container(
                  height: MediaQuery.sizeOf(context).height * 0.35,
                  color: scheme.surfaceContainerHighest,
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: _posterWidth,
                        height: _posterHeight,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: AppRadii.largeShape,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 22,
                              width: 200,
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Container(
                              height: 12,
                              width: 140,
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const _DetailLines(),
                const _EpisodeSkeletonList(),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: ClipOval(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: IconButton(
                      onPressed: () => context.canPop()
                          ? context.pop()
                          : context.go(AppRoutes.latest),
                      tooltip: l10n.backLabel,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.mediaScrim.withValues(
                          alpha: 0.3,
                        ),
                        foregroundColor: AppColors.mediaWhite,
                      ),
                      icon: const Icon(AppIcons.arrowLeft),
                    ),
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
