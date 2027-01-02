import 'dart:async';

import 'package:anilord/core/navigation/focus_policy.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_text_styles.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_card.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/game/data/game_service.dart';
import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:anilord/features/game/domain/game_engine.dart';
import 'package:anilord/features/game/presentation/game_art.dart';
import 'package:anilord/features/game/presentation/task_completion_dialog.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skeletonizer/skeletonizer.dart';

bool _isArabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

/// The game hub: wallet header, tasks tab and shop tab.
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

enum _ShopSort { newest, priceLow, priceHigh, rarity }

class _GameScreenState extends ConsumerState<GameScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  Timer? _tick;
  DateTime _now = DateTime.now();
  TaskSection _section = TaskSection.daily;
  ShopKind _kind = ShopKind.frame;
  _ShopSort _sort = _ShopSort.newest;
  bool _affordableOnly = false;
  bool _completionBusy = false;
  bool _claimAllBusy = false;

  /// Claim ids with a request in flight, so repeated taps send one request.
  final Set<String> _claiming = <String>{};

  /// Claims shown at once in the UI before the server snapshots arrive.
  final Map<String, _OptimisticClaim> _optimistic =
      <String, _OptimisticClaim>{};

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this)..addListener(_onTab);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  void _onTab() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _tick?.cancel();
    _tabs.removeListener(_onTab);
    _tabs.dispose();
    super.dispose();
  }

  AppUser? _user(WidgetRef ref) {
    final AppUser? user = ref.watch(authControllerProvider).asData?.value;
    if (user == null || user.isGuest) return null;
    return user;
  }

  ToastKey _claimErrorKey(Object error, AppUser user) {
    if (error is GameAlreadyClaimed) return ToastKey.gameAlreadyClaimed;
    if (error is FirebaseException) {
      if (error.code == 'unavailable' ||
          error.code == 'deadline-exceeded' ||
          error.code == 'network-request-failed') {
        return ToastKey.errorOffline;
      }
      if (error.code == 'permission-denied') {
        if (!user.emailVerified) return ToastKey.gameVerifyEmail;
        return ToastKey.actionFailed;
      }
      if (error.code == 'resource-exhausted') return ToastKey.gameDailyLimit;
    }
    final String text = error.toString();
    if (text.contains('unavailable') || text.contains('SocketException')) {
      return ToastKey.errorOffline;
    }
    return ToastKey.actionFailed;
  }

  Future<bool> _claim(AppUser user, TaskProgress p) async {
    final String claimId = p.claimId;
    if (_claiming.contains(claimId)) return false;
    final int balance =
        ref.read(gameWalletProvider).asData?.value.balance ?? 0;
    setState(() {
      _claiming.add(claimId);
      _optimistic[claimId] = _OptimisticClaim(
        amount: p.task.reward,
        balanceAtTap: balance,
      );
    });
    try {
      await ref.read(gameServiceProvider).claimTask(
        uid: user.id,
        taskId: p.task.id,
        periodKey: periodKeyFor(p.task.section, _now),
        amount: p.task.reward,
        section: p.task.section.key,
      );
      if (mounted) {
        setState(() => _optimistic[claimId]?.accepted = true);
        AppToast.success(context, const ToastMessage(ToastKey.actionDone));
      }
      return true;
    } on GameAlreadyClaimed {
      if (mounted) setState(() => _optimistic.remove(claimId));
      return true;
    } on Object catch (error) {
      if (mounted) {
        setState(() => _optimistic.remove(claimId));
        AppToast.error(context, ToastMessage(_claimErrorKey(error, user)));
      }
      return false;
    } finally {
      if (mounted) setState(() => _claiming.remove(claimId));
    }
  }

  /// Claims a task from the completion window and reports whether the reward
  /// was taken (an already-claimed receipt counts as success).
  Future<bool> _claimTaskFromPopup(AppUser user, TaskProgress p) =>
      _claim(user, p);

  Future<bool> _claimBadgeFromPopup(AppUser user, GameBadgeDef badge) async {
    final String key = 'badge_${badge.id}';
    if (_claiming.contains(key)) return false;
    setState(() => _claiming.add(key));
    try {
      await ref.read(gameServiceProvider).claimBadge(user.id, badge.id);
      if (mounted) {
        AppToast.success(context, const ToastMessage(ToastKey.actionDone));
      }
      return true;
    } on GameAlreadyClaimed {
      return true;
    } on Object {
      if (mounted) {
        AppToast.error(context, const ToastMessage(ToastKey.actionFailed));
      }
      return false;
    } finally {
      if (mounted) setState(() => _claiming.remove(key));
    }
  }

  /// Shows one grouped completion window for every newly finished task or
  /// badge of its period. Seen keys are stored locally, so each task/badge
  /// period is offered once. It waits while another popup is open or while
  /// this page is not the top route (player, registration or another page).
  Future<void> _maybeShowCompletion(
    AppUser user,
    List<TaskProgress> readyTasks,
    List<GameBadgeDef> eligibleBadges,
    bool ar,
  ) async {
    if (_completionBusy) return;
    if (!mounted) return;
    if (AppPopups.hasOpen) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    if (readyTasks.isEmpty && eligibleBadges.isEmpty) return;
    _completionBusy = true;
    try {
      final SharedPreferences prefs = ref.read(sharedPreferencesProvider);
      // The seen list belongs to this account.
      final String seenKey = 'game.completionSeen.${user.id}';
      final List<String>? stored = prefs.getStringList(seenKey);
      if (stored == null) {
        // First run for this account: remember what is already complete without
        // showing a large popup for old tasks. Only new completions appear.
        final List<String> baseline = <String>{
          for (final TaskProgress p in readyTasks) p.claimId,
          for (final GameBadgeDef b in eligibleBadges) 'badge_${b.id}',
        }.toList();
        await prefs.setStringList(seenKey, baseline);
        return;
      }
      final List<String> seen = stored;
      final List<TaskProgress> freshTasks = readyTasks
          .where((TaskProgress p) => !seen.contains(p.claimId))
          .toList();
      final List<GameBadgeDef> freshBadges = eligibleBadges
          .where((GameBadgeDef b) => !seen.contains('badge_${b.id}'))
          .toList();
      if (freshTasks.isEmpty && freshBadges.isEmpty) return;
      final List<String> nextSeen = <String>{
        ...seen,
        for (final TaskProgress p in freshTasks) p.claimId,
        for (final GameBadgeDef b in freshBadges) 'badge_${b.id}',
      }.toList();
      await prefs.setStringList(seenKey, nextSeen);
      if (!mounted) return;
      if (AppPopups.hasOpen) return;
      if (ModalRoute.of(context)?.isCurrent != true) return;
      await showTaskCompletionDialog(
        context,
        ar: ar,
        tasks: freshTasks,
        badges: freshBadges,
        onClaimTask: (TaskProgress p) => _claimTaskFromPopup(user, p),
        onClaimBadge: (GameBadgeDef b) => _claimBadgeFromPopup(user, b),
      );
    } finally {
      _completionBusy = false;
    }
  }

  Future<void> _claimBonus(AppUser user, int readyDaily) async {
    final String claimId = dailyBonusClaimId(_now);
    if (_claiming.contains(claimId)) return;
    final int balance =
        ref.read(gameWalletProvider).asData?.value.balance ?? 0;
    setState(() {
      _claiming.add(claimId);
      _optimistic[claimId] = _OptimisticClaim(
        amount: kDailyBonusReward,
        balanceAtTap: balance,
      );
    });
    try {
      await ref.read(gameServiceProvider).claimTask(
        uid: user.id,
        taskId: 'dailyBonus',
        periodKey: dayKeyOf(_now),
        amount: kDailyBonusReward,
        section: 'daily',
      );
      if (mounted) {
        setState(() => _optimistic[claimId]?.accepted = true);
        AppToast.success(context, const ToastMessage(ToastKey.actionDone));
      }
    } on GameAlreadyClaimed {
      if (mounted) setState(() => _optimistic.remove(claimId));
    } on Object catch (error) {
      if (mounted) {
        setState(() => _optimistic.remove(claimId));
        AppToast.error(context, ToastMessage(_claimErrorKey(error, user)));
      }
    } finally {
      if (mounted) setState(() => _claiming.remove(claimId));
    }
  }

  Future<void> _claimAll(AppUser user, List<TaskProgress> tasks) async {
    if (_claimAllBusy) return;
    setState(() => _claimAllBusy = true);
    try {
      for (final TaskProgress p in tasks) {
        if (!mounted) break;
        if (!p.claimable) continue;
        await _claim(user, p);
      }
    } finally {
      if (mounted) setState(() => _claimAllBusy = false);
    }
  }

  void _go(TaskAction action) {
    switch (action) {
      case TaskAction.home:
        context.go(AppRoutes.latest);
      case TaskAction.library:
        context.go(AppRoutes.library);
      case TaskAction.explore:
        context.go(AppRoutes.explore);
      case TaskAction.leaderboard:
        context.push(AppRoutes.leaderboard);
      case TaskAction.profile:
        context.push(AppRoutes.profile);
      case TaskAction.shop:
        _tabs.animateTo(1);
      case TaskAction.badges:
        context.push(AppRoutes.gameBadges);
      case TaskAction.account:
        context.push(AppRoutes.profile);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool ar = _isArabic(context);
    final AppUser? user = _user(ref);
    if (user == null) return _GuestGate(ar: ar);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameWallet serverWallet =
        ref.watch(gameWalletProvider).asData?.value ?? const GameWallet();
    final GameStats stats =
        ref.watch(gameStatsProvider).asData?.value ?? const GameStats();
    final Set<String> serverClaims =
        ref.watch(gameClaimsProvider).asData?.value ?? const <String>{};
    // Show an accepted claim and its coins at once, before the listeners
    // deliver the server snapshot; a rejected claim is removed and the
    // balance returns to the server value.
    int displayBalance = serverWallet.balance;
    final Set<String> claims = <String>{...serverClaims};
    final List<String> pruned = <String>[];
    _optimistic.forEach((String id, _OptimisticClaim entry) {
      final bool walletApplied = serverWallet.balance != entry.balanceAtTap;
      if (!walletApplied) displayBalance += entry.amount;
      if (!serverClaims.contains(id) && entry.accepted) claims.add(id);
      if (entry.accepted && walletApplied && serverClaims.contains(id)) {
        pruned.add(id);
      }
    });
    for (final String id in pruned) {
      _optimistic.remove(id);
    }
    final GameWallet wallet = GameWallet(
      balance: displayBalance,
      lifetimeEarned: serverWallet.lifetimeEarned,
      lifetimeSpent: serverWallet.lifetimeSpent,
      earnedToday: serverWallet.earnedToday,
      dayStart: serverWallet.dayStart,
      lastClaimId: serverWallet.lastClaimId,
      lastOrderId: serverWallet.lastOrderId,
    );
    final GameFlags baseFlags =
        ref.watch(gameFlagsProvider).asData?.value ?? const GameFlags();
    final GameEquipped equipped =
        ref.watch(gameEquippedProvider).asData?.value ?? const GameEquipped();
    final Set<String> badges =
        ref.watch(gameBadgesProvider).asData?.value ?? const <String>{};
    final Set<String> owned =
        ref.watch(gameOwnedProvider).asData?.value ?? const <String>{};
    final GameFlags flags = GameFlags(
      hasAvatar: baseFlags.hasAvatar,
      hasCover: baseFlags.hasCover,
      hasBio: baseFlags.hasBio,
      hasFrame: equipped.avatarFrame.isNotEmpty,
    );
    final List<TaskProgress> progress = buildTaskProgress(
      stats: stats,
      claimedIds: claims,
      now: _now,
      flags: flags,
    );
    final int ready = readyTaskCount(progress) +
        (badgesEligible(stats, _now, badges) ? 1 : 0);
    final bool bonusClaimed = claims.contains(dailyBonusClaimId(_now));
    final int dailyDone = dailyCompletedCount(progress: progress, now: _now);
    final bool bonusReady = dailyDone >= _dailyCount && !bonusClaimed;
    final bool gameDataReady =
        ref.watch(gameStatsProvider).hasValue &&
        ref.watch(gameClaimsProvider).hasValue &&
        ref.watch(gameBadgesProvider).hasValue;
    final List<TaskProgress> readyTasks = progress
        .where((TaskProgress p) => p.claimable)
        .toList(growable: false);
    final List<GameBadgeDef> eligibleBadges = <GameBadgeDef>[
      for (final GameBadgeDef badge in kGameBadges)
        if (!badges.contains(badge.id) &&
            badgeProgressValue(badge, stats, _now) >= badge.target)
          badge,
    ];
    if (gameDataReady) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          _maybeShowCompletion(user, readyTasks, eligibleBadges, ar),
        );
      });
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: <Widget>[
          SliverAppBar(
            pinned: true,
            expandedHeight: 176,
            backgroundColor: scheme.surface,
            surfaceTintColor: AppColors.transparent,
            leading: const AppBackButton(close: true),
            title: Text(
              ar ? 'المهام والمتجر' : 'Tasks & Shop',
              style: theme.textTheme.titleMedium,
            ),
            actions: <Widget>[
              AppIconButton(
                icon: AppIcons.identificationBadge,
                tooltip: ar ? 'خزانة الشارات' : 'Badge closet',
                onPressed: () => context.push(AppRoutes.gameBadges),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  MediaQuery.paddingOf(context).top + 64,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: _WalletCard(
                  ar: ar,
                  wallet: wallet,
                  readyCount: ready + (bonusReady ? 1 : 0),
                  onLedger: () => _openLedger(context, ar),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: TabBar(
                controller: _tabs,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: AppColors.transparent,
                indicator: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: AppRadii.pillShape,
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.35),
                  ),
                ),
                labelColor: scheme.primary,
                unselectedLabelColor: scheme.onSurfaceVariant,
                labelStyle: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                tabs: <Widget>[
                  Tab(
                    height: 42,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          const Icon(AppIcons.listChecks, size: 18),
                          const SizedBox(width: AppSpacing.xs),
                          Text(ar ? 'المهام' : 'Tasks'),
                          if (ready > 0) ...<Widget>[
                            const SizedBox(width: 6),
                            _CountDot(count: ready),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Tab(
                    height: 42,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          const Icon(AppIcons.sparkle, size: 18),
                          const SizedBox(width: AppSpacing.xs),
                          Text(ar ? 'المتجر' : 'Shop'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _tabs.index == 0
                ? _TasksTab(
                    ar: ar,
                    now: _now,
                    progress: progress,
                    stats: stats,
                    section: _section,
                    onSection: (TaskSection s) => setState(() => _section = s),
                    dailyDone: dailyDone,
                    dailyTotal: _dailyCount,
                    bonusClaimed: bonusClaimed,
                    bonusReady: bonusReady,
                    claiming: _claiming,
                    claimAllBusy: _claimAllBusy,
                    onClaim: (TaskProgress p) => _claim(user, p),
                    onClaimAll: () => unawaited(_claimAll(user, progress)),
                    onClaimBonus: () => _claimBonus(user, dailyDone),
                    onOpen: (TaskProgress p) => _openTask(context, ar, user, p),
                  )
                : _ShopTab(
                    ar: ar,
                    now: _now,
                    wallet: wallet,
                    owned: owned,
                    equipped: equipped,
                    kind: _kind,
                    sort: _sort,
                    affordableOnly: _affordableOnly,
                    onKind: (ShopKind k) => setState(() => _kind = k),
                    onSort: (_ShopSort s) => setState(() => _sort = s),
                    onAffordable: (bool v) =>
                        setState(() => _affordableOnly = v),
                    onItem: (ShopItemDef item) =>
                        _openItem(context, ar, user, item),
                    onInventory: () => _openInventory(context, ar, user),
                  ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
        ],
      ),
    );
  }

  Future<void> _openLedger(BuildContext context, bool ar) {
    return AppSheets.show<void>(
      context,
      title: ar ? 'سجل العملات' : 'Coin history',
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? _) {
            final AsyncValue<List<GameLedgerEntry>> ledger = ref.watch(
              gameLedgerProvider,
            );
            return ledger.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (Object e, StackTrace _) => AppErrorState(
                icon: AppIcons.warningCircle,
                message: ar ? 'تعذر تحميل السجل.' : 'Could not load history.',
                retryLabel: ar ? 'إعادة' : 'Retry',
                onRetry: () => ref.invalidate(gameLedgerProvider),
              ),
              data: (List<GameLedgerEntry> entries) {
                if (entries.isEmpty) {
                  return AppEmptyState(
                    icon: AppIcons.clock,
                    message: ar
                        ? 'لا توجد حركات بعد. استلم مهمة لتظهر هنا.'
                        : 'No movements yet. Claim a task to see it here.',
                  );
                }
                return Column(
                  children: <Widget>[
                    for (final GameLedgerEntry e in entries)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          e.isEarn ? AppIcons.arrowCircleDown : AppIcons.export,
                          color: e.isEarn
                              ? AppSemanticColors.of(context).success
                              : AppSemanticColors.of(context).warning,
                        ),
                        title: Text(_ledgerLabel(e.label, ar)),
                        subtitle: e.at == null
                            ? null
                            : Text(_formatDate(e.at!, ar)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const AppCoinMark(size: 16),
                            const SizedBox(width: 4),
                            Text(
                              '${e.isEarn ? '+' : '-'}${formatCoins(e.amount)}',
                              style: AppTextStyles.numeric(
                                Theme.of(context).textTheme.labelLarge,
                              ).copyWith(
                                color: e.isEarn
                                    ? AppSemanticColors.of(context).success
                                    : AppSemanticColors.of(context).warning,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _openTask(
    BuildContext context,
    bool ar,
    AppUser user,
    TaskProgress p,
  ) async {
    await AppSheets.show<void>(
      context,
      title: taskName(p.task, ar),
      subtitle: sectionLabel(p.task.section, ar),
      body: Builder(
        builder: (BuildContext sheetContext) {
          final ThemeData theme = Theme.of(sheetContext);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  taskDescription(p.task, ar),
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                ),
                const SizedBox(height: AppSpacing.md),
                AppProgressBar(
                  value: p.ratio,
                  label: '${p.clamped}/${p.target}',
                  trailing: formatCoins(p.task.reward),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    AppTierChip(
                      label: difficultyLabel(p.task.difficulty, ar),
                      color: theme.colorScheme.onSurfaceVariant,
                    ),

                  ],
                ),
              ],
            ),
          );
        },
      ),
      footer: Row(
        children: <Widget>[
          Expanded(
            child: AppButton(
              label: ar ? 'اذهب' : 'Go',
              variant: AppButtonVariant.secondary,
              icon: AppIcons.arrowRight,
              onPressed: () {
                Navigator.of(context, rootNavigator: true).pop();
                _go(p.task.action);
              },
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _TaskClaimButton(
              ar: ar,
              progress: p,
              onClaim: () => _claim(user, p),
              onDone: () => Navigator.of(context, rootNavigator: true).pop(),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openItem(
    BuildContext context,
    bool ar,
    AppUser user,
    ShopItemDef item,
  ) {
    return AppSheets.show<void>(
      context,
      title: itemName(item, ar),
      subtitle: '${kindLabel(item.kind, ar)} · ${rarityLabel(item.rarity, ar)}',
      body: _ItemPreviewSheet(
        ar: ar,
        item: item,
        user: user,
        now: _now,
      ),
    );
  }

  Future<void> _openInventory(BuildContext context, bool ar, AppUser user) {
    return AppSheets.show<void>(
      context,
      title: ar ? 'مقتنياتي' : 'My items',
      body: Consumer(
        builder: (BuildContext context, WidgetRef ref, Widget? _) {
          final Set<String> owned =
              ref.watch(gameOwnedProvider).asData?.value ?? const <String>{};
          final GameEquipped equipped =
              ref.watch(gameEquippedProvider).asData?.value ??
              const GameEquipped();
          if (owned.isEmpty) {
            return AppEmptyState(
              icon: AppIcons.sparkle,
              message: ar
                  ? 'لم تشترِ شيئاً بعد. تصفح المتجر.'
                  : 'You have not bought anything yet. Browse the shop.',
            );
          }
          final List<ShopKind> kinds = <ShopKind>[
            for (final ShopKind kind in ShopKind.values)
              if (kShopItems.any(
                (ShopItemDef i) => i.kind == kind && owned.contains(i.id),
              ))
                kind,
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final ShopKind kind in kinds) ...<Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.xs,
                  ),
                  child: Text(
                    kindLabel(kind, ar),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      for (final ShopItemDef item in kShopItems)
                        if (item.kind == kind && owned.contains(item.id))
                          _InventoryChip(
                            ar: ar,
                            item: item,
                            equipped: slotForKind(kind) != null &&
                                equipped.valueFor(slotForKind(kind)!) ==
                                    item.id,
                            onToggle: () async {
                              final GameProfileField? slot = slotForKind(kind);
                              if (slot == null) return;
                              final bool active =
                                  equipped.valueFor(slot) == item.id;
                              try {
                                await ref
                                    .read(gameServiceProvider)
                                    .equip(
                                      uid: user.id,
                                      field: slot,
                                      value: active ? '' : item.id,
                                    );
                              } on Object {
                                if (context.mounted) {
                                  AppToast.error(
                                    context,
                                    const ToastMessage(ToastKey.actionFailed),
                                  );
                                }
                              }
                            },
                          ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

const int _dailyCount =
    29; // daily tasks defined in kTasks (kept in sync by the unit tests).

class _GuestGate extends StatelessWidget {
  const _GuestGate({required this.ar});

  final bool ar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const AppBackButton(close: true)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AppEmptyState(
              icon: AppIcons.identificationBadge,
              message: ar
                  ? 'المهام والعملات والمتجر تحتاج حساباً. سجّل الدخول لتبدأ جمع العملات.'
                  : 'Tasks, coins and the shop need an account. Sign in to start earning.',
            ),
            AppButton(
              label: ar ? 'تسجيل الدخول' : 'Sign in',
              icon: AppIcons.user,
              onPressed: () => context.push(AppRoutes.signIn),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountDot extends StatelessWidget {
  const _CountDot({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: const BoxDecoration(
        color: AppColors.updateDot,
        borderRadius: AppRadii.pillShape,
      ),
      child: Text(
        '$count',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.mediaWhite,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.ar,
    required this.wallet,
    required this.readyCount,
    required this.onLedger,
  });

  final bool ar;
  final GameWallet wallet;
  final int readyCount;
  final VoidCallback onLedger;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return AppCard(
      highlighted: readyCount > 0,
      child: Row(
        children: <Widget>[
          const AppCoinMark(size: 34),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        ar ? 'المحفظة' : 'Wallet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (readyCount > 0) ...<Widget>[
                      const SizedBox(width: 6),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.updateDot,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: wallet.balance.toDouble()),
                  duration: const Duration(milliseconds: 500),
                  curve: AppCurves.standard,
                  builder: (BuildContext context, double value, Widget? _) {
                    return Text(
                      formatCoins(value.round()),
                      style: AppTextStyles.numeric(
                        theme.textTheme.headlineSmall,
                      ).copyWith(fontWeight: FontWeight.w700),
                    );
                  },
                ),
              ],
            ),
          ),
          AppButton(
            label: ar ? 'السجل' : 'History',
            icon: AppIcons.clock,
            compact: true,
            variant: AppButtonVariant.secondary,
            onPressed: onLedger,
          ),
        ],
      ),
    );
  }
}

class _TasksTab extends StatelessWidget {
  const _TasksTab({
    required this.ar,
    required this.now,
    required this.progress,
    required this.stats,
    required this.section,
    required this.onSection,
    required this.dailyDone,
    required this.dailyTotal,
    required this.bonusClaimed,
    required this.bonusReady,
    required this.claiming,
    required this.claimAllBusy,
    required this.onClaim,
    required this.onClaimAll,
    required this.onClaimBonus,
    required this.onOpen,
  });

  final bool ar;
  final DateTime now;
  final List<TaskProgress> progress;
  final GameStats stats;
  final TaskSection section;
  final ValueChanged<TaskSection> onSection;
  final int dailyDone;
  final int dailyTotal;
  final bool bonusClaimed;
  final bool bonusReady;
  final Set<String> claiming;
  final bool claimAllBusy;
  final ValueChanged<TaskProgress> onClaim;
  final VoidCallback onClaimAll;
  final VoidCallback onClaimBonus;
  final ValueChanged<TaskProgress> onOpen;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final List<TaskProgress> visible = progress
        .where((TaskProgress p) => p.task.section == section)
        .toList()
      ..sort((TaskProgress a, TaskProgress b) {
        int rank(TaskProgress p) => p.claimable ? 0 : (p.claimed ? 2 : 1);
        final int byRank = rank(a).compareTo(rank(b));
        if (byRank != 0) return byRank;
        return b.ratio.compareTo(a.ratio);
      });
    final int ready = readyTaskCount(progress);
    final DateTime start = startOfWeekUtc(now);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: AppSpacing.xs),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        ar ? 'مهام اليوم' : 'Today\'s tasks',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    Text(
                      '$dailyDone/$dailyTotal',
                      style: AppTextStyles.numeric(
                        theme.textTheme.labelLarge,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                AppProgressBar(
                  value: dailyTotal == 0 ? 0 : dailyDone / dailyTotal,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    for (int i = 0; i < 7; i++)
                      Expanded(
                        child: _DayDot(
                          label: _weekdayShort(
                            start.add(Duration(days: i)),
                            ar,
                          ),
                          done: (stats.days[dayKeyOf(
                                    start.add(Duration(days: i)),
                                  )]
                                  ?.logins ??
                              0) >
                              0,
                          today: dayKeyOf(start.add(Duration(days: i))) ==
                              dayKeyOf(now),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Icon(AppIcons.fire, size: 18, color: scheme.primary),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        ar
                            ? 'سلسلة الدخول: ${loginStreak(stats, now)} يوم'
                            : 'Login streak: ${loginStreak(stats, now)} days',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerEnd,
                        child: AppButton(
                          label: bonusClaimed
                              ? (ar ? 'تم' : 'Done')
                              : (ar ? 'مكافأة الكل' : 'All bonus'),
                          compact: true,
                          icon: bonusClaimed
                              ? AppIcons.checkCircle
                              : AppIcons.starFilled,
                          loading: claiming.contains(dailyBonusClaimId(now)),
                          onPressed:
                              bonusReady &&
                                  !claiming.contains(dailyBonusClaimId(now))
                              ? onClaimBonus
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (final TaskSection s in TaskSection.values) ...<Widget>[
                  _SectionChip(
                    label: sectionLabel(s, ar),
                    ready: progress
                        .where(
                          (TaskProgress p) =>
                              p.task.section == s && p.claimable,
                        )
                        .length,
                    selected: s == section,
                    onTap: () => onSection(s),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
              ],
            ),
          ),
          if (periodRenewalLabel(section, now, ar) != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: <Widget>[
                Icon(
                  AppIcons.clock,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    periodRenewalLabel(section, now, ar)!,
                    key: const ValueKey<String>('task-period-renewal'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (ready > 0) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            AppButton(
              label: ar ? 'استلام الكل ($ready)' : 'Claim all ($ready)',
              icon: AppIcons.checks,
              expand: true,
              loading: claimAllBusy,
              onPressed: claimAllBusy ? null : onClaimAll,
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          for (final TaskProgress p in visible) ...<Widget>[
            _TaskCard(
              ar: ar,
              progress: p,
              claiming: claiming.contains(p.claimId),
              onTap: () => onOpen(p),
              onClaim: () => onClaim(p),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.label, required this.done, required this.today});

  final String label;
  final bool done;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done
                ? scheme.primary
                : scheme.surfaceContainerHighest.withValues(alpha: 0.7),
            border: today
                ? Border.all(color: scheme.primary, width: 1.5)
                : null,
          ),
          child: done
              ? Icon(AppIcons.check, size: 15, color: scheme.onPrimary)
              : null,
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionChip extends StatelessWidget {
  const _SectionChip({
    required this.label,
    required this.ready,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int ready;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Material(
      color: selected
          ? scheme.primary.withValues(alpha: 0.14)
          : scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.pillShape,
        side: BorderSide(
          color: selected
              ? scheme.primary.withValues(alpha: 0.55)
              : scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: selected ? scheme.primary : scheme.onSurface,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (ready > 0) ...<Widget>[
                const SizedBox(width: 6),
                _CountDot(count: ready),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.ar,
    required this.progress,
    required this.claiming,
    required this.onTap,
    required this.onClaim,
  });

  final bool ar;
  final TaskProgress progress;
  final bool claiming;
  final VoidCallback onTap;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TaskDef task = progress.task;
    final bool claimable = progress.claimable;
    final bool claimed = progress.claimed;
    return AppCard(
      onTap: onTap,
      highlighted: claimable,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: claimed ? 0.06 : 0.12),
              borderRadius: AppRadii.mediumShape,
            ),
            child: Icon(
              gameIcon(task.icon),
              size: 21,
              color: claimed
                  ? scheme.onSurfaceVariant
                  : scheme.primary,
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
                    Expanded(
                      child: Text(
                        taskName(task, ar),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: claimed ? scheme.onSurfaceVariant : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const AppCoinMark(size: 14),
                    const SizedBox(width: 3),
                    Text(
                      formatCoins(task.reward),
                      style: AppTextStyles.numeric(
                        theme.textTheme.labelMedium,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                AppProgressBar(
                  value: progress.ratio,
                  height: 6,
                  label: '${progress.clamped}/${progress.target}',
                  trailing: difficultyLabel(task.difficulty, ar),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          SizedBox(
            width: 84,
            child: AppButton(
              label: claimed
                  ? (ar ? 'تم' : 'Done')
                  : (ar ? 'استلام' : 'Claim'),
              compact: true,
              variant: claimable
                  ? AppButtonVariant.primary
                  : AppButtonVariant.secondary,
              icon: claimed
                  ? AppIcons.checkCircle
                  : (claimable ? AppIcons.sparkle : null),
              loading: claiming,
              onPressed: claimable && !claiming ? onClaim : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskClaimButton extends StatefulWidget {
  const _TaskClaimButton({
    required this.ar,
    required this.progress,
    required this.onClaim,
    required this.onDone,
  });

  final bool ar;
  final TaskProgress progress;
  final Future<bool> Function() onClaim;
  final VoidCallback onDone;

  @override
  State<_TaskClaimButton> createState() => _TaskClaimButtonState();
}

class _TaskClaimButtonState extends State<_TaskClaimButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy || !widget.progress.claimable) return;
    setState(() => _busy = true);
    final bool ok = await widget.onClaim();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final TaskProgress p = widget.progress;
    final bool ar = widget.ar;
    return AppButton(
      label: p.claimed
          ? (ar ? 'تم' : 'Done')
          : (ar ? 'استلام' : 'Claim'),
      icon: p.claimed ? AppIcons.checkCircle : AppIcons.sparkle,
      loading: _busy,
      onPressed: p.claimable && !_busy ? _run : null,
    );
  }
}

class _OptimisticClaim {
  _OptimisticClaim({required this.amount, required this.balanceAtTap});

  final int amount;
  final int balanceAtTap;
  bool accepted = false;
}

class _ShopTab extends ConsumerWidget {
  const _ShopTab({
    required this.ar,
    required this.now,
    required this.wallet,
    required this.owned,
    required this.equipped,
    required this.kind,
    required this.sort,
    required this.affordableOnly,
    required this.onKind,
    required this.onSort,
    required this.onAffordable,
    required this.onItem,
    required this.onInventory,
  });

  final bool ar;
  final DateTime now;
  final GameWallet wallet;
  final Set<String> owned;
  final GameEquipped equipped;
  final ShopKind kind;
  final _ShopSort sort;
  final bool affordableOnly;
  final ValueChanged<ShopKind> onKind;
  final ValueChanged<_ShopSort> onSort;
  final ValueChanged<bool> onAffordable;
  final ValueChanged<ShopItemDef> onItem;
  final VoidCallback onInventory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AsyncValue<GameCatalogData> catalog = ref.watch(gameCatalogProvider);
    return catalog.when(
      loading: () => Skeletonizer(
        enabled: true,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: <Widget>[
              const AppCard(child: SizedBox(height: 64)),
              const SizedBox(height: AppSpacing.sm),
              for (int i = 0; i < 4; i++)
                const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.xs),
                  child: AppCard(child: SizedBox(height: 72)),
                ),
            ],
          ),
        ),
      ),
      error: (Object e, StackTrace _) => AppErrorState(
        icon: AppIcons.warningCircle,
        message: ar
            ? 'المتجر غير متاح مؤقتاً.'
            : 'The shop is temporarily unavailable.',
        retryLabel: ar ? 'إعادة المحاولة' : 'Retry',
        onRetry: () => ref.invalidate(gameCatalogProvider),
      ),
      data: (GameCatalogData data) {
        final List<ShopItemDef> offers = weeklyOffers(now);
        final Duration left = endOfWeekUtc(now).difference(now.toUtc());
        final List<ShopItemDef> items = kShopItems
            .where(
              (ShopItemDef i) =>
                  i.kind == kind && isShopItemSellable(i),
            )
            .where(
              (ShopItemDef i) =>
                  !affordableOnly || wallet.balance >= data.priceFor(i),
            )
            .toList();
        switch (sort) {
          case _ShopSort.newest:
            break;
          case _ShopSort.priceLow:
            items.sort(
              (ShopItemDef a, ShopItemDef b) =>
                  data.priceFor(a).compareTo(data.priceFor(b)),
            );
          case _ShopSort.priceHigh:
            items.sort(
              (ShopItemDef a, ShopItemDef b) =>
                  data.priceFor(b).compareTo(data.priceFor(a)),
            );
          case _ShopSort.rarity:
            items.sort(
              (ShopItemDef a, ShopItemDef b) =>
                  b.rarity.index.compareTo(a.rarity.index),
            );
        }
        final double width = MediaQuery.sizeOf(context).width;
        final int columns = width >= AppBreakpoints.desktop
            ? 4
            : (width >= AppBreakpoints.tablet ? 3 : 2);
        const double spacing = AppSpacing.xs;
        final double cardWidth =
            (width - AppSpacing.md * 2 - spacing * (columns - 1)) / columns;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SizedBox(height: AppSpacing.xs),
              AppCard(
                highlighted: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          AppIcons.sparkle,
                          size: 18,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            ar ? 'عروض الأسبوع' : 'Weekly offers',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        AppTierChip(
                          label: '-20%',
                          color: AppSemanticColors.of(context).success,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: <Widget>[
                        for (final ShopItemDef offer in offers) ...<Widget>[
                          Expanded(
                            child: InkWell(
                              borderRadius: AppRadii.mediumShape,
                              onTap: () => onItem(offer),
                              child: Column(
                                children: <Widget>[
                                  GameItemArt(item: offer, size: 54),
                                  const SizedBox(height: 4),
                                  Text(
                                    itemName(offer, ar),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.labelSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      const AppCoinMark(size: 12),
                                      const SizedBox(width: 3),
                                      Text(
                                        formatCoins(
                                          data.priceFor(offer),
                                        ),
                                        style: AppTextStyles.numeric(
                                          theme.textTheme.labelSmall,
                                        ).copyWith(fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        formatCoins(offer.price),
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              decoration:
                                                  TextDecoration.lineThrough,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      ar
                          ? 'ينتهي خلال ${formatDuration(left, ar)}'
                          : 'Ends in ${formatDuration(left, ar)}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (final ShopKind k in ShopKind.values)
                      if (k != ShopKind.utility) ...<Widget>[
                        _SectionChip(
                          label: kindLabel(k, ar),
                          ready: 0,
                          selected: k == kind,
                          onTap: () => onKind(k),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          for (final _ShopSort s in _ShopSort.values) ...<Widget>[
                            _SectionChip(
                              label: switch (s) {
                                _ShopSort.newest =>
                                  ar ? 'الأحدث' : 'Newest',
                                _ShopSort.priceLow =>
                                  ar ? 'السعر ↑' : 'Price ↑',
                                _ShopSort.priceHigh =>
                                  ar ? 'السعر ↓' : 'Price ↓',
                                _ShopSort.rarity => ar ? 'الندرة' : 'Rarity',
                              },
                              ready: 0,
                              selected: s == sort,
                              onTap: () => onSort(s),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  FilterChip(
                    label: Text(ar ? 'أستطيع شراءه' : 'Affordable'),
                    selected: affordableOnly,
                    onSelected: onAffordable,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${items.length} ${ar ? 'عنصراً' : 'items'}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onInventory,
                    icon: const Icon(AppIcons.squaresFour, size: 18),
                    label: Text(ar ? 'مقتنياتي (${owned.length})' : 'My items (${owned.length})'),
                  ),
                ],
              ),
              if (items.isEmpty)
                AppEmptyState(
                  icon: AppIcons.sparkle,
                  message: ar
                      ? 'لا عناصر تطابق الفلتر الحالي.'
                      : 'No items match the current filter.',
                )
              else
                Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: <Widget>[
                    for (final ShopItemDef item in items)
                      SizedBox(
                        width: cardWidth,
                        child: _ShopCard(
                          ar: ar,
                          item: item,
                          data: data,
                          owned: owned.contains(item.id),
                          equipped:
                              slotForKind(item.kind) != null &&
                              equipped.valueFor(slotForKind(item.kind)!) ==
                                  item.id,
                          onTap: () => onItem(item),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ShopCard extends StatelessWidget {
  const _ShopCard({
    required this.ar,
    required this.item,
    required this.data,
    required this.owned,
    required this.equipped,
    required this.onTap,
  });

  final bool ar;
  final ShopItemDef item;
  final GameCatalogData data;
  final bool owned;
  final bool equipped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color rarityColor = Color(item.colors.first);
    final int price = data.priceFor(item);
    final bool offer = data.isOffer(item);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 64,
            child: Center(child: GameItemArt(item: item, size: 62)),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            itemName(item, ar),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppTierChip(
              label: rarityLabel(item.rarity, ar),
              color: rarityColor,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              if (equipped)
                Expanded(
                  child: Text(
                    ar ? 'مجهّز' : 'Equipped',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppSemanticColors.of(context).success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else if (owned)
                Expanded(
                  child: Text(
                    ar ? 'مملوك' : 'Owned',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              else ...<Widget>[
                const AppCoinMark(size: 14),
                const SizedBox(width: 3),
                Text(
                  formatCoins(price),
                  style: AppTextStyles.numeric(
                    theme.textTheme.labelMedium,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                if (offer) ...<Widget>[
                  const SizedBox(width: 4),
                  Text(
                    formatCoins(item.price),
                    style: theme.textTheme.labelSmall?.copyWith(
                      decoration: TextDecoration.lineThrough,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ItemPreviewSheet extends ConsumerStatefulWidget {
  const _ItemPreviewSheet({
    required this.ar,
    required this.item,
    required this.user,
    required this.now,
  });

  final bool ar;
  final ShopItemDef item;
  final AppUser user;
  final DateTime now;

  @override
  ConsumerState<_ItemPreviewSheet> createState() => _ItemPreviewSheetState();
}

class _ItemPreviewSheetState extends ConsumerState<_ItemPreviewSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _equip({required bool remove}) async {
    if (_busy) return;
    final GameProfileField? slot = slotForKind(widget.item.kind);
    if (slot == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(gameServiceProvider).equip(
        uid: widget.user.id,
        field: slot,
        value: remove ? '' : widget.item.id,
      );
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = widget.ar ? 'تعذر التجهيز.' : 'Could not equip.';
        });
      }
    }
  }

  Future<void> _buy(GameCatalogData data) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(gameServiceProvider).purchaseItem(
        uid: widget.user.id,
        item: widget.item,
        price: data.priceFor(widget.item),
      );
      if (mounted) {
        AppToast.success(context, const ToastMessage(ToastKey.actionDone));
        setState(() {
          _busy = false;
          _error = null;
        });
      }
    } on GameInsufficientCoins catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = widget.ar
              ? 'الرصيد غير كافٍ. تحتاج ${formatCoins(e.missing)} عملة إضافية.'
              : 'Not enough coins. You need ${formatCoins(e.missing)} more.';
        });
      }
    } on GameAlreadyOwned {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = widget.ar
              ? 'تملك هذا العنصر مسبقاً.'
              : 'You already own this item.';
        });
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
            _error = widget.ar
                ? 'لا يوجد اتصال بالإنترنت.'
                : 'No internet connection.';
          } else if (e.code == 'permission-denied' &&
              !widget.user.emailVerified) {
            _error = widget.ar
                ? 'يلزم توثيق البريد أولاً.'
                : 'Verify your email first.';
          } else {
            _error = widget.ar
                ? 'المتجر غير متاح مؤقتاً.'
                : 'The shop is temporarily unavailable.';
          }
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = widget.ar
              ? 'تعذر إتمام الشراء.'
              : 'Could not buy the item.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool ar = widget.ar;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final ShopItemDef item = widget.item;
    final GameWallet wallet =
        ref.watch(gameWalletProvider).asData?.value ?? const GameWallet();
    final Set<String> owned =
        ref.watch(gameOwnedProvider).asData?.value ?? const <String>{};
    final GameEquipped equipped =
        ref.watch(gameEquippedProvider).asData?.value ?? const GameEquipped();
    final AsyncValue<GameCatalogData> catalog = ref.watch(gameCatalogProvider);
    final GameCatalogData? data = catalog.asData?.value;
    final int price = data?.priceFor(item) ?? item.price;
    final bool has = owned.contains(item.id);
    final GameProfileField? slot = slotForKind(item.kind);
    final bool active = slot != null && equipped.valueFor(slot) == item.id;
    final bool canBuy = data != null && wallet.balance >= price;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: AppRadii.largeShape,
            ),
            child: Column(
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    if (slot == GameProfileField.avatarFrame ||
                        slot == GameProfileField.title ||
                        slot == GameProfileField.nameColor ||
                        slot == GameProfileField.leaderboardFrame) ...<Widget>[
                      Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: scheme.surfaceContainerHigh,
                            child: Icon(
                              AppIcons.user,
                              size: 30,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (slot == GameProfileField.avatarFrame)
                            GameItemArt(item: item, size: 76, onAvatar: true),
                        ],
                      ),
                    ] else
                      GameItemArt(item: item, size: 92),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                if (slot == GameProfileField.title)
                  Text(
                    ar ? item.titleAr : item.titleEn,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: Color(item.colors.first),
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else if (slot == GameProfileField.nameColor)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        ar ? 'أحمد' : 'Alex',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Color(item.colors.first),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (equipped.title.isNotEmpty)
                        Text(
                          itemName(kShopItemsById[equipped.title]!, ar),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Color(item.colors.first),
                          ),
                        ),
                    ],
                  ),
                Text(
                  '${rarityLabel(item.rarity, ar)} · ${kindLabel(item.kind, ar)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            ar
                ? 'سيظهر العنصر على صورتك وصفحتك العامة بعد التجهيز.'
                : 'The item appears on your photo and public page once equipped.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              const AppCoinMark(size: 16),
              const SizedBox(width: 4),
              Text(
                ar
                    ? 'الرصيد: ${formatCoins(wallet.balance)}'
                    : 'Balance: ${formatCoins(wallet.balance)}',
                style: AppTextStyles.numeric(theme.textTheme.labelMedium),
              ),
              const Spacer(),
              if (!has) ...<Widget>[
                Text(
                  ar ? 'بعد الشراء: ' : 'After: ',
                  style: theme.textTheme.labelSmall,
                ),
                Text(
                  formatCoins(wallet.balance - price),
                  style: AppTextStyles.numeric(
                    theme.textTheme.labelMedium,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ],
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppSemanticColors.of(context).error,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (has && slot != null)
            AppButton(
              label: active
                  ? (ar ? 'إزالة' : 'Remove')
                  : (ar ? 'تجهيز' : 'Equip'),
              icon: active ? AppIcons.x : AppIcons.check,
              loading: _busy,
              onPressed: () => _equip(remove: active),
            )
          else if (has)
            Text(
              ar ? 'هذا العنصر في مقتنياتك.' : 'This item is in your collection.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            )
          else if (canBuy)
            AppButton(
              label: ar ? 'شراء' : 'Buy',
              icon: AppIcons.check,
              loading: _busy,
              onPressed: () => _buy(data),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  ar
                      ? 'تحتاج ${formatCoins(price - wallet.balance)} عملة إضافية. أنجز مهامك لتجمعها.'
                      : 'You need ${formatCoins(price - wallet.balance)} more coins. Finish tasks to earn them.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppSemanticColors.of(context).warning,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                AppButton(
                  label: ar ? 'اذهب للمهام' : 'Go to tasks',
                  variant: AppButtonVariant.secondary,
                  icon: AppIcons.listChecks,
                  onPressed: () {
                    Navigator.of(context, rootNavigator: true).pop();
                  },
                ),
              ],
            ),
          if (_error != null && _error!.contains('عملة'))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: AppButton(
                label: ar ? 'عرض المهام' : 'Show tasks',
                variant: AppButtonVariant.secondary,
                onPressed: () {
                  Navigator.of(context, rootNavigator: true).pop();
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _InventoryChip extends StatelessWidget {
  const _InventoryChip({
    required this.ar,
    required this.item,
    required this.equipped,
    required this.onToggle,
  });

  final bool ar;
  final ShopItemDef item;
  final bool equipped;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(itemName(item, ar)),
      avatar: GameItemArt(item: item, size: 24),
      selected: equipped,
      onSelected: (_) => onToggle(),
    );
  }
}

/// Whether any game badge is complete and still unclaimed.
bool badgesEligible(GameStats stats, DateTime now, Set<String> claimed) {
  for (final GameBadgeDef badge in kGameBadges) {
    if (claimed.contains(badge.id)) continue;
    if (badgeProgressValue(badge, stats, now) >= badge.target) return true;
  }
  return false;
}

int badgesReadyCount(GameStats stats, DateTime now, Set<String> claimed) {
  int count = 0;
  for (final GameBadgeDef badge in kGameBadges) {
    if (claimed.contains(badge.id)) continue;
    if (badgeProgressValue(badge, stats, now) >= badge.target) count++;
  }
  return count;
}

String _weekdayShort(DateTime day, bool ar) {
  const List<String> arDays = <String>['أحد', 'إثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت'];
  const List<String> enDays = <String>['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  return ar ? arDays[day.weekday % 7] : enDays[day.weekday % 7];
}

String _formatDate(DateTime date, bool ar) {
  final DateTime local = date.toLocal();
  return '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}';
}

String _ledgerLabel(String id, bool ar) {
  if (id == 'dailyBonus') return ar ? 'مكافأة إكمال مهام اليوم' : 'All daily tasks bonus';
  final TaskDef? task = kTasksById[id];
  if (task != null) return taskName(task, ar);
  final ShopItemDef? item = kShopItemsById[id];
  if (item != null) return itemName(item, ar);
  return id;
}
