import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/utils/motion.dart';
import 'package:anilord/features/watch_stats/data/watch_stats_providers.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class WatchStatsQuickGlance extends ConsumerWidget {
  const WatchStatsQuickGlance({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppNumbers numbers = ref.watch(appNumbersProvider);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final totals = ref.watch(watchStatsTotalsProvider).asData?.value;
    final int seconds = totals?.totalWatchedSeconds ?? 0;
    final int episodes = totals?.uniqueEpisodes ?? 0;
    final int streak = totals?.currentStreakOn(DateTime.now()) ?? 0;

    final Widget card = Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: AppRadii.largeShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.leaderboard),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: _QuickItem(
                  icon: AppIcons.clock,
                  value: seconds,
                  label: l10n.watchStatsQuickLabel,
                  // The units come from the interface language and the digits
                  // from the numbers setting, like every other count.
                  format: (int v) => numbers.text(
                    v < 3600
                        ? l10n.durationMinutesShort((v / 60).round())
                        : l10n.durationHoursShort((v / 3600).floor()),
                  ),
                ),
              ),
              _divider(scheme),
              Expanded(
                child: _QuickItem(
                  icon: AppIcons.playCircle,
                  value: episodes,
                  label: l10n.watchStatsEpisodesLabel,
                  format: (int v) => numbers.integer(v),
                ),
              ),
              _divider(scheme),
              Expanded(
                child: _QuickItem(
                  icon: AppIcons.fireFill,
                  iconColor: AppColors.keyData,
                  value: streak,
                  label: l10n.watchStatsStreakLabel,
                  format: (int v) => numbers.integer(v),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (prefersReducedMotion(context)) return card;
    return card.animate().fadeIn(duration: const Duration(milliseconds: 600));
  }

  Widget _divider(ColorScheme scheme) {
    return Container(
      width: 1,
      height: 32,
      color: scheme.outlineVariant.withValues(alpha: 0.5),
    );
  }
}

class _QuickItem extends StatelessWidget {
  const _QuickItem({
    required this.icon,
    required this.value,
    required this.label,
    required this.format,
    this.iconColor,
  });
  final IconData icon;
  final int value;
  final String label;
  final String Function(int) format;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 18, color: iconColor ?? scheme.onSurfaceVariant),
        const SizedBox(height: 2),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: value.toDouble()),
          duration: motionDuration(context, const Duration(milliseconds: 600)),
          builder: (BuildContext context, double v, Widget? child) {
            return Text(
              format(v.round()),
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            );
          },
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
