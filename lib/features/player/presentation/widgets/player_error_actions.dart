import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:material_ui/material_ui.dart';

/// The server and episodes actions shown on the player failure surface.
///
/// [compact] is the icon-only form for the error top bar; the full form is the
/// pair of labelled buttons in the error panel. Both open the same sheets as
/// the normal player controls.
class PlayerErrorActions extends StatelessWidget {
  const PlayerErrorActions({
    required this.onServers,
    required this.onEpisodes,
    this.compact = false,
    super.key,
  });

  final VoidCallback onServers;
  final VoidCallback onEpisodes;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            onPressed: onServers,
            tooltip: l10n.serversTooltip,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            iconSize: 22,
            icon: const Icon(AppIcons.hardDrives, color: Colors.white),
          ),
          IconButton(
            onPressed: onEpisodes,
            tooltip: l10n.episodesTooltip,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            iconSize: 22,
            icon: const Icon(AppIcons.rows, color: Colors.white),
          ),
        ],
      );
    }
    final ButtonStyle style = OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      side: const BorderSide(color: Colors.white30),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        OutlinedButton.icon(
          onPressed: onServers,
          icon: const Icon(AppIcons.hardDrives, size: 18),
          label: Text(l10n.serversTooltip),
          style: style,
        ),
        OutlinedButton.icon(
          onPressed: onEpisodes,
          icon: const Icon(AppIcons.rows, size: 18),
          label: Text(l10n.episodesTooltip),
          style: style,
        ),
      ],
    );
  }
}
