import 'dart:async';

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/admin/presentation/user_report_action.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/game/presentation/game_cosmetics.dart';
import 'package:anilord/features/public_profile/data/public_profile_providers.dart';
import 'package:anilord/features/public_profile/data/public_profile_service.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
import 'package:anilord/features/public_profile/domain/week_key.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skeletonizer/skeletonizer.dart';

const String _recentSearchKey = 'publicProfile.recentSearches';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  LeaderboardMetric _metric = LeaderboardMetric.hours;
  LeaderboardPeriod _period = LeaderboardPeriod.weekly;

  bool _loading = true;
  bool _failed = false;
  bool _offline = false;
  bool _refreshFailed = false;
  List<LeaderboardEntry> _entries = const <LeaderboardEntry>[];
  String _loadedWeekKey = currentWeekKey(DateTime.now().toUtc());
  Timer? _timer;
  int _loadToken = 0;

  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _debounce;
  bool _searching = false;
  bool _searchRan = false;
  List<PublicProfile> _suggestions = const <PublicProfile>[];
  List<String> _recentSearches = <String>[];
  SharedPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    _prefs = ref.read(sharedPreferencesProvider);
    _loadRecent();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_load());
    });
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() {});
      final String weekKey = currentWeekKey(DateTime.now().toUtc());
      if (!_loading && weekKey != _loadedWeekKey) {
        unawaited(_load(forceRefresh: true));
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _debounce?.cancel();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _loadRecent() {
    final String? raw = _prefs?.getString(_recentSearchKey);
    if (raw == null || raw.isEmpty) return;
    final List<String> items = raw
        .split(',')
        .map((String item) => item.trim())
        .where((String item) => item.isNotEmpty)
        .toList();
    setState(() => _recentSearches = items.take(6).toList());
  }

  Future<void> _saveRecent(String raw) async {
    final String name = raw.trim().toLowerCase().replaceAll('@', '');
    if (name.isEmpty) return;
    final List<String> next = <String>[
      name,
      for (final String item in _recentSearches)
        if (item != name) item,
    ].take(6).toList();
    setState(() => _recentSearches = next);
    await _prefs?.setString(_recentSearchKey, next.join(','));
  }

  Future<void> _clearRecent() async {
    setState(() => _recentSearches = <String>[]);
    await _prefs?.remove(_recentSearchKey);
  }

  AppUser get _user =>
      ref.read(authControllerProvider).asData?.value ?? const AppUser.guest();

  bool _isOfflineError(Object error) {
    if (error is FirebaseException && error.code == 'unavailable') return true;
    final String text = error.toString();
    return text.contains('unavailable') ||
        text.contains('SocketException') ||
        text.contains('Failed host lookup') ||
        text.contains('network');
  }

  Future<void> _load({bool forceRefresh = false}) async {
    final AppUser user = _user;
    if (user.isGuest) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final LeaderboardMetric metric = _metric;
    final LeaderboardPeriod period = _period;
    final int token = ++_loadToken;
    final PublicProfileService service = ref.read(publicProfileServiceProvider);

    // Draw the saved copy at once, then refresh behind it.
    if (_entries.isEmpty) {
      final LeaderboardLoadResult? cached = service.readCachedLeaderboard(
        currentUid: user.id,
        metric: metric,
        period: period,
      );
      if (cached != null && mounted && metric == _metric && period == _period) {
        setState(() {
          _entries = cached.entries;
          _loadedWeekKey = cached.weekKey;
          _loading = false;
          _failed = false;
          _refreshFailed = false;
        });
      }
    }
    if (mounted && _entries.isEmpty) {
      setState(() {
        _loading = true;
        _failed = false;
        _offline = false;
      });
    }
    try {
      final LeaderboardLoadResult? result = await service.loadLeaderboard(
        currentUid: user.id,
        metric: metric,
        period: period,
        forceRefresh: forceRefresh,
      );
      if (!mounted ||
          token != _loadToken ||
          metric != _metric ||
          period != _period) {
        return;
      }
      setState(() {
        _entries = result?.entries ?? const <LeaderboardEntry>[];
        _loadedWeekKey = result?.weekKey ?? currentWeekKey(DateTime.now().toUtc());
        _loading = false;
        _failed = false;
        _offline = false;
        _refreshFailed = false;
      });
    } on Object catch (error) {
      if (!mounted ||
          token != _loadToken ||
          metric != _metric ||
          period != _period) {
        return;
      }
      setState(() {
        _loading = false;
        if (_entries.isNotEmpty) {
          _refreshFailed = true;
        } else {
          _failed = true;
          _offline = _isOfflineError(error);
        }
      });
    }
  }

  void _onSearchChanged(String raw) {
    _debounce?.cancel();
    final String query = raw.trim();
    if (query.isEmpty) {
      setState(() {
        _searching = false;
        _searchRan = false;
        _suggestions = const <PublicProfile>[];
      });
      return;
    }
    setState(() {
      _searching = true;
      _searchRan = false;
    });
    _debounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_runSearch(query));
    });
  }

  Future<void> _runSearch(String query) async {
    try {
      final List<PublicProfile> list = await ref
          .read(publicProfileServiceProvider)
          .searchPublicProfiles(query);
      if (!mounted || _searchCtrl.text.trim() != query) return;
      setState(() {
        _suggestions = list;
        _searching = false;
        _searchRan = true;
      });
    } on Object {
      if (!mounted || _searchCtrl.text.trim() != query) return;
      setState(() {
        _suggestions = const <PublicProfile>[];
        _searching = false;
        _searchRan = true;
      });
    }
  }

  void _openProfile(PublicProfile profile) {
    unawaited(_saveRecent(profile.username));
    _searchFocus.unfocus();
    setState(() => _suggestions = const <PublicProfile>[]);
    context.push('/u/${profile.uid}');
  }

  /// Long-pressing any leaderboard card offers «إبلاغ» for that user. The
  /// badge chip keeps its own long-press that shows the badge definition.
  Future<void> _reportProfile(PublicProfile profile) async {
    final AppUser user =
        ref.read(authControllerProvider).asData?.value ?? const AppUser.guest();
    if (user.isGuest || profile.uid == user.id) return;
    if (profile.username.trim().isEmpty) return;
    final String? action = await AppSheets.raw<String>(
      context,
      builder: (BuildContext context) => _ProfileOptionsSheet(
        username: profile.username,
      ),
    );
    if (action != 'report' || !mounted) return;
    await showUserReportSheet(context, username: profile.username);
  }

  String _formatValue(BuildContext context, PublicProfile profile) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppNumbers numbers = appNumbersOf(context);
    if (_metric == LeaderboardMetric.episodes) {
      final int episodes = _period == LeaderboardPeriod.weekly
          ? profile.weeklyEpisodes
          : profile.totalEpisodes;
      return numbers.integer(episodes);
    }
    final int seconds = _period == LeaderboardPeriod.weekly
        ? profile.weeklySeconds
        : profile.totalSeconds;
    if (seconds < 3600) {
      return numbers.text(l10n.durationMinutesShort((seconds / 60).round()));
    }
    return numbers.text(l10n.durationHoursShort((seconds / 3600).floor()));
  }

  String _countdown(AppLocalizations l10n, AppNumbers numbers) {
    final Duration remaining = untilNextWeek(DateTime.now().toUtc());
    final int totalMinutes = remaining.inMinutes;
    final int days = totalMinutes ~/ (24 * 60);
    final int hours = (totalMinutes % (24 * 60)) ~/ 60;
    final int minutes = totalMinutes % 60;
    if (days > 0) {
      return numbers.text(
        '${l10n.durationHoursShort(days * 24 + hours)} '
        '${l10n.durationMinutesShort(minutes)}',
      );
    }
    if (hours > 0) {
      return numbers.text(
        '${l10n.durationHoursShort(hours)} '
        '${l10n.durationMinutesShort(minutes)}',
      );
    }
    return numbers.text(l10n.durationMinutesShort(minutes));
  }

  bool _isAdminProfile(PublicProfile profile, Set<String>? adminUids) {
    if (adminUids == null) return profile.isAdmin;
    return adminUids.contains(profile.uid);
  }

  List<String> _badgesOf(
    PublicProfile profile,
    Map<String, List<String>> liveBadges,
  ) {
    if (liveBadges.containsKey(profile.uid)) return liveBadges[profile.uid]!;
    return profile.badges;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppUser user =
        ref.watch(authControllerProvider).asData?.value ?? const AppUser.guest();
    final Set<String>? adminUids = ref.watch(adminUidSetProvider).asData?.value;
    final Map<String, List<String>> liveBadges =
        ref.watch(allUserBadgesProvider).asData?.value ??
        const <String, List<String>>{};

    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.settings),
        ),
        title: Text(l10n.publicLeaderboardTitle),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.leaderboardOpenStats,
            onPressed: () => context.push(AppRoutes.watchStats),
            icon: const Icon(AppIcons.chartBar),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: user.isGuest
            ? Center(
                child: AppEmptyState(
                  icon: AppIcons.star,
                  message: l10n.leaderboardSignInRequired,
                  actionLabel: l10n.signInAction,
                  onAction: () => context.push(AppRoutes.signIn),
                ),
              )
            : LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  return Align(
                    alignment: AlignmentDirectional.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSizes.maxContentWidth,
                      ),
                      child: Column(
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              AppSpacing.md,
                              AppSpacing.sm,
                              AppSpacing.md,
                              0,
                            ),
                            child: Column(
                              children: <Widget>[
                                _searchBar(context, l10n),
                                const SizedBox(height: AppSpacing.sm),
                                _Toggle<LeaderboardMetric>(
                                  selected: _metric,
                                  options: <_ToggleOption<LeaderboardMetric>>[
                                    _ToggleOption<LeaderboardMetric>(
                                      value: LeaderboardMetric.hours,
                                      label: l10n.leaderboardHoursTab,
                                    ),
                                    _ToggleOption<LeaderboardMetric>(
                                      value: LeaderboardMetric.episodes,
                                      label: l10n.leaderboardEpisodesTab,
                                    ),
                                  ],
                                  onChanged: (LeaderboardMetric value) {
                                    if (value == _metric) return;
                                    setState(() {
                                      _metric = value;
                                      _entries = const <LeaderboardEntry>[];
                                      _refreshFailed = false;
                                    });
                                    unawaited(_load());
                                  },
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                _Toggle<LeaderboardPeriod>(
                                  selected: _period,
                                  options: <_ToggleOption<LeaderboardPeriod>>[
                                    _ToggleOption<LeaderboardPeriod>(
                                      value: LeaderboardPeriod.weekly,
                                      label: l10n.leaderboardWeekly,
                                    ),
                                    _ToggleOption<LeaderboardPeriod>(
                                      value: LeaderboardPeriod.allTime,
                                      label: l10n.leaderboardAllTime,
                                    ),
                                  ],
                                  onChanged: (LeaderboardPeriod value) {
                                    if (value == _period) return;
                                    setState(() {
                                      _period = value;
                                      _entries = const <LeaderboardEntry>[];
                                      _refreshFailed = false;
                                    });
                                    unawaited(_load());
                                  },
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Icon(
                                      AppIcons.clock,
                                      size: 15,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: AppSpacing.xxs),
                                    Flexible(
                                      child: Text(
                                        l10n.leaderboardResetsIn(
                                          _countdown(
                                            l10n,
                                            appNumbersOf(context),
                                          ),
                                        ),
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: _searchCtrl.text.trim().isNotEmpty
                                ? _searchBody(context, l10n)
                                : _body(
                                    context,
                                    l10n,
                                    adminUids,
                                    liveBadges,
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

  Widget _searchBar(BuildContext context, AppLocalizations l10n) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return TextField(
      controller: _searchCtrl,
      focusNode: _searchFocus,
      textInputAction: TextInputAction.search,
      textDirection: TextDirection.ltr,
      onChanged: _onSearchChanged,
      decoration: InputDecoration(
        hintText: l10n.leaderboardSearchHint,
        hintTextDirection: Directionality.of(context),
        prefixIcon: const Icon(AppIcons.magnifyingGlass, size: 20),
        suffixIcon: _searchCtrl.text.isEmpty
            ? null
            : IconButton(
                tooltip: l10n.leaderboardSearchClear,
                onPressed: () {
                  _searchCtrl.clear();
                  _onSearchChanged('');
                },
                icon: const Icon(AppIcons.x, size: 18),
              ),
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 12,
        ),
        border: const OutlineInputBorder(
          borderRadius: AppRadii.pillShape,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.pillShape,
          borderSide: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.pillShape,
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
      ),
    );
  }

  Widget _searchBody(BuildContext context, AppLocalizations l10n) {
    final ThemeData theme = Theme.of(context);
    if (_searching) {
      return Skeletonizer(
        child: ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: 5,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (_, _) => const _SuggestionSkeleton(),
        ),
      );
    }
    if (_searchRan && _suggestions.isEmpty) {
      return Center(
        child: AppEmptyState(
          icon: AppIcons.magnifyingGlass,
          message: l10n.leaderboardSearchNoResults,
        ),
      );
    }
    if (_suggestions.isEmpty) return const SizedBox.shrink();
    return ListView.separated(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xxl,
      ),
      itemCount: _suggestions.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
      itemBuilder: (BuildContext context, int index) {
        final PublicProfile profile = _suggestions[index];
        return Material(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: AppRadii.largeShape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _openProfile(profile),
            onLongPress: () => _reportProfile(profile),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  AdminAvatar(
                    avatarUrl: profile.avatar.isEmpty ? null : profile.avatar,
                    displayName: profile.displayName,
                    isAdmin: profile.isAdmin,
                    size: 40,
                    avatarFrame: profile.avatarFrame,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        CosmeticNameRow(
                          username: profile.username,
                          isAdmin: profile.isAdmin,
                          nameColor: profile.nameColor,
                          title: profile.title,
                          pinnedBadge: profile.pinnedBadge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          mainAxisAlignment: MainAxisAlignment.start,
                          textAlign: TextAlign.start,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (profile.badges.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: <Widget>[
                                for (final String badge in profile.badges)
                                  UserBadgeChip(badgeId: badge, compact: true),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    AppIcons.caretRight,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _body(
    BuildContext context,
    AppLocalizations l10n,
    Set<String>? adminUids,
    Map<String, List<String>> liveBadges,
  ) {
    if (_loading && _entries.isEmpty) {
      return Skeletonizer(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: const <Widget>[
            _PodiumSkeleton(),
            SizedBox(height: AppSpacing.md),
            _RowSkeleton(),
            SizedBox(height: AppSpacing.xs),
            _RowSkeleton(),
            SizedBox(height: AppSpacing.xs),
            _RowSkeleton(),
            SizedBox(height: AppSpacing.xs),
            _RowSkeleton(),
          ],
        ),
      );
    }
    if (_failed) {
      return RefreshIndicator(
        onRefresh: () => _load(forceRefresh: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: <Widget>[
            AppErrorState(
              icon: _offline ? AppIcons.wifiSlash : AppIcons.warningCircle,
              message: _offline ? l10n.leaderboardOffline : l10n.errorLoad,
              retryLabel: l10n.retry,
              onRetry: () => unawaited(_load(forceRefresh: true)),
            ),
          ],
        ),
      );
    }
    final List<LeaderboardEntry> top = _entries.take(3).toList();
    final List<LeaderboardEntry> rest = _entries.skip(3).toList();
    return RefreshIndicator(
      onRefresh: () => _load(forceRefresh: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.xl,
        ),
        children: <Widget>[
          if (_refreshFailed) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: AppRadii.mediumShape,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        AppIcons.wifiSlash,
                        size: 15,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          l10n.leaderboardCachedNotice,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      TextButton(
                        onPressed: () => unawaited(_load(forceRefresh: true)),
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (_entries.isEmpty)
            AppEmptyState(icon: AppIcons.star, message: l10n.leaderboardEmpty)
          else ...<Widget>[
            if (top.length == 3)
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: _podiumCard(
                      context,
                      top[1],
                      2,
                      adminUids,
                      liveBadges,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _podiumCard(
                      context,
                      top[0],
                      1,
                      adminUids,
                      liveBadges,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _podiumCard(
                      context,
                      top[2],
                      3,
                      adminUids,
                      liveBadges,
                    ),
                  ),
                ],
              )
            else
              for (final LeaderboardEntry entry in top)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: _rankRow(context, entry, adminUids, liveBadges),
                ),
            if (rest.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              for (final LeaderboardEntry entry in rest)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: _rankRow(context, entry, adminUids, liveBadges),
                ),
            ],
            if (_entries.length < 10) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.leaderboardFewerThanTen,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (_recentSearches.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.xl),
              _recentBlock(context, l10n),
            ],
          ],
        ],
      ),
    );
  }

  Widget _recentBlock(BuildContext context, AppLocalizations l10n) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.leaderboardSearchRecent,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: () => unawaited(_clearRecent()),
              child: Text(l10n.leaderboardSearchClear),
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            for (final String name in _recentSearches)
              ActionChip(
                label: Text('@$name', textDirection: TextDirection.ltr),
                onPressed: () {
                  _searchCtrl.text = '@$name';
                  _searchCtrl.selection = TextSelection.collapsed(
                    offset: _searchCtrl.text.length,
                  );
                  _onSearchChanged(_searchCtrl.text);
                },
              ),
          ],
        ),
      ],
    );
  }

  Color _podiumColor(int place) => switch (place) {
    1 => AppColors.podiumGold,
    2 => AppColors.podiumSilver,
    _ => AppColors.podiumBronze,
  };

  Widget _podiumCard(
    BuildContext context,
    LeaderboardEntry entry,
    int place,
    Set<String>? adminUids,
    Map<String, List<String>> liveBadges,
  ) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color accent = _podiumColor(place);
    final bool first = place == 1;
    final PublicProfile profile = entry.profile;
    final bool isAdmin = _isAdminProfile(profile, adminUids);
    final List<String> badges = _badgesOf(profile, liveBadges);
    return LeaderboardCardFrame(
      frameId: profile.leaderboardFrame,
      child: Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: AppRadii.largeShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/u/${profile.uid}'),
        onLongPress: () => _reportProfile(profile),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: AppRadii.largeShape,
            border: Border.all(
              color: accent.withValues(alpha: 0.55),
              width: 1.2,
            ),
          ),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.xs,
              first ? AppSpacing.md : AppSpacing.sm,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    appNumbersOf(context).integer(place),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: AppColors.mediaScrim,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                AdminAvatar(
                  avatarUrl: profile.avatar.isEmpty ? null : profile.avatar,
                  displayName: profile.displayName,
                  isAdmin: isAdmin,
                  size: first ? 64 : 54,
                  avatarFrame: profile.avatarFrame,
                ),
                const SizedBox(height: AppSpacing.xs),
                CosmeticNameRow(
                  username: profile.username,
                  isAdmin: isAdmin,
                  nameColor: profile.nameColor,
                  title: profile.title,
                  pinnedBadge: profile.pinnedBadge,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatValue(context, profile),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (badges.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 4,
                      runSpacing: 4,
                      children: <Widget>[
                        for (final String badge in badges)
                          UserBadgeChip(badgeId: badge, compact: true),
                      ],
                    ),
                  ),
                _genres(context, profile.topGenres, center: true),
                _movement(context, entry),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }

  Widget _rankRow(
    BuildContext context,
    LeaderboardEntry entry,
    Set<String>? adminUids,
    Map<String, List<String>> liveBadges,
  ) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final PublicProfile profile = entry.profile;
    final bool isAdmin = _isAdminProfile(profile, adminUids);
    final List<String> badges = _badgesOf(profile, liveBadges);
    return LeaderboardCardFrame(
      frameId: profile.leaderboardFrame,
      child: Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: AppRadii.largeShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/u/${profile.uid}'),
        onLongPress: () => _reportProfile(profile),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.sm,
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.ironBadge,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  appNumbersOf(context).integer(entry.rank),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.mediaWhite,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AdminAvatar(
                avatarUrl: profile.avatar.isEmpty ? null : profile.avatar,
                displayName: profile.displayName,
                isAdmin: isAdmin,
                size: 42,
                avatarFrame: profile.avatarFrame,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    CosmeticNameRow(
                      username: profile.username,
                      isAdmin: isAdmin,
                      nameColor: profile.nameColor,
                      title: profile.title,
                      pinnedBadge: profile.pinnedBadge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      mainAxisAlignment: MainAxisAlignment.start,
                      textAlign: TextAlign.start,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (badges.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: <Widget>[
                            for (final String badge in badges)
                              UserBadgeChip(badgeId: badge, compact: true),
                          ],
                        ),
                      ),
                    _genres(context, profile.topGenres, center: false),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    _formatValue(context, profile),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  _movement(context, entry),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _genres(
    BuildContext context,
    List<String> genres, {
    required bool center,
  }) {
    if (genres.isEmpty) return const SizedBox.shrink();
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        alignment: center ? WrapAlignment.center : WrapAlignment.start,
        spacing: 4,
        runSpacing: 4,
        children: <Widget>[
          for (final String genre in genres.take(3))
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: AppRadii.pillShape,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  genre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _movement(BuildContext context, LeaderboardEntry entry) {
    if (entry.movement == RankMovement.none ||
        entry.movement == RankMovement.same) {
      return const SizedBox.shrink();
    }
    final AppSemanticColors semantic = AppSemanticColors.of(context);
    final bool up = entry.movement == RankMovement.up;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Icon(
        up ? AppIcons.arrowUp : AppIcons.arrowCircleDown,
        size: 15,
        color: up ? semantic.success : semantic.error,
      ),
    );
  }
}

class _SuggestionSkeleton extends StatelessWidget {
  const _SuggestionSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: <Widget>[
        Bone.circle(size: 40),
        SizedBox(width: AppSpacing.sm),
        Expanded(child: Bone.text(width: 120)),
      ],
    );
  }
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Bone.circle(size: 42),
          SizedBox(width: AppSpacing.sm),
          Expanded(child: Bone.text(width: 140)),
          SizedBox(width: AppSpacing.sm),
          Bone(width: 48, height: 16),
        ],
      ),
    );
  }
}

class _PodiumSkeleton extends StatelessWidget {
  const _PodiumSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(child: Bone(width: 80, height: 150)),
        SizedBox(width: AppSpacing.xs),
        Expanded(child: Bone(width: 80, height: 180)),
        SizedBox(width: AppSpacing.xs),
        Expanded(child: Bone(width: 80, height: 130)),
      ],
    );
  }
}

class _ToggleOption<T> {
  const _ToggleOption({required this.value, required this.label});

  final T value;
  final String label;
}

class _Toggle<T> extends StatelessWidget {
  const _Toggle({
    required this.selected,
    required this.options,
    required this.onChanged,
  });

  final T selected;
  final List<_ToggleOption<T>> options;
  final ValueChanged<T> onChanged;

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
        padding: const EdgeInsets.all(3),
        child: Row(
          children: <Widget>[
            for (final _ToggleOption<T> option in options)
              Expanded(
                child: Semantics(
                  selected: option.value == selected,
                  button: true,
                  child: InkWell(
                    borderRadius: AppRadii.pillShape,
                    onTap: () => onChanged(option.value),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: option.value == selected
                            ? scheme.primary
                            : AppColors.transparent,
                        borderRadius: AppRadii.pillShape,
                      ),
                      child: Text(
                        option.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: option.value == selected
                              ? scheme.onPrimary
                              : scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Options shown on a long-press of a leaderboard card. Kept to one clear
/// action so the report sheet stays one tap away.
class _ProfileOptionsSheet extends StatelessWidget {
  const _ProfileOptionsSheet({required this.username});

  final String username;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '@$username',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          ListTile(
            key: const ValueKey<String>('leaderboard-report-option'),
            leading: Icon(AppIcons.flag, color: theme.colorScheme.error),
            title: Text(
              l10n.reportUserAction,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadii.largeShape,
            ),
            onTap: () => Navigator.of(context).pop('report'),
          ),
        ],
      ),
    );
  }
}
