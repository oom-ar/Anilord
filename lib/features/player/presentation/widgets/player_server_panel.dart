import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/features/player/domain/server_scores.dart';
import 'package:material_ui/material_ui.dart';

/// One row of the quick server panel. [label] is the clear name shown to the
/// user (a quality name, or a numbered server), never a source or a host.
@immutable
class PlayerServerOption {
  const PlayerServerOption({
    required this.index,
    required this.label,
    required this.qualityLabel,
    required this.probeMs,
    required this.quality,
    required this.current,
  });

  final int index;
  final String label;
  final String qualityLabel;
  final int probeMs;
  final ServerQuality quality;
  final bool current;
}

/// Opens the quick server panel from the end side of the screen.
///
/// The panel takes less than half the width, slides in over ~220 ms and stays
/// over the video; one tap on a row closes it and switches. Nothing here waits
/// on the network: the list is the already verified servers.
Future<void> showPlayerServerPanel(
  BuildContext context, {
  required List<PlayerServerOption> servers,
  required ValueChanged<int> onSelect,
  bool loading = false,
}) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final TextDirection direction = Directionality.of(context);
  final double slideFrom = direction == TextDirection.rtl ? -1 : 1;

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: l10n.serversTooltip,
    barrierColor: Colors.black38,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder:
        (
          BuildContext dialogContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) {
          final double width = MediaQuery.sizeOf(dialogContext).width;
          final double panelWidth = width * 0.42 > 320 ? 320 : width * 0.42;
          return Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Material(
              color: Colors.black.withValues(alpha: 0.94),
              child: SizedBox(
                width: panelWidth,
                height: double.infinity,
                child: SafeArea(
                  left: false,
                  right: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          AppSpacing.md,
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.sm,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                l10n.serversTooltip,
                                style: Theme.of(dialogContext).textTheme.titleMedium
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.cancel,
                              constraints: const BoxConstraints.tightFor(
                                width: 48,
                                height: 48,
                              ),
                              icon: const Icon(
                                AppIcons.x,
                                color: Colors.white70,
                                size: 22,
                              ),
                              onPressed: () => Navigator.of(dialogContext).pop(),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, color: Colors.white12),
                      Expanded(
                        child: Builder(
                          builder: (BuildContext context) {
                            if (loading) {
                              return const Center(
                                child: SizedBox(
                                  width: 26,
                                  height: 26,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                ),
                              );
                            }
                            if (servers.isEmpty) {
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Text(
                                    l10n.serversEmpty,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context).textTheme.bodyMedium
                                        ?.copyWith(color: Colors.white70),
                                  ),
                                ),
                              );
                            }
                            return ListView.separated(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.xs,
                              ),
                              itemCount: servers.length,
                              separatorBuilder: (_, _) => const Divider(
                                height: 1,
                                indent: AppSpacing.md,
                                endIndent: AppSpacing.md,
                                color: Colors.white12,
                              ),
                              itemBuilder: (BuildContext context, int i) {
                                final PlayerServerOption option = servers[i];
                                return _ServerRow(
                                  option: option,
                                  onTap: () {
                                    Navigator.of(context).pop();
                                    onSelect(option.index);
                                  },
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
    transitionBuilder:
        (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: AppCurves.standard,
            reverseCurve: AppCurves.standard,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset(slideFrom, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
  );
}

class _ServerRow extends StatelessWidget {
  const _ServerRow({required this.option, required this.onTap});

  final PlayerServerOption option;
  final VoidCallback onTap;

  Color _tone() => switch (option.quality) {
    ServerQuality.good => Colors.greenAccent,
    ServerQuality.medium => Colors.amberAccent,
    ServerQuality.weak => Colors.orangeAccent,
    ServerQuality.unavailable => Colors.white38,
    ServerQuality.unmeasured => Colors.white54,
  };

  String _speedLabel(AppLocalizations l10n) => switch (option.quality) {
    ServerQuality.good => l10n.serverQualityGood,
    ServerQuality.medium => l10n.serverQualityMedium,
    ServerQuality.weak => l10n.serverQualityWeak,
    ServerQuality.unavailable => l10n.serverQualityUnavailable,
    ServerQuality.unmeasured => l10n.serverQualityUnmeasured,
  };

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool hasQuality = option.qualityLabel.trim().isNotEmpty;
    final String speed = option.probeMs > 0
        ? '${_speedLabel(l10n)} · ${option.probeMs} ms'
        : _speedLabel(l10n);
    final String details = hasQuality ? '${option.qualityLabel} · $speed' : speed;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: _tone(),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: option.current
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              if (option.current) ...<Widget>[
                const SizedBox(width: AppSpacing.xs),
                const Icon(AppIcons.check, color: Colors.white, size: 20),
                const SizedBox(width: 4),
                Text(
                  l10n.currentStatus,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
