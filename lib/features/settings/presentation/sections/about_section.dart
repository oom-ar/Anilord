import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/l10n/locale_controller.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/settings/app_settings.dart';
import 'package:anilord/core/sources/config/source_config.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/theme/theme_controller.dart';
import 'package:anilord/core/updates/app_update.dart';
import 'package:anilord/core/updates/app_update_sheet.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:anilord/core/updates/update_download.dart';
import 'package:anilord/core/updates/update_logic.dart';
import 'package:anilord/core/updates/whats_new_screen.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/downloads/domain/download_preferences.dart';
import 'package:anilord/features/notifications/data/notification_settings_controller.dart';
import 'package:anilord/features/player/domain/player_preferences.dart';
import 'package:anilord/features/settings/data/app_update_service.dart';
import 'package:anilord/features/settings/presentation/widgets/settings_group.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

final appInfoProvider = FutureProvider<PackageInfo>(
  (ref) => PackageInfo.fromPlatform(),
);

class AboutSection extends ConsumerStatefulWidget {
  const AboutSection({super.key});

  @override
  ConsumerState<AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends ConsumerState<AboutSection> {
  bool _checking = false;

  String get _version =>
      UpdateCenter.instance.state.value.currentVersion.isNotEmpty
      ? UpdateCenter.instance.state.value.currentVersion
      : ref.read(appInfoProvider).asData?.value.version ?? '';

  Future<void> _checkUpdates() async {
    if (_checking) return;
    setState(() => _checking = true);
    final UpdateCheckOutcome outcome = await UpdateCenter.instance.check(
      manual: true,
    );
    if (!mounted) return;
    setState(() => _checking = false);
    switch (outcome) {
      case UpdateCheckOutcome.failed:
        AppToast.warning(context, const ToastMessage(ToastKey.updateCheckFailed));
      case UpdateCheckOutcome.upToDate:
        AppToast.info(context, const ToastMessage(ToastKey.upToDate));
      case UpdateCheckOutcome.updateAvailable:
        await _openUpdateSheet();
    }
  }

  Future<void> _openUpdateSheet() async {
    final UpdateCenterState center = UpdateCenter.instance.state.value;
    final String? latest = center.latestVersion;
    final String current = _version;
    if (latest == null || current.isEmpty) return;
    AppRelease? release = center.latestRelease;
    if (release == null ||
        compareAppVersions(release.version, latest) != 0) {
      release = await AppUpdateService.instance.releaseForVersion(latest);
    }
    if (!mounted) return;
    await AppUpdateSheet.show(
      update: AppUpdate(
        version: displayVersion(latest),
        currentVersion: current,
        mandatory: false,
        url: release?.pageUrl.isNotEmpty == true
            ? release!.pageUrl
            : kReleasesUrl,
      ),
      release: release,
    );
  }

  Future<void> _installNow() async {
    await UpdateDownloadManager.instance.install();
  }

  Future<void> _openChangelog() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppRelease? release = await AppUpdateService.instance
        .releaseForVersion(_version);
    if (!mounted) return;
    if (release == null || release.displayNotes.isEmpty) {
      AppToast.info(context, const ToastMessage(ToastKey.changelogEmpty));
      return;
    }
    await AppSheets.raw<void>(
      context,
      builder: (BuildContext context) => _ReleaseSheet(
        release: release,
        title: l10n.settingsChangelog,
      ),
    );
  }

  /// Resets every preference to its default. The library, downloads, watch
  /// progress and account are not preferences and stay untouched.
  Future<void> _resetSettings() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool? confirmed = await AppSheets.dialog<bool>(
      context,
      title: l10n.settingsResetTitle,
      message: l10n.settingsResetBody,
      primaryLabel: l10n.settingsReset,
      primaryValue: true,
      secondaryLabel: l10n.cancel,
      secondaryValue: false,
    );
    if (confirmed != true || !mounted) return;

    await ref.read(appSettingsProvider.notifier).reset();
    if (!mounted) return;
    await ref
        .read(themeControllerProvider.notifier)
        .select(AppThemeMode.system);
    if (!mounted) return;
    await ref.read(amoledModeProvider.notifier).setEnabled(false);
    if (!mounted) return;
    await ref.read(localeControllerProvider.notifier).select(defaultLocale);
    if (!mounted) return;
    await ref
        .read(playerPreferencesProvider.notifier)
        .update(const PlayerPreferences());
    if (!mounted) return;
    await ref
        .read(downloadPreferencesProvider.notifier)
        .update(const DownloadPreferences());
    if (!mounted) return;
    final notifier = ref.read(notificationSettingsProvider.notifier);
    await notifier.setQuietHours(false);
    if (!mounted) return;
    await notifier.setQuietFrom(0);
    if (!mounted) return;
    await notifier.setQuietTo(8 * 60);
    if (!mounted) return;
    final current = ref.read(notificationSettingsProvider);
    if (!current.newEpisodes) await notifier.setNewEpisodes(true);
    if (!mounted) return;
    if (!current.libraryAlerts) await notifier.setLibraryAlerts(true);
    if (!mounted) return;
    if (!current.updateReminders) await notifier.setUpdateReminders(true);
    if (mounted) {
      AppToast.success(context, const ToastMessage(ToastKey.settingsReset));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    ref.watch(appInfoProvider);

    return ValueListenableBuilder<UpdateCenterState>(
      valueListenable: UpdateCenter.instance.state,
      builder: (BuildContext context, UpdateCenterState center, _) {
        final UpdateDownloadState download = center.download;
        final bool showsUpdateRow = center.updateAvailable;
        final bool newBadge = center.badgeVisible;
        return SettingsSection(
          title: l10n.settingsSectionAbout,
          children: <Widget>[
            if (showsUpdateRow)
              _HighlightedUpdateRow(
                center: center,
                download: download,
                onTap: download.isReady ? _installNow : _openUpdateSheet,
                installLabel: l10n.updateInstallNow,
                updateLabel: l10n.updateDownload,
              ),
            SettingsRow(
              icon: AppIcons.arrowClockwise,
              title: l10n.settingsCheckUpdates,
              onTap: _checking ? null : _checkUpdates,
              trailing: _checking
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.primary,
                      ),
                    )
                  : null,
            ),
            SettingsRow(
              icon: AppIcons.sparkle,
              title: l10n.settingsWhatsNew,
              onTap: () => context.push(AppRoutes.whatsNew),
              trailing: newBadge ? NewBadgeChip(label: l10n.newBadge) : null,
            ),
            SettingsRow(
              icon: AppIcons.fileText,
              title: l10n.settingsChangelog,
              onTap: _openChangelog,
            ),
            SettingsSwitchRow(
              icon: AppIcons.arrowCircleDown,
              title: l10n.updateAutoUpdate,
              value: center.autoUpdate,
              onChanged: (bool value) =>
                  UpdateCenter.instance.setAutoUpdate(value),
            ),
            SettingsSwitchRow(
              icon: AppIcons.wifiHigh,
              title: l10n.updateAutoUpdateWifiOnly,
              value: center.wifiOnly,
              enabled: center.autoUpdate,
              onChanged: (bool value) =>
                  UpdateCenter.instance.setWifiOnly(value),
            ),
            SettingsRow(
              icon: AppIcons.arrowCounterClockwise,
              title: l10n.settingsReset,
              destructive: true,
              onTap: _resetSettings,
            ),
          ],
        );
      },
    );
  }
}

/// The update row that stays highlighted until the new build is installed.
class _HighlightedUpdateRow extends StatelessWidget {
  const _HighlightedUpdateRow({
    required this.center,
    required this.download,
    required this.onTap,
    required this.installLabel,
    required this.updateLabel,
  });

  final UpdateCenterState center;
  final UpdateDownloadState download;
  final VoidCallback onTap;
  final String installLabel;
  final String updateLabel;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool sameVersion =
        download.version.isNotEmpty &&
        center.latestVersion != null &&
        compareAppVersions(download.version, center.latestVersion!) == 0;
    final UpdateDownloadPhase phase = sameVersion
        ? download.phase
        : UpdateDownloadPhase.idle;
    final int? percent = sameVersion ? download.percent : null;
    final String subtitle = switch (phase) {
      UpdateDownloadPhase.downloading =>
        percent == null
            ? l10n.updateDownloadingLabel
            : '${l10n.updateDownloadingLabel} $percent%',
      UpdateDownloadPhase.paused => l10n.downloadPaused,
      UpdateDownloadPhase.verifying => l10n.updateVerifying,
      UpdateDownloadPhase.readyToInstall => l10n.updateReadyToInstall,
      UpdateDownloadPhase.failed => l10n.updateDownloadFailed,
      _ => l10n.updateSheetSubtitle,
    };
    return ColoredBox(
      color: scheme.primary.withValues(alpha: 0.08),
      child: SettingsRow(
        icon: AppIcons.arrowCircleDown,
        title: l10n.updateAvailableVersion(
          displayVersion(center.latestVersion ?? ''),
        ),
        subtitle: subtitle,
        onTap: onTap,
        trailing: FilledButton.tonal(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            minimumSize: const Size(0, 34),
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadii.pillShape,
            ),
          ),
          child: Text(
            phase == UpdateDownloadPhase.readyToInstall
                ? installLabel
                : updateLabel,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _ReleaseSheet extends StatelessWidget {
  const _ReleaseSheet({required this.release, required this.title});

  final AppRelease release;
  final String title;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.3),
                  borderRadius: AppRadii.pillShape,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.start,
            ),
            const SizedBox(height: AppSpacing.md),
            Flexible(
              child: SingleChildScrollView(
                child: Text(
                  release.displayNotes.isEmpty
                      ? l10n.changelogEmpty
                      : release.displayNotes,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.7,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
