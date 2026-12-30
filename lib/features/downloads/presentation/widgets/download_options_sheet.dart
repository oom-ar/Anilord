import 'dart:async';

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_title_text.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/episode_cover.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/downloads/data/download_coordinator.dart';
import 'package:anilord/features/downloads/data/download_probe.dart';
import 'package:anilord/features/downloads/data/download_providers.dart';
import 'package:anilord/features/downloads/domain/download_format.dart';
import 'package:anilord/features/downloads/domain/download_preferences.dart';
import 'package:anilord/features/downloads/domain/download_rules.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Reads what an episode will cost before anything is queued.
typedef EstimateLoader = Future<DownloadEstimate> Function(Episode episode);

/// One selected download rendition: its display label, height and, for a
/// quality-as-server source, the exact server entry it belongs to.
@immutable
class DownloadChoice {
  const DownloadChoice({
    required this.label,
    required this.height,
    this.entryTag,
    this.fileName,
  });

  final String label;
  final int height;
  final String? entryTag;
  final String? fileName;
}

/// Starts the chosen episodes with the exact entry selected for each.
typedef DetailedDownloadStarter = Future<void> Function(
  Map<String, DownloadChoice> choices,
);

/// The free space on the device, in bytes.
typedef FreeSpaceLoader = Future<int> Function();

/// Starts the chosen episodes with the quality and name of each row.
typedef DownloadStarter = Future<void> Function(
  Map<String, DownloadQuality> qualityByRef,
  Map<String, String> namesByRef,
);

/// Guards against stacked sheets when a button is tapped twice quickly.
bool _downloadOptionsOpen = false;

/// The floating download options of one or more episodes: quality, size and
/// length, an editable name, and one red button that queues the lot.
Future<void> showDownloadOptionsSheet(
  BuildContext context, {
  required AnimeSummary anime,
  required List<Episode> episodes,
}) {
  if (episodes.isEmpty || _downloadOptionsOpen) return Future<void>.value();
  final ProviderContainer container = ProviderScope.containerOf(
    context,
    listen: false,
  );
  final DownloadPreferences prefs = container.read(downloadPreferencesProvider);
  _downloadOptionsOpen = true;

  return AppSheets.raw<void>(
    context,
    builder: (BuildContext sheetContext) => DownloadOptionsSheet(
      anime: anime,
      episodes: episodes,
      defaultQuality: prefs.quality,
      fallbackQuality: prefs.fallbackQuality,
      loadEstimate: (Episode episode) =>
          container.read(downloadProbeProvider).estimate(episode),
      loadFreeBytes: () => container.read(downloadsFreeSpaceProvider.future),
      onStart: (qualityByRef, namesByRef) => _startMany(
        container,
        anime,
        episodes,
        qualityByRef,
        namesByRef,
        allowMobileOnce: false,
      ),
      onStartDetailed: (choices) => _startManyDetailed(
        container,
        anime,
        episodes,
        choices,
        prefs,
        allowMobileOnce: false,
      ),
      onStartMobile: (qualityByRef, namesByRef) => _startMany(
        container,
        anime,
        episodes,
        qualityByRef,
        namesByRef,
        allowMobileOnce: true,
      ),
      onStartDetailedMobile: (choices) => _startManyDetailed(
        container,
        anime,
        episodes,
        choices,
        prefs,
        allowMobileOnce: true,
      ),
    ),
  ).whenComplete(() => _downloadOptionsOpen = false);
}

Future<void> _startMany(
  ProviderContainer container,
  AnimeSummary anime,
  List<Episode> episodes,
  Map<String, DownloadQuality> qualityByRef,
  Map<String, String> namesByRef, {
  required bool allowMobileOnce,
}) async {
  final DownloadCoordinator coordinator = container.read(
    downloadCoordinatorProvider,
  );
  // Queue every episode that can start; one failed episode never blocks the
  // rest of the selection. The first failure is reported after the loop.
  Object? firstError;
  StackTrace? firstStack;
  for (final Episode episode in episodes) {
    final String key = episode.ref.opaque;
    try {
      await coordinator.startChosen(
        anime: anime,
        episode: episode,
        quality: qualityByRef[key] ?? coordinator.preferences.quality,
        fileName: namesByRef[key],
        allowMobileOnce: allowMobileOnce,
      );
    } on Object catch (error, stack) {
      firstError ??= error;
      firstStack ??= stack;
    }
  }
  if (firstError != null) {
    Error.throwWithStackTrace(firstError, firstStack!);
  }
}

Future<void> _startManyDetailed(
  ProviderContainer container,
  AnimeSummary anime,
  List<Episode> episodes,
  Map<String, DownloadChoice> choices,
  DownloadPreferences prefs, {
  required bool allowMobileOnce,
}) async {
  final DownloadCoordinator coordinator = container.read(
    downloadCoordinatorProvider,
  );
  Object? firstError;
  StackTrace? firstStack;
  for (final Episode episode in episodes) {
    final String key = episode.ref.opaque;
    final DownloadChoice? choice = choices[key];
    if (choice == null) continue;
    try {
      await coordinator.startChosen(
        anime: anime,
        episode: episode,
        quality: DownloadQuality.values.firstWhere(
          (DownloadQuality value) => value.height == choice.height,
          orElse: () => prefs.quality,
        ),
        fileName: choice.fileName,
        qualityLabel: choice.label,
        chosenHeight: choice.height,
        entryTag: choice.entryTag,
        allowMobileOnce: allowMobileOnce,
      );
    } on Object catch (error, stack) {
      firstError ??= error;
      firstStack ??= stack;
    }
  }
  if (firstError != null) {
    Error.throwWithStackTrace(firstError, firstStack!);
  }
}

/// The name an episode takes before the user edits it. Characters a file name
/// cannot carry (such as `:`) are removed from the start.
String defaultDownloadName(AnimeSummary anime, Episode episode) =>
    sanitizeDownloadName(
      anime.type == AnimeType.movie
          ? '${anime.title} 🍿'
          : '${anime.title} ${episode.number}',
    );

class DownloadOptionsSheet extends StatefulWidget {
  const DownloadOptionsSheet({
    required this.anime,
    required this.episodes,
    required this.defaultQuality,
    required this.fallbackQuality,
    required this.loadEstimate,
    required this.loadFreeBytes,
    required this.onStart,
    this.onStartDetailed,
    this.onStartMobile,
    this.onStartDetailedMobile,
    this.probeConcurrency = 3,
    this.storageReserveBytes = 120 * 1024 * 1024,
    super.key,
  });

  final AnimeSummary anime;
  final List<Episode> episodes;
  final DownloadQuality defaultQuality;
  final DownloadQuality fallbackQuality;
  final EstimateLoader loadEstimate;
  final FreeSpaceLoader loadFreeBytes;
  final DownloadStarter onStart;
  final DetailedDownloadStarter? onStartDetailed;
  final DownloadStarter? onStartMobile;
  final DetailedDownloadStarter? onStartDetailedMobile;
  final int probeConcurrency;
  final int storageReserveBytes;

  @override
  State<DownloadOptionsSheet> createState() => _DownloadOptionsSheetState();
}

class _DownloadOptionsSheetState extends State<DownloadOptionsSheet> {
  late final List<Episode> _episodes = <Episode>[...widget.episodes]
    ..sort((Episode a, Episode b) => a.number.compareTo(b.number));

  final Map<String, DownloadEstimate> _estimates = <String, DownloadEstimate>{};
  final Map<String, bool> _probing = <String, bool>{};
  final Map<String, int> _rowHeight = <String, int>{};
  final Map<String, String> _rowLabel = <String, String>{};
  final Map<String, DownloadEstimate> _estimated = <String, DownloadEstimate>{};
  final Map<String, String> _customNames = <String, String>{};
  late final TextEditingController _baseName = TextEditingController(
    text: sanitizeDownloadName(
      widget.anime.type == AnimeType.movie
          ? '${widget.anime.title} 🍿'
          : widget.anime.title,
    ),
  );

  int? _height;
  String? _label;
  bool _picked = false;
  int? _freeBytes;
  bool _busy = false;

  bool get _multiple => _episodes.length > 1;

  @override
  void initState() {
    super.initState();
    unawaited(_loadFreeSpace());
    unawaited(_probeAll());
    _height = widget.defaultQuality.height;
  }

  @override
  void dispose() {
    _baseName.dispose();
    for (final TextEditingController controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadFreeSpace() async {
    final int bytes = await widget.loadFreeBytes();
    if (!mounted) return;
    setState(() => _freeBytes = bytes);
  }

  Future<void> _probeAll() async {
    int next = 0;
    Future<void> worker() async {
      while (true) {
        final int index = next++;
        if (index >= _episodes.length) return;
        final Episode episode = _episodes[index];
        final String key = episode.ref.opaque;
        try {
          final DownloadEstimate estimate = await widget.loadEstimate(episode);
          if (!mounted) return;
          setState(() {
            _estimates[key] = estimate;
            _estimated[key] = estimate;
            _probing[key] = false;
          });
          _applyInitialHeight();
        } on Object {
          if (!mounted) return;
          setState(() => _probing[key] = false);
        }
      }
    }

    if (mounted) {
      setState(() {
        for (final Episode episode in _episodes) {
          _probing[episode.ref.opaque] = true;
        }
      });
    }
    await Future.wait(<Future<void>>[
      for (
        int index = 0;
        index < widget.probeConcurrency.clamp(1, 6) && index < _episodes.length;
        index++
      )
        worker(),
    ]);
  }

  /// The default quality when the source offers it, then the fallback, then
  /// whichever rendition is closest. Applied only at selection time.
  void _applyInitialHeight() {
    if (_picked) return;
    final List<ProbedQuality> options = _availableOptions();
    if (options.isEmpty) return;
    ProbedQuality? exact(int height) {
      for (final ProbedQuality option in options) {
        if (option.height == height) return option;
      }
      return null;
    }

    // Exact default first, then exact fallback, then the nearest to either.
    ProbedQuality? chosen = exact(widget.defaultQuality.height);
    chosen ??= exact(widget.fallbackQuality.height);
    if (chosen == null) {
      final List<int> heights = <int>[
        for (final ProbedQuality option in options)
          if (option.height > 0) option.height,
      ];
      final int? nearDefault = _nearest(heights, widget.defaultQuality.height);
      if (nearDefault != null) chosen = exact(nearDefault);
      if (chosen == null) {
        final int? nearFallback = _nearest(
          heights,
          widget.fallbackQuality.height,
        );
        if (nearFallback != null) chosen = exact(nearFallback);
      }
    }
    chosen ??= options.first;
    _height = chosen.height;
    _label = chosen.label;
  }

  /// One option per quality, with the best server of that quality kept.
  List<ProbedQuality> _availableOptions() {
    final Map<String, ProbedQuality> byKey = <String, ProbedQuality>{};
    for (final DownloadEstimate estimate in _estimated.values) {
      for (final ProbedQuality quality in estimate.qualities) {
        final String key = quality.height > 0
            ? 'h${quality.height}'
            : 'q${quality.label}';
        final ProbedQuality? existing = byKey[key];
        if (existing == null || _betterServer(quality, existing)) {
          byKey[key] = quality;
        }
      }
    }
    final List<ProbedQuality> options = byKey.values.toList(growable: false);
    if (options.isEmpty) return const <ProbedQuality>[];
    final List<int> order = <int>[for (int i = 0; i < options.length; i++) i];
    order.sort((int a, int b) {
      final int byHeight = options[b].height.compareTo(options[a].height);
      return byHeight != 0 ? byHeight : a.compareTo(b);
    });
    return <ProbedQuality>[for (final int i in order) options[i]];
  }

  /// A measured speed beats an unknown one, a faster server beats a slower
  /// one, and a known size beats an unknown one.
  static bool _betterServer(ProbedQuality a, ProbedQuality b) {
    if ((a.speedBps > 0) != (b.speedBps > 0)) return a.speedBps > 0;
    if (a.speedBps != b.speedBps) return a.speedBps > b.speedBps;
    if ((a.bytes != null) != (b.bytes != null)) return a.bytes != null;
    return false;
  }

  static int? _nearest(List<int> heights, int wanted) {
    if (heights.isEmpty) return null;
    if (heights.contains(wanted)) return wanted;
    int? lower;
    int? higher;
    for (final int height in heights) {
      if (height < wanted && (lower == null || height > lower)) lower = height;
      if (height > wanted && (higher == null || height < higher)) {
        higher = height;
      }
    }
    return lower ?? higher;
  }

  DownloadQuality _qualityOf(int height) => DownloadQuality.values.firstWhere(
    (DownloadQuality quality) => quality.height == height,
    orElse: () => DownloadQuality.p720,
  );

  String? _labelFor(Episode episode) {
    final String? chosen = _rowLabel[episode.ref.opaque] ?? _label;
    if (chosen != null) return chosen;
    final List<ProbedQuality> options = _availableOptions();
    return options.isEmpty ? null : options.first.label;
  }

  int _heightFor(Episode episode) {
    final String? label = _labelFor(episode);
    if (label != null) {
      for (final ProbedQuality quality in _availableOptions()) {
        if (quality.label == label) return quality.height;
      }
    }
    return _rowHeight[episode.ref.opaque] ??
        _height ??
        widget.defaultQuality.height;
  }

  ProbedQuality? _qualityFor(Episode episode) {
    final DownloadEstimate? estimate = _estimates[episode.ref.opaque];
    if (estimate == null || estimate.isEmpty) return null;
    return estimate.pickLabel(_labelFor(episode), _heightFor(episode));
  }

  int? _bytesFor(Episode episode) => _qualityFor(episode)?.bytes;

  bool? _approximateFor(Episode episode) => _qualityFor(episode)?.approximate;

  Duration? _durationFor(Episode episode) =>
      _estimates[episode.ref.opaque]?.duration ?? episode.duration;

  int? get _totalBytes {
    int total = 0;
    bool known = false;
    for (final Episode episode in _episodes) {
      final int? bytes = _bytesFor(episode);
      if (bytes == null) continue;
      known = true;
      total += bytes;
    }
    return known ? total : null;
  }

  Duration? get _totalDuration {
    Duration total = Duration.zero;
    bool known = false;
    for (final Episode episode in _episodes) {
      final Duration? duration = _durationFor(episode);
      if (duration == null) continue;
      known = true;
      total += duration;
    }
    return known ? total : null;
  }

  /// Enough free space for what is about to be written, keeping the reserve.
  bool? get _hasRoom {
    final int? total = _totalBytes;
    final int? free = _freeBytes;
    if (total == null || free == null) return null;
    return total + widget.storageReserveBytes <= free;
  }

  String _nameFor(Episode episode) {
    final String? custom = _customNames[episode.ref.opaque];
    if (custom != null && custom.trim().isNotEmpty) {
      return sanitizeDownloadName(custom);
    }
    if (!_multiple) return defaultDownloadName(widget.anime, episode);
    final String base = _baseName.text.trim().isEmpty
        ? widget.anime.title
        : _baseName.text.trim();
    return sanitizeDownloadName(
      widget.anime.type == AnimeType.movie ? base : '$base ${episode.number}',
    );
  }

  Future<void> _rename(Episode episode) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController controller = TextEditingController(
      text: _nameFor(episode),
    );
    final String? value = await AppSheets.dialog<String>(
      context,
      title: l10n.downloadRenameAction,
      content: TextField(
        controller: controller,
        autofocus: true,
        inputFormatters: const <TextInputFormatter>[_NameFormatter()],
        decoration: InputDecoration(hintText: l10n.downloadNameLabel),
      ),
      secondaryLabel: l10n.cancel,
      primaryLabel: l10n.saveAction,
      primaryValue: 'save',
    );
    final String name = controller.text.trim();
    controller.dispose();
    if (!mounted || value == null) return;
    setState(() {
      if (name.isEmpty) {
        _customNames.remove(episode.ref.opaque);
      } else {
        _customNames[episode.ref.opaque] = sanitizeDownloadName(name);
      }
    });
  }

  Future<void> _start({bool allowMobileOnce = false}) async {
    if (_busy) return;
    if (_availableOptions().isEmpty) return;
    setState(() => _busy = true);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Map<String, DownloadQuality> qualities = <String, DownloadQuality>{};
    final Map<String, String> names = <String, String>{};
    final Map<String, DownloadChoice> choices = <String, DownloadChoice>{};
    for (final Episode episode in _episodes) {
      final String key = episode.ref.opaque;
      final ProbedQuality? selected = _qualityFor(episode);
      final int height = selected?.height ?? _heightFor(episode);
      final String label =
          selected?.label ?? _labelFor(episode) ?? '${height}p';
      qualities[key] = _qualityOf(height);
      names[key] = _nameFor(episode);
      choices[key] = DownloadChoice(
        label: label,
        height: height,
        entryTag: selected?.entryTag,
        fileName: names[key],
      );
    }
    final DetailedDownloadStarter? detailed = allowMobileOnce
        ? (widget.onStartDetailedMobile ?? widget.onStartDetailed)
        : widget.onStartDetailed;
    try {
      if (detailed != null) {
        await detailed(choices);
      } else if (allowMobileOnce && widget.onStartMobile != null) {
        await widget.onStartMobile!(qualities, names);
      } else {
        await widget.onStart(qualities, names);
      }
      if (!mounted) return;
      final NavigatorState navigator = Navigator.of(context);
      AppToast.success(context, const ToastMessage(ToastKey.downloadStarted));
      navigator.pop();
    } on DownloadActionException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      final ToastMessage message = ToastMessage(
        ToastKey.downloadActionFailed,
        arg: error.failure.message(l10n),
      );
      if (error.failure == DownloadActionFailure.wifiOnly && !allowMobileOnce) {
        AppToast.error(
          context,
          message,
          actionLabel: ToastAction.continueOnMobile,
          onAction: () => unawaited(_start(allowMobileOnce: true)),
        );
      } else {
        AppToast.error(context, message);
      }
    } on Object {
      if (!mounted) return;
      setState(() => _busy = false);
      AppToast.error(
        context,
        ToastMessage(
          ToastKey.downloadActionFailed,
          arg: DownloadActionFailure.unknown.message(l10n),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<ProbedQuality> options = _availableOptions();
    final int? total = _totalBytes;
    final Duration? duration = _totalDuration;
    final bool? room = _hasRoom;
    final bool probing = _probing.values.any((bool active) => active);
    final bool approximate = _episodes.any(
      (Episode episode) => _approximateFor(episode) ?? false,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _header(theme, scheme, l10n),
                const SizedBox(height: AppSpacing.md),
                _qualityRows(options, theme, scheme, l10n, probing),
                const SizedBox(height: AppSpacing.md),
                if (_multiple) ...<Widget>[
                  TextField(
                    controller: _baseName,
                    inputFormatters: const <TextInputFormatter>[
                      _NameFormatter(),
                    ],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.downloadNameForAll,
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final Episode episode in _episodes)
                    _episodeRow(episode, theme, scheme, l10n),
                ] else
                  _singleName(theme, l10n),
              ],
            ),
          ),
        ),
        _footer(theme, scheme, l10n, total, duration, room, approximate),
      ],
    );
  }

  Widget _header(ThemeData theme, ColorScheme scheme, AppLocalizations l10n) {
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        EpisodeCover(
          wideUrl: widget.anime.bannerUrl,
          posterUrl: widget.anime.coverUrl,
          preferPoster: true,
          sourceId: widget.anime.ref.sourceId,
          animeKey: widget.anime.ref.key,
          width: 64,
          height: 96,
          radius: AppRadii.large,
          cacheWidth: (64 * ratio).round(),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AppTitleText(
                widget.anime.title,
                maxLines: 2,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                appNumbersOf(context).text(
                  _multiple
                      ? l10n.downloadEpisodesCount(_episodes.length)
                      : _episodes.first.number == 0
                      ? l10n.downloadAction
                      : l10n.episodeBadge(_episodes.first.number),
                ),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// One equal row per quality: quality, size, «● الأسرع» and a tick on the
  /// selected one. Rows keep the same columns, so sizes line up under sizes.
  Widget _qualityRows(
    List<ProbedQuality> options,
    ThemeData theme,
    ColorScheme scheme,
    AppLocalizations l10n,
    bool probing,
  ) {
    if (options.isEmpty) {
      return Text(
        probing ? l10n.downloadPreparing : l10n.downloadNoLinks,
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      );
    }
    final String? selectedLabel = _label;
    final int selectedHeight = _height ?? widget.defaultQuality.height;
    ProbedQuality? fastest;
    for (final ProbedQuality option in options) {
      if (option.speedBps <= 0) continue;
      if (fastest == null || option.speedBps > fastest.speedBps) {
        fastest = option;
      }
    }
    final Color fastColor = theme.brightness == Brightness.dark
        ? AppColors.successOnDark
        : AppColors.successOnLight;
    final AppNumbers numbers = appNumbersOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final ProbedQuality option in options)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
            child: Builder(
              builder: (BuildContext context) {
                final bool selected = selectedLabel != null
                    ? option.label == selectedLabel
                    : option.height == selectedHeight;
                return Material(
                  color: selected
                      ? scheme.primary.withValues(alpha: 0.12)
                      : scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(AppRadii.medium),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadii.medium),
                    onTap: () => setState(() {
                      _picked = true;
                      _height = option.height;
                      _label = option.label;
                    }),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              flex: 3,
                              child: Text(
                                option.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                option.bytes == null
                                    ? '—'
                                    : '${option.approximate ? '~' : ''}'
                                          '${formatFileSize(l10n, numbers, option.bytes!)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: identical(option, fastest)
                                  ? Row(
                                      children: <Widget>[
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: fastColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            l10n.downloadFastest,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                                  color:
                                                      scheme.onSurfaceVariant,
                                                ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            SizedBox(
                              width: 24,
                              child: selected
                                  ? Icon(
                                      AppIcons.check,
                                      size: 18,
                                      color: scheme.primary,
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _singleName(ThemeData theme, AppLocalizations l10n) {
    final Episode episode = _episodes.first;
    final TextEditingController controller = _controllerFor(episode);
    return TextField(
      controller: controller,
      inputFormatters: const <TextInputFormatter>[_NameFormatter()],
      onChanged: (String value) =>
          _customNames[episode.ref.opaque] = value.trim(),
      decoration: InputDecoration(
        labelText: l10n.downloadNameLabel,
        isDense: true,
      ),
    );
  }

  final Map<String, TextEditingController> _controllers =
      <String, TextEditingController>{};

  TextEditingController _controllerFor(Episode episode) {
    return _controllers.putIfAbsent(
      episode.ref.opaque,
      () => TextEditingController(
        text: defaultDownloadName(widget.anime, episode),
      ),
    );
  }

  /// The quality this episode really gets: the selected one when the source
  /// has it, otherwise the closest offer the source does have.
  String _actualLabel(Episode episode) {
    final ProbedQuality? quality = _qualityFor(episode);
    if (quality != null) return quality.label;
    return _labelFor(episode) ?? '${_heightFor(episode)}p';
  }

  Widget _episodeRow(
    Episode episode,
    ThemeData theme,
    ColorScheme scheme,
    AppLocalizations l10n,
  ) {
    final int height = _heightFor(episode);
    final ProbedQuality? quality = _qualityFor(episode);
    final int? bytes = quality?.bytes;
    final bool loading = _probing[episode.ref.opaque] ?? false;
    final AppNumbers numbers = appNumbersOf(context);
    final String label = _actualLabel(episode);
    final String badge = episode.number == 0
        ? l10n.downloadAction
        : numbers.text(l10n.episodeBadge(episode.number));
    final String size = bytes == null
        ? (loading ? '…' : '—')
        : '${quality?.approximate == true ? '~' : ''}'
              '${formatFileSize(l10n, numbers, bytes)}';

    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // «الحلقة 1 · 367 م.ب»: one line, in the direction of the
                // interface, with exactly one size for this episode.
                AppTitleText(
                  '$badge · $size',
                  maxLines: 1,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _nameFor(episode),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.start,
                  textDirection: AppTitleText.directionOf(_nameFor(episode)),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: l10n.downloadSelectQuality,
            initialValue: label,
            onSelected: (String value) {
              final ProbedQuality? option = _availableOptions()
                  .cast<ProbedQuality?>()
                  .firstWhere(
                    (ProbedQuality? item) => item?.label == value,
                    orElse: () => null,
                  );
              setState(() {
                _rowLabel[episode.ref.opaque] = value;
                _rowHeight[episode.ref.opaque] = option?.height ?? height;
              });
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              for (final ProbedQuality option in _availableOptions())
                PopupMenuItem<String>(
                  value: option.label,
                  child: Text(
                    option.label,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: option.label == label
                          ? FontWeight.w700
                          : null,
                    ),
                  ),
                ),
            ],
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Icon(
                    AppIcons.caretDown,
                    size: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: () => _rename(episode),
            tooltip: l10n.downloadRenameAction,
            visualDensity: VisualDensity.compact,
            iconSize: 17,
            icon: const Icon(AppIcons.pencilSimple),
          ),
        ],
      ),
    );
  }

  Widget _footer(
    ThemeData theme,
    ColorScheme scheme,
    AppLocalizations l10n,
    int? total,
    Duration? duration,
    bool? room,
    bool approximate,
  ) {
    final AppNumbers numbers = appNumbersOf(context);
    final String size = total == null
        ? '—'
        : '${approximate ? '~' : ''}${formatFileSize(l10n, numbers, total)}';
    final String clock = formatClock(duration, numbers);
    final String free = _freeBytes == null
        ? '—'
        : formatFileSize(l10n, numbers, _freeBytes!);
    final String totalLine = <String>[
      l10n.downloadTotalLine(size),
      if (clock.isNotEmpty) clock,
    ].join(' • ');
    final bool probing = _probing.values.any((bool active) => active);
    final bool noQualities = _availableOptions().isEmpty && !probing;
    final bool waiting = probing && _availableOptions().isEmpty;
    final bool blocked = room == false || noQualities;

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.25)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    totalLine,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    l10n.downloadFreeSpace(free),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: blocked ? scheme.error : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: _busy || blocked || waiting ? null : _start,
                icon: const Icon(AppIcons.downloadSimple, size: 18),
                label: Text(
                  numbers.text(l10n.downloadSelectedCount(_episodes.length)),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  shape: const StadiumBorder(),
                ),
              ),
            ),
            if (blocked) ...<Widget>[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                noQualities ? l10n.downloadNoLinks : l10n.downloadStorageFull,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Strips the characters a shared file name cannot carry, while typing.
class _NameFormatter extends TextInputFormatter {
  const _NameFormatter();

  static final RegExp _invalid = RegExp(r'[/\\:*?"<>|\u0000-\u001f]');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    String text = newValue.text.replaceAll(_invalid, ' ');
    text = text.replaceAll(RegExp(r'\s{2,}'), ' ');
    if (text.length > 110) text = text.substring(0, 110);
    if (text == newValue.text) return newValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
