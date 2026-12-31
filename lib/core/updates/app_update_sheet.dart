import 'dart:async';

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_navigator.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/updates/app_update.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:anilord/core/updates/update_download.dart';
import 'package:anilord/core/updates/update_logic.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/features/settings/data/app_update_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// How the update card closed.
enum AppUpdateOutcome {
  /// The user asked to be reminded later.
  later,

  /// The installer was opened.
  installed,

  /// The sheet was dragged away or the backdrop was tapped.
  dismissed,
}

/// The update card: the logo, both versions, the size, the notes split into
/// «جديد» and «إصلاحات», and a download bar with pause, resume, cancel and
/// retry. The download itself belongs to [UpdateDownloadManager], so closing
/// the card or the app never stops it.
class AppUpdateSheet extends StatefulWidget {
  const AppUpdateSheet({required this.update, this.release, super.key});

  final AppUpdate update;

  /// The published release, when it could be read: it carries the size and
  /// the notes.
  final AppRelease? release;

  /// Shows the card over the whole app.
  ///
  /// The navigator's overlay is always below the navigator itself, so the card
  /// is pushed even when the caller sits above the navigator.
  static Future<AppUpdateOutcome> show({
    required AppUpdate update,
    AppRelease? release,
  }) async {
    final BuildContext? host = appNavigatorKey.currentState?.overlay?.context;
    if (host == null) return AppUpdateOutcome.dismissed;
    final AppUpdateOutcome? outcome =
        await AppSheets.centered<AppUpdateOutcome>(
          host,
          dismissible: !update.mandatory,
          builder: (BuildContext context) =>
              AppUpdateSheet(update: update, release: release),
        );
    return outcome ?? AppUpdateOutcome.dismissed;
  }

  @override
  State<AppUpdateSheet> createState() => _AppUpdateSheetState();
}

class _AppUpdateSheetState extends State<AppUpdateSheet> {
  bool _permissionNeeded = false;
  bool _installFailed = false;
  bool _openingPage = false;

  UpdateDownloadManager get _manager => UpdateDownloadManager.instance;

  Future<void> _startOrResume() async {
    final AppRelease? release = widget.release;
    final AppAsset? asset = release?.apkAsset();
    if (release == null || asset == null) {
      await _openPage();
      return;
    }
    setState(() {
      _installFailed = false;
      _permissionNeeded = false;
    });
    final UpdateDownloadState current = _manager.state.value;
    if (current.version == release.version &&
        current.canResume &&
        current.url == asset.url) {
      await _manager.retry();
      return;
    }
    await _manager.start(release: release, asset: asset);
  }

  Future<void> _install() async {
    final UpdateInstallResult result = await _manager.install();
    if (!mounted) return;
    switch (result) {
      case UpdateInstallResult.opened:
        Navigator.of(context).pop<AppUpdateOutcome>(AppUpdateOutcome.installed);
      case UpdateInstallResult.permissionRequested:
        setState(() {
          _permissionNeeded = true;
          _installFailed = false;
        });
      case UpdateInstallResult.failed:
        setState(() => _installFailed = true);
    }
  }

  Future<void> _openPage() async {
    if (_openingPage) return;
    _openingPage = true;
    final Uri? uri = Uri.tryParse(widget.update.url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    _openingPage = false;
    if (mounted && uri != null) {
      Navigator.of(context).pop<AppUpdateOutcome>(AppUpdateOutcome.installed);
    }
  }

  String _sizeText(AppLocalizations l10n, AppNumbers numbers, int bytes) {
    if (bytes <= 0) return '';
    if (bytes >= 1024 * 1024) {
      final double value = bytes / (1024 * 1024);
      return l10n.sizeMb(
        numbers.decimal(value, fractionDigits: value >= 10 ? 0 : 1),
      );
    }
    final double value = bytes / 1024;
    return l10n.sizeKb(
      numbers.decimal(value, fractionDigits: value >= 10 ? 0 : 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppNumbers numbers = appNumbersOf(context);
    final AppRelease? release = widget.release;
    final AppAsset? asset = release?.apkAsset();
    final String size = _sizeText(l10n, numbers, asset?.size ?? 0);
    final ReleaseNotes notes =
        release?.parsedNotes ?? const ReleaseNotes();

    return ValueListenableBuilder<UpdateCenterState>(
      valueListenable: UpdateCenter.instance.state,
      builder:
          (
            BuildContext context,
            UpdateCenterState center,
            Widget? _,
          ) => ValueListenableBuilder<UpdateDownloadState>(
      valueListenable: _manager.state,
      builder: (BuildContext context, UpdateDownloadState download, _) {
        final bool required =
            (widget.update.mandatory && !widget.update.minimumDriven) ||
            center.mandatoryUpdateAvailable;
        final bool sameVersion =
            download.version.isNotEmpty &&
            compareAppVersions(download.version, widget.update.version) == 0;
        final UpdateDownloadPhase phase = sameVersion
            ? download.phase
            : UpdateDownloadPhase.idle;
        final int? percent = sameVersion ? download.percent : null;
        final bool showsBar =
            sameVersion &&
            (phase == UpdateDownloadPhase.downloading ||
                phase == UpdateDownloadPhase.paused ||
                phase == UpdateDownloadPhase.verifying ||
                phase == UpdateDownloadPhase.readyToInstall ||
                phase == UpdateDownloadPhase.failed);

        return PopScope(
          canPop: !required,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Center(
                    child: Image(
                      image: ResizeImage(
                        AssetImage('assets/branding/logo_mark.png'),
                        width: 216,
                      ),
                      width: 72,
                      height: 72,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    required
                        ? l10n.updateRequiredTitle
                        : l10n.updateSheetTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    required
                        ? l10n.updateRequiredBody(widget.update.version)
                        : l10n.updateSheetSubtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _VersionChip(
                          label: l10n.updateCurrentVersion,
                          value: widget.update.currentVersion,
                          muted: true,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                        ),
                        child: Icon(
                          AppIcons.arrowRight,
                          size: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Expanded(
                        child: _VersionChip(
                          label: l10n.updateNewVersion,
                          value: widget.update.version,
                        ),
                      ),
                    ],
                  ),
                  if (size.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          AppIcons.arrowCircleDown,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${l10n.updateSizeLabel}: $size',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  if (notes.isEmpty)
                    _NotesBlock(
                      title: l10n.updateHighlightsTitle,
                      lines: <String>[l10n.updateHighlightsFallback],
                      accent: scheme.primary,
                    )
                  else ...<Widget>[
                    if (notes.newItems.isNotEmpty)
                      _NotesBlock(
                        title: l10n.updateNotesNew,
                        lines: notes.newItems,
                        accent: scheme.primary,
                      ),
                    if (notes.fixItems.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      _NotesBlock(
                        title: l10n.updateNotesFixes,
                        lines: notes.fixItems,
                        accent: scheme.tertiary,
                      ),
                    ],
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  if (showsBar) ...<Widget>[
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        end: percent == null ? 0 : percent / 100,
                      ),
                      duration: AppDurations.fast,
                      curve: AppCurves.standard,
                      builder:
                          (
                            BuildContext context,
                            double value,
                            Widget? child,
                          ) => ClipRRect(
                            borderRadius: AppRadii.pillShape,
                            child: LinearProgressIndicator(
                              value: percent == null ? null : value,
                              minHeight: 8,
                              color: scheme.primary,
                              backgroundColor:
                                  scheme.surfaceContainerHighest,
                            ),
                          ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            switch (phase) {
                              UpdateDownloadPhase.readyToInstall =>
                                l10n.updateReadyToInstall,
                              UpdateDownloadPhase.paused =>
                                l10n.downloadPaused,
                              UpdateDownloadPhase.verifying =>
                                l10n.updateVerifying,
                              UpdateDownloadPhase.failed =>
                                l10n.updateDownloadFailed,
                              _ => l10n.updateDownloadingLabel,
                            },
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: phase == UpdateDownloadPhase.failed
                                  ? scheme.error
                                  : scheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ),
                        if (percent != null &&
                            phase != UpdateDownloadPhase.failed)
                          Text(
                            numbers.text(
                              l10n.updateDownloadPercent(percent),
                            ),
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (_permissionNeeded) ...<Widget>[
                    Text(
                      l10n.updatePermissionNeeded,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (_installFailed) ...<Widget>[
                    Text(
                      l10n.updateInstallFailed,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (phase == UpdateDownloadPhase.readyToInstall)
                    FilledButton(
                      onPressed: _install,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppRadii.pillShape,
                        ),
                        textStyle: theme.textTheme.labelLarge,
                      ),
                      child: Text(l10n.updateInstallNow),
                    )
                  else if (phase == UpdateDownloadPhase.downloading)
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _manager.pause,
                            icon: const Icon(AppIcons.pause, size: 16),
                            label: Text(l10n.pause),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _manager.cancel,
                            child: Text(l10n.cancel),
                          ),
                        ),
                      ],
                    )
                  else if (phase == UpdateDownloadPhase.paused ||
                      phase == UpdateDownloadPhase.verifying)
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: FilledButton(
                            onPressed: phase == UpdateDownloadPhase.paused
                                ? _manager.resume
                                : null,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              shape: const RoundedRectangleBorder(
                                borderRadius: AppRadii.pillShape,
                              ),
                            ),
                            child: Text(l10n.updateResumeAction),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        OutlinedButton(
                          onPressed: _manager.cancel,
                          child: Text(l10n.cancel),
                        ),
                      ],
                    )
                  else ...<Widget>[
                    FilledButton(
                      onPressed: _startOrResume,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppRadii.pillShape,
                        ),
                        textStyle: theme.textTheme.labelLarge,
                      ),
                      child: Text(
                        phase == UpdateDownloadPhase.failed
                            ? l10n.updateRetryAction
                            : required
                            ? l10n.updateNowAction
                            : l10n.updateDownload,
                      ),
                    ),
                    if (phase == UpdateDownloadPhase.failed) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      TextButton(
                        onPressed: _openPage,
                        child: Text(l10n.updateOpenPage),
                      ),
                    ],
                  ],
                  if (!required) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    TextButton(
                      // Closing the card leaves any running download alone.
                      onPressed: () => Navigator.of(
                        context,
                      ).pop<AppUpdateOutcome>(AppUpdateOutcome.later),
                      child: Text(l10n.updateLaterAction),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
    );
  }
}

class _NotesBlock extends StatelessWidget {
  const _NotesBlock({
    required this.title,
    required this.lines,
    required this.accent,
  });

  final String title;
  final List<String> lines;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: accent,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final String line in lines)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    line,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One version, named above its number.
class _VersionChip extends StatelessWidget {
  const _VersionChip({
    required this.label,
    required this.value,
    this.muted = false,
  });

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: muted
            ? scheme.surfaceContainerHighest
            : scheme.primary.withValues(alpha: 0.1),
        borderRadius: AppRadii.mediumShape,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            textDirection: TextDirection.ltr,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: muted ? scheme.onSurfaceVariant : scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}
