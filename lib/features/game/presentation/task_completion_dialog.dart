import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_card.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:anilord/features/game/domain/game_engine.dart';
import 'package:anilord/features/game/presentation/game_art.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the small celebration window for one or more finished tasks/badges.
/// Claiming happens inside the window (the reward is taken from the same task
/// row); «لاحقاً» closes it without claiming.
Future<void> showTaskCompletionDialog(
  BuildContext context, {
  required bool ar,
  required List<TaskProgress> tasks,
  required List<GameBadgeDef> badges,
  required Future<bool> Function(TaskProgress task) onClaimTask,
  required Future<bool> Function(GameBadgeDef badge) onClaimBadge,
}) {
  return AppSheets.centered<void>(
    context,
    builder: (BuildContext dialogContext) => TaskCompletionDialog(
      ar: ar,
      tasks: tasks,
      badges: badges,
      onClaimTask: onClaimTask,
      onClaimBadge: onClaimBadge,
    ),
  );
}

class TaskCompletionDialog extends StatefulWidget {
  const TaskCompletionDialog({
    super.key,
    required this.ar,
    required this.tasks,
    required this.badges,
    required this.onClaimTask,
    required this.onClaimBadge,
  });

  final bool ar;
  final List<TaskProgress> tasks;
  final List<GameBadgeDef> badges;
  final Future<bool> Function(TaskProgress task) onClaimTask;
  final Future<bool> Function(GameBadgeDef badge) onClaimBadge;

  @override
  State<TaskCompletionDialog> createState() => _TaskCompletionDialogState();
}

class _TaskCompletionDialogState extends State<TaskCompletionDialog> {
  final Set<String> _claimedTasks = <String>{};
  final Set<String> _claimedBadges = <String>{};
  final Set<String> _busy = <String>{};

  Future<void> _claimTask(TaskProgress task) async {
    if (_busy.contains(task.claimId) || _claimedTasks.contains(task.claimId)) {
      return;
    }
    setState(() => _busy.add(task.claimId));
    final bool ok = await widget.onClaimTask(task);
    if (!mounted) return;
    setState(() {
      _busy.remove(task.claimId);
      if (ok) _claimedTasks.add(task.claimId);
    });
  }

  Future<void> _claimBadge(GameBadgeDef badge) async {
    if (_busy.contains(badge.id) || _claimedBadges.contains(badge.id)) return;
    setState(() => _busy.add(badge.id));
    final bool ok = await widget.onClaimBadge(badge);
    if (!mounted) return;
    setState(() {
      _busy.remove(badge.id);
      if (ok) _claimedBadges.add(badge.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool ar = widget.ar;
    // Respect the system «reduce motion» setting: no celebration bounce.
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final int total = widget.tasks.length + widget.badges.length;
    final String title = total > 1
        ? (ar ? 'مهام مكتملة!' : 'Tasks complete!')
        : (ar ? 'مهمة مكتملة!' : 'Task complete!');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: reduceMotion ? 1 : 0, end: 1),
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 650),
                curve: reduceMotion ? Curves.linear : Curves.elasticOut,
                builder: (BuildContext context, double value, Widget? child) =>
                    Transform.scale(
                      scale: 0.5 + 0.5 * value,
                      child: child,
                    ),
                child: Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Icon(
                    AppIcons.starFilled,
                    size: 30,
                    color: scheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final TaskProgress task in widget.tasks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: _CompletionRow(
                      name: taskName(task.task, ar),
                      rewardLabel: formatCoins(task.task.reward),
                      rewardCoin: true,
                      claimed: _claimedTasks.contains(task.claimId),
                      busy: _busy.contains(task.claimId),
                      ar: ar,
                      key: ValueKey<String>('completion-task-${task.claimId}'),
                      onClaim: () => _claimTask(task),
                    ),
                  ),
                for (final GameBadgeDef badge in widget.badges)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: _CompletionRow(
                      name: ar ? badge.titleAr : badge.titleEn,
                      rewardLabel: ar ? 'شارة' : 'Badge',
                      rewardCoin: false,
                      claimed: _claimedBadges.contains(badge.id),
                      busy: _busy.contains(badge.id),
                      ar: ar,
                      key: ValueKey<String>('completion-badge-${badge.id}'),
                      onClaim: () => _claimBadge(badge),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: AppButton(
            key: const ValueKey<String>('completion-later'),
            label: ar ? 'لاحقاً' : 'Later',
            variant: AppButtonVariant.secondary,
            compact: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }
}

class _CompletionRow extends StatelessWidget {
  const _CompletionRow({
    super.key,
    required this.name,
    required this.rewardLabel,
    required this.rewardCoin,
    required this.claimed,
    required this.busy,
    required this.ar,
    required this.onClaim,
  });

  final String name;
  final String rewardLabel;
  final bool rewardCoin;
  final bool claimed;
  final bool busy;
  final bool ar;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.xs,
        AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: AppRadii.largeShape,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  runSpacing: 2,
                  children: <Widget>[
                    if (rewardCoin) const AppCoinMark(size: 14),
                    Text(
                      rewardLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          AppButton(
            label: claimed
                ? (ar ? 'تم' : 'Done')
                : (ar ? 'استلام' : 'Claim'),
            icon: claimed ? AppIcons.checkCircle : AppIcons.sparkle,
            compact: true,
            loading: busy,
            onPressed: claimed || busy ? null : onClaim,
          ),
        ],
      ),
    );
  }
}
