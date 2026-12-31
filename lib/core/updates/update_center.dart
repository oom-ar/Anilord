import 'dart:async';
import 'dart:convert';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/diagnostics/diagnostics_log.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/updates/update_download.dart';
import 'package:anilord/core/updates/update_logic.dart';
import 'package:anilord/features/notifications/data/notification_inbox.dart';
import 'package:anilord/features/notifications/data/notification_service.dart';
import 'package:anilord/features/notifications/data/notification_worker.dart';
import 'package:anilord/features/notifications/domain/app_notification.dart';
import 'package:anilord/features/notifications/domain/notification_preferences.dart';
import 'package:anilord/features/settings/data/app_update_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The task name the background update check runs under.
const String kUpdateCheckTask = 'anilord_update_check';

/// Merges a freshly fetched release list into the cached one.
///
/// The cache never goes back to an older release: a version already stored
/// is kept when the fetch does not include it or returns a lower one. The
/// result is sorted newest first and capped at [limit] rows.
List<AppRelease> mergeReleaseCache(
  List<AppRelease> cached,
  List<AppRelease> fetched, {
  int limit = 30,
}) {
  final Map<String, AppRelease> byVersion = <String, AppRelease>{};
  for (final AppRelease release in cached) {
    final String key = displayVersion(release.version);
    final AppRelease? existing = byVersion[key];
    if (existing == null ||
        compareAppVersions(release.version, existing.version) > 0 ||
        (release.assets.isNotEmpty && existing.assets.isEmpty)) {
      byVersion[key] = release;
    }
  }
  for (final AppRelease release in fetched) {
    final String key = displayVersion(release.version);
    final AppRelease? existing = byVersion[key];
    if (existing == null ||
        compareAppVersions(release.version, existing.version) > 0) {
      byVersion[key] = release;
      continue;
    }
    if (compareAppVersions(release.version, existing.version) == 0) {
      // Same version: keep the stored notes and only fill what is missing,
      // so a stale response never replaces a newer cached description.
      final bool needsNotes = existing.notes.trim().isEmpty;
      final bool needsAssets = existing.assets.isEmpty && release.assets.isNotEmpty;
      final bool needsPage = existing.pageUrl.isEmpty && release.pageUrl.isNotEmpty;
      if (needsNotes || needsAssets || needsPage) {
        byVersion[key] = AppRelease(
          version: existing.version,
          notes: needsNotes ? release.notes : existing.notes,
          assets: needsAssets ? release.assets : existing.assets,
          pageUrl: needsPage ? release.pageUrl : existing.pageUrl,
          publishedAt: existing.publishedAt ?? release.publishedAt,
        );
      }
    }
  }
  final List<AppRelease> merged = byVersion.values.toList()
    ..sort(
      (AppRelease a, AppRelease b) =>
          compareAppVersions(b.version, a.version),
    );
  return merged.length > limit ? merged.sublist(0, limit) : merged;
}

/// The newest version the app knows about: the cached releases and the last
/// stored latest version, so a failed network call never loses an update.
String? latestKnownVersion(
  SharedPreferences prefs,
  List<AppRelease> releases,
) {
  String? best = prefs.getString(StorageKeys.updateLatestVersion);
  for (final AppRelease release in releases) {
    if (best == null || isNewerVersion(release.version, best)) {
      best = release.version;
    }
  }
  return best;
}

/// Reads the cached release history from [prefs].
List<AppRelease> cachedReleases(SharedPreferences prefs) =>
    AppUpdateService.parseCachedReleases(
      prefs.getString(StorageKeys.updateReleaseCache),
    );

/// Loads the releases, persists the merge and updates the newest known
/// version. Returns the merged list (empty when the network failed and the
/// cache was empty too).
Future<List<AppRelease>> refreshReleaseCache(
  SharedPreferences prefs, {
  AppUpdateService? service,
  List<AppRelease>? fetched,
}) async {
  final List<AppRelease> before = cachedReleases(prefs);
  final List<AppRelease> incoming =
      fetched ?? await (service ?? AppUpdateService.instance).releases();
  if (incoming.isEmpty) return before;
  final List<AppRelease> merged = mergeReleaseCache(before, incoming);
  await prefs.setString(
    StorageKeys.updateReleaseCache,
    AppUpdateService.encodeReleases(merged),
  );
  final String? best = latestKnownVersion(prefs, merged);
  if (best != null) {
    final String? stored = prefs.getString(StorageKeys.updateLatestVersion);
    if (stored == null || isNewerVersion(best, stored)) {
      await prefs.setString(StorageKeys.updateLatestVersion, best);
    }
  }
  return merged;
}

AppLocalizations _l10nFor(SharedPreferences prefs) {
  final String? code = prefs.getString(StorageKeys.locale);
  return lookupAppLocalizations(
    code == 'en' ? const Locale('en') : const Locale('ar'),
  );
}

Future<void> _ensureNotificationService(SharedPreferences prefs) async {
  if (NotificationService.instance.isReady) return;
  final AppLocalizations l10n = _l10nFor(prefs);
  try {
    await NotificationService.instance.initialize(
      episodesChannelName: l10n.notificationNewEpisodesChannel,
      libraryChannelName: l10n.notificationLibraryChannel,
      downloadsChannelName: l10n.downloadNotificationChannel,
      updatesChannelName: l10n.updateNotificationChannel,
    );
  } on Object {
    // The update card in the app still tells the user.
  }
}

/// Posts the update notification when a newer release exists and the reminder
/// is due. The same notification id is used each time, so reminders replace
/// themselves instead of stacking. It also clears everything once the
/// installed build is no longer older than the release.
Future<void> announceUpdateIfDue({
  required SharedPreferences prefs,
  required String installedVersion,
  required AppRelease release,
  DateTime? now,
}) async {
  final DateTime at = now ?? DateTime.now();
  final NotificationPreferences alerts = NotificationPreferences.load(prefs);
  if (!isNewerVersion(release.version, installedVersion)) {
    final String? reminded = prefs.getString(StorageKeys.updateReminderVersion);
    if (reminded != null) {
      await prefs.remove(StorageKeys.updateReminderAt);
      await prefs.remove(StorageKeys.updateReminderVersion);
    }
    await NotificationService.instance.cancelUpdateNotifications();
    return;
  }
  if (!alerts.updateReminders) return;
  final String? lastVersion = prefs.getString(StorageKeys.updateReminderVersion);
  final int lastMs = prefs.getInt(StorageKeys.updateReminderAt) ?? 0;
  final DateTime? lastAt = lastMs > 0
      ? DateTime.fromMillisecondsSinceEpoch(lastMs)
      : null;
  // A new release is announced at once; the same release reminds every 3h.
  if (lastVersion == release.version &&
      !isUpdateReminderDue(lastNotifiedAt: lastAt, now: at)) {
    return;
  }
  await _ensureNotificationService(prefs);
  final AppLocalizations l10n = _l10nFor(prefs);
  final String version = displayVersion(release.version);
  final String title = l10n.updateNotificationTitle;
  final String body = l10n.updateNotificationBody(version);
  await NotificationService.instance.showUpdateReminder(
    title: title,
    body: body,
  );
  await addToNotificationInbox(
    prefs,
    AppNotification(
      id: 'app-update:$version',
      kind: AppNotificationKind.appUpdate,
      title: title,
      body: body,
      route: '/settings',
      createdAt: at,
    ),
  );
  await prefs.setString(StorageKeys.updateReminderVersion, release.version);
  await prefs.setInt(
    StorageKeys.updateReminderAt,
    at.millisecondsSinceEpoch,
  );
  await prefs.setString(StorageKeys.updateNotifiedVersion, release.version);
}

/// Records the first open after an update and arms the 12-hour «جديد» badge
/// and the one-time «ما الجديد» screen. A first install only sets a baseline.
Future<bool> recordOpenForVersion({
  required SharedPreferences prefs,
  required String currentVersion,
  DateTime? now,
}) async {
  final DateTime at = now ?? DateTime.now();
  final String? lastRun = prefs.getString(StorageKeys.updateLastRunVersion);
  if (lastRun == null) {
    await prefs.setString(StorageKeys.updateLastRunVersion, currentVersion);
    return false;
  }
  if (compareAppVersions(lastRun, currentVersion) == 0) return false;
  await prefs.setString(StorageKeys.updateLastRunVersion, currentVersion);
  if (!isNewerVersion(currentVersion, lastRun)) return false;
  await prefs.setString(StorageKeys.updateBadgeVersion, currentVersion);
  await prefs.setInt(
    StorageKeys.updateBadgeStartedAt,
    at.millisecondsSinceEpoch,
  );
  await prefs.setBool(StorageKeys.updateWhatsNewPending, true);
  return true;
}

/// Whether the «جديد» badge is still inside its window for [currentVersion].
bool shouldShowNewBadge({
  required SharedPreferences prefs,
  required String currentVersion,
  DateTime? now,
}) {
  final String? version = prefs.getString(StorageKeys.updateBadgeVersion);
  if (version == null ||
      compareAppVersions(version, currentVersion) != 0) {
    return false;
  }
  final int startedMs = prefs.getInt(StorageKeys.updateBadgeStartedAt) ?? 0;
  if (startedMs <= 0) return false;
  return isNewBadgeVisible(
    startedAt: DateTime.fromMillisecondsSinceEpoch(startedMs),
    now: now ?? DateTime.now(),
  );
}

/// Called when the settings tab opens: clears the green dot for the release
/// the user just saw. A newer release brings the dot back.
Future<void> markSettingsUpdateSeen(SharedPreferences prefs) async {
  final String? latest = prefs.getString(StorageKeys.updateLatestVersion);
  if (latest == null || latest.isEmpty) return;
  await prefs.setString(StorageKeys.updateDotDismissedVersion, latest);
}

/// The background check entry point, called from the WorkManager isolate.
abstract final class UpdateBackgroundRunner {
  static Future<void> run() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      String current = '';
      try {
        final PackageInfo info = await PackageInfo.fromPlatform();
        current = info.version;
      } on Object {
        current = '';
      }
      if (current.isEmpty) return;
      final List<AppRelease> releases = await refreshReleaseCache(prefs);
      if (releases.isEmpty) return;
      final AppRelease latest = releases.first;
      await announceUpdateIfDue(
        prefs: prefs,
        installedVersion: current,
        release: latest,
      );
    } on Object catch (error, stack) {
      DiagnosticsLog.instance.error('update', error, stack);
    }
  }
}

/// Registers the periodic update check. WorkManager keeps it across reboots
/// and app kills, and the unique name makes repeated calls idempotent.
abstract final class UpdateScheduler {
  static bool _scheduled = false;

  static Future<void> ensureScheduled() async {
    if (_scheduled) return;
    try {
      await NotificationScheduler.initialize();
      await NotificationScheduler.backend.registerPeriodic(
        uniqueName: kUpdateCheckTask,
        taskName: kUpdateCheckTask,
        frequency: kUpdateCheckInterval,
        requiresBatteryNotLow: false,
        update: true,
      );
      _scheduled = true;
    } on Object catch (error) {
      DiagnosticsLog.instance.error('update', error);
    }
  }

  @visibleForTesting
  static void debugReset() => _scheduled = false;
}

/// One snapshot of everything the update interface shows.
@immutable
class UpdateCenterState {
  const UpdateCenterState({
    this.currentVersion = '',
    this.latestRelease,
    this.latestVersion,
    this.outcome,
    this.checking = false,
    this.releases = const <AppRelease>[],
    this.dotVisible = false,
    this.badgeVisible = false,
    this.whatsNewPending = false,
    this.autoUpdate = false,
    this.wifiOnly = true,
    this.download = const UpdateDownloadState(),
    this.minimumVersion = '',
  });

  final String currentVersion;
  final AppRelease? latestRelease;
  final String? latestVersion;
  final UpdateCheckOutcome? outcome;
  final bool checking;
  final List<AppRelease> releases;
  final bool dotVisible;
  final bool badgeVisible;
  final bool whatsNewPending;
  final bool autoUpdate;
  final bool wifiOnly;
  final UpdateDownloadState download;

  /// The lowest version an admin allows, stored locally too so turning the
  /// internet off never skips the required update.
  final String minimumVersion;

  bool get updateAvailable => shouldHighlightUpdateRow(
    currentVersion: currentVersion,
    latestVersion: latestVersion,
  );

  bool get mandatoryUpdateAvailable =>
      minimumVersion.isNotEmpty &&
      currentVersion.isNotEmpty &&
      compareAppVersions(currentVersion, minimumVersion) < 0;

  UpdateCenterState copyWith({
    String? currentVersion,
    AppRelease? latestRelease,
    String? latestVersion,
    UpdateCheckOutcome? outcome,
    bool? checking,
    List<AppRelease>? releases,
    bool? dotVisible,
    bool? badgeVisible,
    bool? whatsNewPending,
    bool? autoUpdate,
    bool? wifiOnly,
    UpdateDownloadState? download,
    String? minimumVersion,
  }) {
    return UpdateCenterState(
      currentVersion: currentVersion ?? this.currentVersion,
      latestRelease: latestRelease ?? this.latestRelease,
      latestVersion: latestVersion ?? this.latestVersion,
      outcome: outcome ?? this.outcome,
      checking: checking ?? this.checking,
      releases: releases ?? this.releases,
      dotVisible: dotVisible ?? this.dotVisible,
      badgeVisible: badgeVisible ?? this.badgeVisible,
      whatsNewPending: whatsNewPending ?? this.whatsNewPending,
      autoUpdate: autoUpdate ?? this.autoUpdate,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      download: download ?? this.download,
      minimumVersion: minimumVersion ?? this.minimumVersion,
    );
  }
}

/// The single owner of the update state in the running app.
class UpdateCenter {
  UpdateCenter._();

  static final UpdateCenter instance = UpdateCenter._();

  final ValueNotifier<UpdateCenterState> state =
      ValueNotifier<UpdateCenterState>(const UpdateCenterState());

  SharedPreferences? _prefs;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _checking = false;

  /// Test seam: swaps the store without touching plugins.
  @visibleForTesting
  Future<void> configureForTest(SharedPreferences prefs) async {
    _prefs = prefs;
    state.value = _snapshot(prefs, currentVersion: state.value.currentVersion);
  }

  Future<void> initialize({
    required SharedPreferences preferences,
    String? currentVersion,
  }) async {
    _prefs = preferences;
    String version = currentVersion ?? '';
    if (version.isEmpty) {
      try {
        final PackageInfo info = await PackageInfo.fromPlatform();
        version = info.version;
      } on Object {
        version = '';
      }
    }
    final List<AppRelease> releases = cachedReleases(preferences);
    final String? latest = latestKnownVersion(preferences, releases);
    AppRelease? latestRelease;
    for (final AppRelease release in releases) {
      if (latest != null &&
          compareAppVersions(release.version, latest) == 0) {
        latestRelease = release;
        break;
      }
    }
    final UpdatePreferences prefs = _loadPreferences(preferences);
    state.value = UpdateCenterState(
      currentVersion: version,
      latestVersion: latest,
      latestRelease: latestRelease,
      releases: releases,
      autoUpdate: prefs.autoUpdate,
      wifiOnly: prefs.wifiOnly,
      download: UpdateDownloadManager.instance.state.value,
      dotVisible: shouldShowUpdateDot(
        currentVersion: version,
        latestVersion: latest,
        dismissedVersion: preferences.getString(
          StorageKeys.updateDotDismissedVersion,
        ),
      ),
      minimumVersion: preferences.getString(StorageKeys.minimumVersion) ?? '',
    );

    UpdateDownloadManager.instance.state.addListener(_onDownloadChanged);
    UpdateDownloadManager.instance.onChanged = (_) async => _onDownloadChanged();
    UpdateDownloadManager.instance.onReady = _onDownloadReady;

    await UpdateDownloadManager.instance.initialize(
      preferences,
      installedVersion: version,
    );
    await UpdateDownloadManager.instance.purgeStaleFiles(version);

    final bool updated = await recordOpenForVersion(
      prefs: preferences,
      currentVersion: version,
    );
    if (updated) {
      // Freshly installed build: whatever was downloaded is no longer needed.
      await UpdateDownloadManager.instance.cleanupAfterUpdate(version);
    }
    _refreshDerived();

    unawaited(UpdateScheduler.ensureScheduled());
    _connectivitySub ??= Connectivity().onConnectivityChanged.listen((_) {
      unawaited(_maybeAutoUpdate());
    });
    unawaited(check());
    unawaited(_tickReminder());
  }

  void disposeForTest() {
    _connectivitySub?.cancel();
    _connectivitySub = null;
    UpdateDownloadManager.instance.state.removeListener(_onDownloadChanged);
  }

  UpdatePreferences _loadPreferences(SharedPreferences prefs) {
    final String? raw = prefs.getString(StorageKeys.updatePreferences);
    if (raw == null) return const UpdatePreferences();
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map) {
        return UpdatePreferences.fromJson(<String, Object?>{
          for (final MapEntry<Object?, Object?> entry in decoded.entries)
            entry.key.toString(): entry.value,
        });
      }
    } on Object {
      // Fall back to defaults.
    }
    return const UpdatePreferences();
  }

  UpdateCenterState _snapshot(
    SharedPreferences prefs, {
    required String currentVersion,
  }) {
    final List<AppRelease> releases = cachedReleases(prefs);
    final String? latest = latestKnownVersion(prefs, releases);
    AppRelease? latestRelease;
    for (final AppRelease release in releases) {
      if (latest != null &&
          compareAppVersions(release.version, latest) == 0) {
        latestRelease = release;
        break;
      }
    }
    final UpdatePreferences updatePrefs = _loadPreferences(prefs);
    return UpdateCenterState(
      currentVersion: currentVersion,
      latestVersion: latest,
      latestRelease: latestRelease,
      releases: releases,
      autoUpdate: updatePrefs.autoUpdate,
      wifiOnly: updatePrefs.wifiOnly,
      download: UpdateDownloadManager.instance.state.value,
      dotVisible: shouldShowUpdateDot(
        currentVersion: currentVersion,
        latestVersion: latest,
        dismissedVersion: prefs.getString(
          StorageKeys.updateDotDismissedVersion,
        ),
      ),
      badgeVisible: shouldShowNewBadge(
        prefs: prefs,
        currentVersion: currentVersion,
      ),
      whatsNewPending:
          prefs.getBool(StorageKeys.updateWhatsNewPending) == true,
      minimumVersion: prefs.getString(StorageKeys.minimumVersion) ?? '',
    );
  }

  void _refreshDerived({UpdateCheckOutcome? outcome, bool? checking}) {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;
    final UpdateCenterState next = _snapshot(
      prefs,
      currentVersion: state.value.currentVersion,
    );
    state.value = next.copyWith(
      outcome: outcome ?? state.value.outcome,
      checking: checking ?? _checking,
      download: UpdateDownloadManager.instance.state.value,
    );
  }

  void _onDownloadChanged() {
    if (_prefs == null) return;
    state.value = state.value.copyWith(
      download: UpdateDownloadManager.instance.state.value,
    );
    final UpdateDownloadState download = UpdateDownloadManager.instance.state.value;
    if (download.isFailed) {
      // A failed download is retried on the next app open or when the user
      // taps retry; the state itself is persisted for them.
      _refreshDerived();
    }
  }

  Future<void> _onDownloadReady(UpdateDownloadState download) async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;
    _onDownloadChanged();
    final NotificationPreferences alerts = NotificationPreferences.load(prefs);
    if (!alerts.updateReminders) return;
    final AppLocalizations l10n = _l10nFor(prefs);
    await addToNotificationInbox(
      prefs,
      AppNotification(
        id: 'app-update-ready:${displayVersion(download.version)}',
        kind: AppNotificationKind.appUpdate,
        title: l10n.updateReadyNotificationTitle,
        body: l10n.updateDownloadReadyBody(displayVersion(download.version)),
        route: '/settings',
        createdAt: DateTime.now(),
      ),
    );
  }

  /// Runs a check. A manual check reports failure; a silent one keeps the
  /// last known release when the network is down.
  Future<UpdateCheckOutcome> check({bool manual = false}) async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return UpdateCheckOutcome.failed;
    if (_checking) return state.value.outcome ?? UpdateCheckOutcome.failed;
    _checking = true;
    state.value = state.value.copyWith(checking: true);
    var failed = false;
    var releases = <AppRelease>[];
    try {
      releases = await AppUpdateService.instance.releases();
      if (releases.isEmpty) {
        failed = true;
      } else {
        releases = await refreshReleaseCache(
          prefs,
          fetched: releases,
        );
      }
    } on Object {
      failed = true;
    }
    _checking = false;
    final String? latest = latestKnownVersion(prefs, releases);
    final UpdateCheckOutcome outcome = evaluateUpdateCheck(
      failed: failed,
      currentVersion: state.value.currentVersion,
      latestVersion: latest,
    );
    _refreshDerived(outcome: outcome, checking: false);
    if (!failed && releases.isNotEmpty) {
      final AppRelease latestRelease = releases.first;
      await announceUpdateIfDue(
        prefs: prefs,
        installedVersion: state.value.currentVersion,
        release: latestRelease,
      );
      unawaited(_maybeAutoUpdate());
    }
    return outcome;
  }

  /// Re-checks the reminder schedule on app resume.
  Future<void> tick() async {
    await _tickReminder();
    await _maybeAutoUpdate();
  }

  Future<void> _tickReminder() async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;
    final AppRelease? release = state.value.latestRelease;
    if (release == null) return;
    await announceUpdateIfDue(
      prefs: prefs,
      installedVersion: state.value.currentVersion,
      release: release,
    );
  }

  /// The period after opening settings: the dot stays hidden until a newer
  /// release is published.
  Future<void> markSettingsOpened() async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;
    await markSettingsUpdateSeen(prefs);
    _refreshDerived();
  }

  /// The one-time «ما الجديد» screen was shown; it will not auto-open again
  /// for this version, but stays reachable from settings.
  /// Stores the admin's minimum allowed version locally and updates the live
  /// state. An empty value removes the forced-update floor.
  Future<void> setMinimumVersion(String version) async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;
    final String next = version.trim();
    if (next.isNotEmpty && !RegExp(r'^\d+\.\d+\.\d+$').hasMatch(next)) {
      return;
    }
    if ((prefs.getString(StorageKeys.minimumVersion) ?? '') == next &&
        state.value.minimumVersion == next) {
      return;
    }
    await prefs.setString(StorageKeys.minimumVersion, next);
    _refreshDerived();
  }

  Future<void> markWhatsNewShown() async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;
    await prefs.setBool(StorageKeys.updateWhatsNewPending, false);
    _refreshDerived();
  }

  Future<void> setAutoUpdate(bool enabled) async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;
    final UpdatePreferences next = _loadPreferences(
      prefs,
    ).copyWith(autoUpdate: enabled);
    await prefs.setString(
      StorageKeys.updatePreferences,
      jsonEncode(next.toJson()),
    );
    _refreshDerived();
    if (enabled) unawaited(_maybeAutoUpdate());
  }

  Future<void> setWifiOnly(bool enabled) async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;
    final UpdatePreferences next = _loadPreferences(
      prefs,
    ).copyWith(wifiOnly: enabled);
    await prefs.setString(
      StorageKeys.updatePreferences,
      jsonEncode(next.toJson()),
    );
    _refreshDerived();
    unawaited(_maybeAutoUpdate());
  }

  /// Starts the automatic download when the switch is on, the device is on
  /// the allowed network and the build is newer than the installed one.
  Future<void> _maybeAutoUpdate() async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;
    final UpdatePreferences options = _loadPreferences(prefs);
    if (!options.autoUpdate) return;
    final AppRelease? release = state.value.latestRelease;
    if (release == null ||
        !isNewerVersion(release.version, state.value.currentVersion)) {
      return;
    }
    final UpdateDownloadState download = UpdateDownloadManager.instance.state.value;
    if (download.isReady || download.isDownloading) return;
    if (download.isActive && !download.isFailed) return;
    final AppAsset? asset = release.apkAsset();
    if (asset == null) return;
    if (options.wifiOnly) {
      try {
        final List<ConnectivityResult> results =
            await Connectivity().checkConnectivity();
        if (!results.contains(ConnectivityResult.wifi)) return;
      } on Object {
        return;
      }
    }
    await UpdateDownloadManager.instance.start(release: release, asset: asset);
  }

  /// Handles an update action pressed on the notification card.
  Future<void> handleNotificationAction(String action) async {
    await UpdateDownloadManager.instance.handleNotificationAction(action);
  }
}
