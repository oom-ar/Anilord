import 'dart:async';

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/public_profile/data/public_profile_providers.dart';
import 'package:anilord/features/public_profile/data/public_profile_service.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
import 'package:anilord/features/public_profile/domain/week_key.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
  List<LeaderboardEntry> _entries = const <LeaderboardEntry>[];
  String _loadedWeekKey = currentWeekKey(DateTime.now().toUtc());
  Timer? _timer;

  @override
  void initState() {
    super.initState();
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
    super.dispose();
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
    if (mounted) {
      setState(() {
        _loading = _entries.isEmpty;
        _failed = false;
        _offline = false;
      });
    }
    try {
      final LeaderboardLoadResult? result = await ref
          .read(publicProfileServiceProvider)
          .loadLeaderboard(
            currentUid: user.id,
            metric: metric,
            period: period,
            forceRefresh: forceRefresh,
          );
      if (!mounted || metric != _metric || period != _period) return;
      setState(() {
        _entries = result?.entries ?? const <LeaderboardEntry>[];
        _loadedWeekKey = result?.weekKey ?? currentWeekKey(DateTime.now().toUtc());
        _loading = false;
        _failed = false;
        _offline = false;
      });
    } on Object catch (error) {
      if (!mounted || metric != _metric || period != _period) return;
      setState(() {
        _loading = false;
        _failed = true;
        _offline = _isOfflineError(error);
      });
    }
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

  bool _isAdminProfile(PublicProfile profile) {
    final Set<String>? adminUids = ref
        .read(adminUidSetProvider)
        .asData
        ?.value;
    if (adminUids == null) return profile.isAdmin;
    return adminUids.contains(profile.uid);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppUser user =
        ref.watch(authControllerProvider).asData?.value ?? const AppUser.guest();
    ref.watch(adminUidSetProvider);
    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.settings),
        ),
        title: Text(l10n.publicLeaderboardTitle),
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
                                    });
                                    unawaited(_load());
                                  },
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Icon(
                                      AppIcons.clock,
                                      size: 16,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: AppSpacing.xxs),
                                    Text(
                                      l10n.leaderboardResetsIn(
                                        _countdown(
                                          l10n,
                                          appNumbersOf(context),
                                        ),
                                      ),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Expanded(child: _body(context, l10n)),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n) {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.4),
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
    if (_entries.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(forceRefresh: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: <Widget>[
            AppEmptyState(
              icon: AppIcons.star,
              message: l10n.leaderboardEmpty,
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
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xl,
        ),
        children: <Widget>[
          if (top.length == 3)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(child: _podiumCard(context, top[1], 2)),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: _podiumCard(context, top[0], 1)),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: _podiumCard(context, top[2], 3)),
              ],
            )
          else
            for (final LeaderboardEntry entry in top)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: _rankRow(context, entry),
              ),
          for (final LeaderboardEntry entry in rest)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: _rankRow(context, entry),
            ),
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
        ],
      ),
    );
  }

  Color _podiumColor(int place) => switch (place) {
    1 => AppColors.podiumGold,
    2 => AppColors.podiumSilver,
    _ => AppColors.podiumBronze,
  };

  Widget _podiumCard(BuildContext context, LeaderboardEntry entry, int place) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color accent = _podiumColor(place);
    final bool first = place == 1;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: AppRadii.largeShape,
        border: Border.all(color: accent.withValues(alpha: 0.6), width: 1.2),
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
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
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
              avatarUrl: entry.profile.avatar.isEmpty
                  ? null
                  : entry.profile.avatar,
              displayName: entry.profile.displayName,
              isAdmin: _isAdminProfile(entry.profile),
              size: first ? 64 : 54,
            ),
            const SizedBox(height: AppSpacing.xs),
            AdminUsername(
              username: entry.profile.username,
              isAdmin: _isAdminProfile(entry.profile),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _formatValue(context, entry.profile),
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            _genres(context, entry.profile.topGenres, center: true),
            _movement(context, entry),
          ],
        ),
      ),
    );
  }

  Widget _rankRow(BuildContext context, LeaderboardEntry entry) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: AppRadii.largeShape,
      ),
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
              avatarUrl: entry.profile.avatar.isEmpty
                  ? null
                  : entry.profile.avatar,
              displayName: entry.profile.displayName,
              isAdmin: _isAdminProfile(entry.profile),
              size: 42,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AdminUsername(
                    username: entry.profile.username,
                    isAdmin: _isAdminProfile(entry.profile),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  _genres(context, entry.profile.topGenres, center: false),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  _formatValue(context, entry.profile),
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
