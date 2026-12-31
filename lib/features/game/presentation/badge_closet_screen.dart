import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The badge closet: ten code-drawn medals, claimed manually from here.
class BadgeClosetScreen extends ConsumerWidget {
  const BadgeClosetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool ar = Localizations.localeOf(context).languageCode == 'ar';
    final AppUser? user = ref.watch(authControllerProvider).asData?.value;
    final ThemeData theme = Theme.of(context);
    final GameStats stats =
        ref.watch(gameStatsProvider).asData?.value ?? const GameStats();
    final Set<String> claimed =
        ref.watch(gameBadgesProvider).asData?.value ?? const <String>{};
    final GameEquipped equipped =
        ref.watch(gameEquippedProvider).asData?.value ?? const GameEquipped();
    final DateTime now = DateTime.now();
    if (user == null || user.isGuest) {
      return Scaffold(
        appBar: AppBar(leading: const AppBackButton(close: true)),
        body: AppEmptyState(
          icon: AppIcons.identificationBadge,
          message: ar
              ? 'سجّل الدخول لفتح خزانة الشارات.'
              : 'Sign in to open the badge closet.',
        ),
      );
    }
    final double width = MediaQuery.sizeOf(context).width;
    final int columns = width >= AppBreakpoints.tablet ? 5 : 2;
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: <Widget>[
            SliverAppBar(
              pinned: true,
              leading: const AppBackButton(close: true),
              title: Text(ar ? 'خزانة الشارات' : 'Badge closet'),
              backgroundColor: theme.colorScheme.surface,
              surfaceTintColor: theme.colorScheme.surface,
            ),
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.md),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: AppSpacing.xs,
                  crossAxisSpacing: AppSpacing.xs,
                  childAspectRatio: 0.78,
                ),
                delegate: SliverChildBuilderDelegate((
                  BuildContext context,
                  int index,
                ) {
                  final GameBadgeDef badge = kGameBadges[index];
                  final int progress = badgeProgressValue(badge, stats, now);
                  final bool owned = claimed.contains(badge.id);
                  final bool complete = progress >= badge.target;
                  return _BadgeCard(
                    ar: ar,
                    badge: badge,
                    progress: progress,
                    owned: owned,
                    complete: complete,
                    onTap: () => _openBadge(
                      context,
                      ref,
                      user,
                      ar,
                      badge,
                      progress,
                      owned,
                      equipped.pinnedBadge == badge.id,
                    ),
                  );
                }, childCount: kGameBadges.length),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openBadge(
    BuildContext context,
    WidgetRef ref,
    AppUser user,
    bool ar,
    GameBadgeDef badge,
    int progress,
    bool owned,
    bool pinned,
  ) {
    return AppSheets.show<void>(
      context,
      title: badgeName(badge, ar),
      body: Builder(
        builder: (BuildContext sheetContext) {
          final ThemeData theme = Theme.of(sheetContext);
          final ColorScheme scheme = theme.colorScheme;
          final bool complete = progress >= badge.target;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: GameBadgeMedal(
                    badge: badge,
                    size: 140,
                    locked: !owned,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  badgeDescription(badge, ar),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                ),
                const SizedBox(height: AppSpacing.md),
                AppProgressBar(
                  value: badge.target == 0
                      ? 0
                      : (progress / badge.target).clamp(0.0, 1.0),
                  label: '$progress/${badge.target}',
                  trailing: owned
                      ? (ar ? 'مكتسبة' : 'Earned')
                      : (complete
                            ? (ar ? 'جاهزة للاستلام' : 'Ready to claim')
                            : (ar ? 'مقفلة' : 'Locked')),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (owned)
                  AppButton(
                    label: pinned
                        ? (ar ? 'إلغاء التجهيز' : 'Unpin')
                        : (ar ? 'تجهيز بجوار الاسم' : 'Pin next to name'),
                    icon: pinned ? AppIcons.x : AppIcons.starFilled,
                    variant: pinned
                        ? AppButtonVariant.secondary
                        : AppButtonVariant.primary,
                    onPressed: () async {
                      try {
                        await ref
                            .read(gameServiceProvider)
                            .equip(
                              uid: user.id,
                              field: GameProfileField.pinnedBadge,
                              value: pinned ? '' : badge.id,
                            );
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext, rootNavigator: true).pop();
                        }
                      } on Object {
                        if (sheetContext.mounted) {
                          AppToast.error(
                            sheetContext,
                            const ToastMessage(ToastKey.actionFailed),
                          );
                        }
                      }
                    },
                  )
                else if (complete)
                  AppButton(
                    label: ar ? 'استلام الشارة' : 'Claim badge',
                    icon: AppIcons.sparkle,
                    onPressed: () async {
                      try {
                        await ref
                            .read(gameServiceProvider)
                            .claimBadge(user.id, badge.id);
                        if (sheetContext.mounted) {
                          AppToast.success(
                            sheetContext,
                            const ToastMessage(ToastKey.actionDone),
                          );
                          Navigator.of(sheetContext, rootNavigator: true).pop();
                        }
                      } on Object {
                        if (sheetContext.mounted) {
                          AppToast.error(
                            sheetContext,
                            const ToastMessage(ToastKey.actionFailed),
                          );
                        }
                      }
                    },
                  )
                else
                  Text(
                    ar
                        ? 'أكمل الشرط ثم استلم الشارة يدوياً من هنا.'
                        : 'Meet the requirement, then claim the badge here.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({
    required this.ar,
    required this.badge,
    required this.progress,
    required this.owned,
    required this.complete,
    required this.onTap,
  });

  final bool ar;
  final GameBadgeDef badge;
  final int progress;
  final bool owned;
  final bool complete;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return AppCard(
      onTap: onTap,
      highlighted: complete && !owned,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          GameBadgeMedal(badge: badge, size: 64, locked: !owned),
          const SizedBox(height: AppSpacing.xs),
          Text(
            badgeName(badge, ar),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: owned ? scheme.onSurface : scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          if (owned)
            AppTierChip(
              label: ar ? 'مكتسبة' : 'Earned',
              color: Color(
                theme.brightness == Brightness.dark
                    ? badge.darkArgb
                    : badge.lightArgb,
              ),
            )
          else ...<Widget>[
            AppProgressBar(
              value: badge.target == 0
                  ? 0
                  : (progress / badge.target).clamp(0.0, 1.0),
              height: 5,
            ),
            const SizedBox(height: 4),
            Text(
              complete
                  ? (ar ? 'جاهزة للاستلام' : 'Ready')
                  : '${(badge.target == 0 ? 0 : (progress * 100 / badge.target).clamp(0, 100).round())}%',
              style: theme.textTheme.labelSmall?.copyWith(
                color: complete
                    ? scheme.primary
                    : scheme.onSurfaceVariant,
                fontWeight: complete ? FontWeight.w700 : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
