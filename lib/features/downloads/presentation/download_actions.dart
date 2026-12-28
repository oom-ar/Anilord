import 'dart:async';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_navigator.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/downloads/data/download_coordinator.dart';
import 'package:anilord/features/downloads/data/download_providers.dart';
import 'package:anilord/features/downloads/data/download_service.dart';
import 'package:anilord/features/downloads/presentation/widgets/download_options_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The two gestures of a download button, decoupled from widgets so the flow
/// (lazy resolution, loading state, closing popup, precise errors) is
/// testable. The work keeps running after the popup closes because nothing
/// here holds a widget context.
class DownloadEpisodeActions {
  DownloadEpisodeActions({
    required this.resolve,
    required this.quickDownload,
    required this.openOptions,
    required this.onLoading,
    required this.onError,
    required this.onStarted,
    required this.onExists,
  });

  final Future<Episode> Function() resolve;
  final Future<DownloadStart> Function(Episode episode, bool allowMobileOnce)
  quickDownload;
  final Future<void> Function(Episode episode) openOptions;
  final void Function() onLoading;
  final void Function(
    DownloadActionFailure failure,
    VoidCallback? continueOnMobile,
  )
  onError;
  final void Function() onStarted;
  final void Function() onExists;

  bool _running = false;

  /// Tap: quick download with the defaults.
  Future<DownloadStart?> tap({bool allowMobileOnce = false}) async {
    if (_running) return null;
    _running = true;
    onLoading();
    try {
      final Episode episode = await resolve();
      final DownloadStart started = await quickDownload(
        episode,
        allowMobileOnce,
      );
      if (started == DownloadStart.exists) {
        onExists();
      } else {
        onStarted();
      }
      return started;
    } on DownloadActionException catch (error) {
      VoidCallback? retry;
      if (error.failure == DownloadActionFailure.wifiOnly &&
          !allowMobileOnce) {
        retry = () => unawaited(tap(allowMobileOnce: true));
      }
      onError(error.failure, retry);
      return null;
    } on Object {
      onError(DownloadActionFailure.unknown, null);
      return null;
    } finally {
      _running = false;
    }
  }

  /// Long press: resolve lazily, then open the options popup. The popup opens
  /// through a callback that owns its own context, so closing the first popup
  /// during the async work never breaks the action.
  Future<void> longPress() async {
    if (_running) return;
    _running = true;
    onLoading();
    try {
      final Episode episode = await resolve();
      await openOptions(episode);
    } on DownloadActionException catch (error) {
      onError(error.failure, null);
    } on Object {
      onError(DownloadActionFailure.unknown, null);
    } finally {
      _running = false;
    }
  }
}

DownloadEpisodeActions buildEpisodeActions({
  required BuildContext context,
  required WidgetRef ref,
  required AnimeSummary anime,
  required EpisodeRef episodeRef,
  required int episodeNumber,
  String? episodeTitle,
  Duration? duration,
  String? animeTitle,
  bool isMovie = false,
}) {
  final ProviderContainer container = ProviderScope.containerOf(
    context,
    listen: false,
  );
  final AppLocalizations l10n = AppLocalizations.of(context);
  final DownloadCoordinator coordinator = container.read(
    downloadCoordinatorProvider,
  );
  BuildContext? liveContext() {
    if (context.mounted) return context;
    final BuildContext? app = appNavigatorKey.currentContext;
    return app != null && app.mounted ? app : null;
  }

  void reportError(
    DownloadActionFailure failure,
    VoidCallback? continueOnMobile,
  ) {
    final BuildContext? live = liveContext();
    if (live == null) return;
    final ToastMessage message = ToastMessage(
      ToastKey.downloadActionFailed,
      arg: failure.message(l10n),
    );
    if (failure == DownloadActionFailure.wifiOnly &&
        continueOnMobile != null) {
      AppToast.error(
        live,
        message,
        placement: AppToastPlacement.top,
        actionLabel: ToastAction.continueOnMobile,
        onAction: continueOnMobile,
      );
    } else {
      AppToast.error(
        live,
        message,
        placement: AppToastPlacement.top,
      );
    }
  }

  Future<Episode> resolve() => coordinator.prepareOptions(
    episodeRef: episodeRef,
    animeRef: anime.ref,
    episodeNumber: episodeNumber,
    episodeTitle: episodeTitle,
    duration: duration,
    anime: anime,
    animeTitle: animeTitle,
    isMovie: isMovie,
  );

  return DownloadEpisodeActions(
    resolve: resolve,
    quickDownload: (Episode episode, bool allowMobileOnce) =>
        coordinator.quickDownload(
          anime: anime,
          episodeRef: episode.ref,
          episodeNumber: episode.number,
          episodeTitle: episode.title,
          duration: episode.duration,
          allowMobileOnce: allowMobileOnce,
        ),
    openOptions: (Episode episode) async {
      final BuildContext? live = liveContext();
      if (live == null) return;
      await showDownloadOptionsSheet(
        live,
        anime: anime,
        episodes: <Episode>[episode],
      );
    },
    onLoading: () {
      final BuildContext? live = liveContext();
      if (live == null) return;
      // Placement top: the sheet may be closing, so the message sits under
      // the status bar instead of behind the dock.
      AppToast.show(
        live,
        const ToastMessage(ToastKey.downloadPreparing),
        placement: AppToastPlacement.top,
      );
    },
    onError: reportError,
    onStarted: () {
      final BuildContext? live = liveContext();
      if (live == null) return;
      AppToast.success(
        live,
        const ToastMessage(ToastKey.downloadStarted),
        placement: AppToastPlacement.top,
      );
    },
    onExists: () {
      final BuildContext? live = liveContext();
      if (live == null) return;
      AppToast.show(
        live,
        ToastMessage(ToastKey.downloadActionFailed, arg: l10n.downloadExists),
        placement: AppToastPlacement.top,
      );
    },
  );
}

/// Tap gesture of any download button: quick download with the defaults.
Future<void> downloadEpisodeTap({
  required BuildContext context,
  required WidgetRef ref,
  required AnimeSummary anime,
  required EpisodeRef episodeRef,
  required int episodeNumber,
  String? episodeTitle,
  Duration? duration,
  String? animeTitle,
  bool isMovie = false,
}) async {
  final DownloadEpisodeActions actions = buildEpisodeActions(
    context: context,
    ref: ref,
    anime: anime,
    episodeRef: episodeRef,
    episodeNumber: episodeNumber,
    episodeTitle: episodeTitle,
    duration: duration,
    animeTitle: animeTitle,
    isMovie: isMovie,
  );
  await actions.tap();
}

/// Long-press gesture of any download button: the options popup.
Future<void> downloadEpisodeOptions({
  required BuildContext context,
  required WidgetRef ref,
  required AnimeSummary anime,
  required EpisodeRef episodeRef,
  required int episodeNumber,
  String? episodeTitle,
  Duration? duration,
  String? animeTitle,
  bool isMovie = false,
}) async {
  final DownloadEpisodeActions actions = buildEpisodeActions(
    context: context,
    ref: ref,
    anime: anime,
    episodeRef: episodeRef,
    episodeNumber: episodeNumber,
    episodeTitle: episodeTitle,
    duration: duration,
    animeTitle: animeTitle,
    isMovie: isMovie,
  );
  await actions.longPress();
}

/// Opens the options popup for full episodes (multi-select, download all).
Future<void> openDownloadOptions(
  BuildContext context,
  AnimeSummary anime,
  List<Episode> episodes,
) async {
  if (episodes.isEmpty) return;
  await showDownloadOptionsSheet(context, anime: anime, episodes: episodes);
}
