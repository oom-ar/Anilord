import 'dart:async';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/features/downloads/data/download_providers.dart';
import 'package:anilord/features/downloads/domain/download_item.dart';
import 'package:anilord/features/downloads/presentation/widgets/download_sheets.dart';
import 'package:anilord/features/downloads/presentation/widgets/download_state_icon.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The player's download mark for the episode on screen.
///
/// It is its own [ConsumerWidget] so a download tick rebuilds only this icon:
/// the video surface and the rest of the player never rebuild while a file
/// downloads. Every state comes from the same live provider the downloads
/// page reads, so both always show the same thing.
class PlayerDownloadButton extends ConsumerWidget {
  const PlayerDownloadButton({
    required this.episodeRef,
    required this.onStart,
    this.size = 42,
    super.key,
  });

  final EpisodeRef episodeRef;
  final VoidCallback onStart;
  final double size;

  Future<void> _onTap(
    BuildContext context,
    WidgetRef ref,
    DownloadItem? item,
  ) async {
    if (item == null) {
      onStart();
      return;
    }
    switch (item.status) {
      case DownloadStatus.downloading:
      case DownloadStatus.preparing:
      case DownloadStatus.queued:
        await showActiveDownloadSheet(context, ref, item);
      case DownloadStatus.paused:
      case DownloadStatus.waitingForWifi:
        await showDownloadItemSheet(context, ref, item);
      case DownloadStatus.failed:
      case DownloadStatus.cancelled:
        onStart();
      case DownloadStatus.completed:
        await _showCompleted(context, item);
    }
  }

  Future<void> _showCompleted(
    BuildContext context,
    DownloadItem item,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    await AppSheets.show<void>(
      context,
      title: l10n.downloadEpisodeLine(item.episodeNumber, item.quality),
      subtitle: item.anime.title,
      children: <Widget>[
        ListTile(
          leading: const Icon(AppIcons.checkCircleFill, size: 22),
          title: Text(l10n.downloadOfflineReady),
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<DownloadItem> items =
        ref.watch(downloadItemsProvider).asData?.value ??
        const <DownloadItem>[];
    DownloadItem? item;
    for (final DownloadItem candidate in items) {
      if (candidate.episodeRef == episodeRef) {
        item = candidate;
        break;
      }
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return DownloadStateIcon(
      key: ValueKey<String>('player-download:${episodeRef.opaque}'),
      item: item,
      size: size,
      minTapTarget: 48,
      baseColor: Colors.white,
      completedColor: Colors.white,
      failedColor: scheme.error,
      trackColor: Colors.white24,
      idleTooltip: l10n.downloadAction,
      busyTooltip: l10n.downloadPreparing,
      completedTooltip: l10n.downloadOfflineReady,
      pausedTooltip: l10n.downloadPaused,
      waitingTooltip: l10n.downloadWaitingWifi,
      failedTooltip: l10n.downloadRetry,
      onIdle: onStart,
      onTap: () => unawaited(_onTap(context, ref, item)),
      onRetry: onStart,
    );
  }
}
