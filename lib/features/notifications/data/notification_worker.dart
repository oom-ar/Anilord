import 'dart:convert';
import 'dart:ui';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/diagnostics/diagnostics_log.dart';
import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/settings/adult_content.dart';
import 'package:anilord/core/settings/available_sources.dart';
import 'package:anilord/core/sources/anime_repository.dart';
import 'package:anilord/core/sources/config/source_config.dart';
import 'package:anilord/core/sources/models/latest_episode.dart';
import 'package:anilord/core/sources/models/paged_result.dart';
import 'package:anilord/core/sources/providers.dart';
import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:anilord/features/downloads/domain/download_preferences.dart';
import 'package:anilord/features/notifications/data/notification_ids.dart';
import 'package:anilord/features/notifications/data/notification_inbox.dart';
import 'package:anilord/features/notifications/data/notification_run_store.dart';
import 'package:anilord/features/notifications/data/notification_service.dart';
import 'package:anilord/features/notifications/data/notification_store.dart';
import 'package:anilord/features/notifications/domain/alert_rules.dart';
import 'package:anilord/features/notifications/domain/alert_text.dart';
import 'package:anilord/features/notifications/domain/app_notification.dart';
import 'package:anilord/features/notifications/domain/notification_check.dart';
import 'package:anilord/features/notifications/domain/notification_preferences.dart';
import 'package:anilord/features/notifications/domain/notification_report.dart';
import 'package:anilord/features/sync/data/sync_scheduler.dart';
import 'package:anilord/features/sync/domain/sync_mode.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

const String _checkTask = 'anilord_episode_check';
const String _flushTask = 'anilord_episode_flush';

/// How often the periodic check runs. Android's minimum for periodic work is
/// fifteen minutes; twenty keeps the feed fresh without draining the battery.
const Duration kNotificationCheckInterval = Duration(minutes: 20);

/// The most queued episodes held while quiet hours are on.
const int kMaxQueuedAlerts = 60;

/// The entry point workmanager calls in its own isolate.
@pragma('vm:entry-point')
void notificationCallbackDispatcher() {
  Workmanager().executeTask((String task, Map<String, dynamic>? data) async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      DartPluginRegistrant.ensureInitialized();
      // The background isolate has no frame loop, so the log only appends.
      await DiagnosticsLog.instance.initialize(watchFrames: false);
      DiagnosticsLog.instance.event('notify', 'task=$task');
      if (task == SyncModeX.taskName) {
        await SyncBackgroundRunner.run();
        return true;
      }
      if (task == kUpdateCheckTask) {
        await UpdateBackgroundRunner.run();
        return true;
      }
      await NotificationRunner.run(flushOnly: task == _flushTask);
    } on Object catch (error, stack) {
      DiagnosticsLog.instance.error('notify', error, stack);
    } finally {
      await DiagnosticsLog.instance.flush();
    }
    return true;
  });
}

/// The background-work plugin behind [NotificationScheduler]. Tests swap it
/// for a fake to check the registration calls without touching WorkManager.
abstract interface class NotificationTaskBackend {
  Future<void> initialize(Function callback);

  Future<void> registerPeriodic({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required bool requiresBatteryNotLow,
    required bool update,
  });

  Future<void> cancel(String uniqueName);

  Future<void> registerOneOff({
    required String uniqueName,
    required String taskName,
    required Duration initialDelay,
  });
}

final class _WorkmanagerBackend implements NotificationTaskBackend {
  const _WorkmanagerBackend();

  @override
  Future<void> initialize(Function callback) =>
      Workmanager().initialize(callback);

  @override
  Future<void> registerPeriodic({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required bool requiresBatteryNotLow,
    required bool update,
  }) => Workmanager().registerPeriodicTask(
    uniqueName,
    taskName,
    frequency: frequency,
    constraints: Constraints(
      networkType: NetworkType.connected,
      requiresBatteryNotLow: requiresBatteryNotLow,
    ),
    existingWorkPolicy: update
        ? ExistingPeriodicWorkPolicy.update
        : ExistingPeriodicWorkPolicy.keep,
  );

  @override
  Future<void> cancel(String uniqueName) =>
      Workmanager().cancelByUniqueName(uniqueName);

  @override
  Future<void> registerOneOff({
    required String uniqueName,
    required String taskName,
    required Duration initialDelay,
  }) => Workmanager().registerOneOffTask(
    uniqueName,
    taskName,
    initialDelay: initialDelay,
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingWorkPolicy.replace,
  );
}

/// Registers and cancels the periodic check as the switches change.
///
/// The unique name plus the update policy make repeated calls idempotent: one
/// task exists, its next run time is preserved, and app starts never reset it.
abstract final class NotificationScheduler {
  static NotificationTaskBackend backend = const _WorkmanagerBackend();
  static bool _initialized = false;

  /// Test seam: swaps the background-work plugin and brings the state back to
  /// the very first launch, so registration can be checked without a device.
  static void debugReset({NotificationTaskBackend? replace}) {
    backend = replace ?? const _WorkmanagerBackend();
    _initialized = false;
  }

  static Future<void> initialize() async {
    if (_initialized) return;
    try {
      await backend.initialize(notificationCallbackDispatcher);
      _initialized = true;
    } on Object catch (error) {
      DiagnosticsLog.instance.error('notify', error);
    }
  }

  /// The check runs every twenty minutes, on a network, with enough battery.
  static Future<void> sync(NotificationPreferences preferences) async {
    await initialize();
    if (!_initialized) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (preferences.newEpisodes || preferences.libraryAlerts) {
        await backend.registerPeriodic(
          uniqueName: _checkTask,
          taskName: _checkTask,
          frequency: kNotificationCheckInterval,
          requiresBatteryNotLow: true,
          update: true,
        );
        await NotificationScheduleStore(prefs).save(
          NotificationScheduleState(
            registered: true,
            intervalMinutes: kNotificationCheckInterval.inMinutes,
            registeredAt: DateTime.now(),
          ),
        );
        DiagnosticsLog.instance.event(
          'notify',
          'scheduled every ${kNotificationCheckInterval.inMinutes}m',
        );
      } else {
        await backend.cancel(_checkTask);
        await backend.cancel(_flushTask);
        await NotificationScheduleStore(prefs).save(
          NotificationScheduleState(
            registered: false,
            intervalMinutes: kNotificationCheckInterval.inMinutes,
          ),
        );
        DiagnosticsLog.instance.event('notify', 'scheduling cancelled');
      }
    } on Object catch (error) {
      DiagnosticsLog.instance.error('notify', error);
    }
  }

  /// Wakes once the quiet window ends to deliver what was queued.
  static Future<void> scheduleFlush(Duration delay) async {
    await initialize();
    if (!_initialized) return;
    try {
      await backend.registerOneOff(
        uniqueName: _flushTask,
        taskName: _flushTask,
        initialDelay: delay,
      );
    } on Object catch (error) {
      DiagnosticsLog.instance.error('notify', error);
    }
  }
}

/// The check itself: one page of the latest feed, compared against the
/// episodes already announced.
abstract final class NotificationRunner {
  static bool _running = false;

  /// The periodic task and the quiet-hours flush.
  static Future<void> run({required bool flushOnly}) async {
    if (_running) return;
    _running = true;
    try {
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      await _reload(preferences);
      final NotificationPreferences settings = NotificationPreferences.load(
        preferences,
      );
      if (!settings.anyEnabled) return;
      await _ensureService(preferences);
      if (flushOnly) {
        await _flushIfDue(preferences, settings);
        return;
      }
      await _flushIfDue(preferences, settings);
      await _checkAdminPosts(preferences, settings, trigger: 'background');
      await _check(preferences, settings, trigger: 'background');
    } on Object catch (error, stack) {
      DiagnosticsLog.instance.error('notify', error, stack);
    } finally {
      _running = false;
    }
  }

  /// The check that runs when the app opens, so the newest episodes are in the
  /// shade without waiting for the next periodic wake-up. It reads the same
  /// «seen» list as the periodic check, so an episode is announced once.
  static Future<void> checkNow(SharedPreferences preferences) async {
    if (_running) return;
    _running = true;
    try {
      await _reload(preferences);
      final NotificationPreferences settings = NotificationPreferences.load(
        preferences,
      );
      if (!settings.anyEnabled) return;
      await _ensureService(preferences);
      // On later launches the first content is already on screen; on a first
      // run never ask before the initial setup is complete.
      if (preferences.getBool(StorageKeys.setupDone) == true) {
        await requestPermissionIfEnabled(preferences);
      }
      await _flushIfDue(preferences, settings);
      await _checkAdminPosts(preferences, settings, trigger: 'app');
      await _check(preferences, settings, trigger: 'app');
    } on Object catch (error, stack) {
      DiagnosticsLog.instance.error('notify', error, stack);
    } finally {
      _running = false;
    }
  }

  /// Asks for the notification permission once when alerts are on and the
  /// permission is still missing. Called after setup completes or after the
  /// first screen content is shown, never during launch.
  static Future<void> requestPermissionIfEnabled(
    SharedPreferences preferences,
  ) async {
    try {
      final NotificationPreferences settings = NotificationPreferences.load(
        preferences,
      );
      if (!settings.anyEnabled) return;
      if (await NotificationService.instance.areEnabled()) return;
      await NotificationService.instance.requestPermission();
    } on Object catch (error) {
      DiagnosticsLog.instance.error('notify', error);
    }
  }

  /// Delivers anything queued by the quiet hours, if they are over.
  static Future<void> flushIfDue(SharedPreferences preferences) async {
    try {
      await _reload(preferences);
      final NotificationPreferences settings = NotificationPreferences.load(
        preferences,
      );
      if (!settings.anyEnabled) return;
      await _ensureService(preferences);
      await _flushIfDue(preferences, settings);
    } on Object catch (error) {
      DiagnosticsLog.instance.error('notify', error);
    }
  }

  /// Announces admin posts that were published with «إشعار المستخدمين» on and
  /// were not announced before. Each post id is remembered after the system
  /// accepts its card, so a repeated periodic check never posts it twice.
  static Future<void> _checkAdminPosts(
    SharedPreferences preferences,
    NotificationPreferences settings, {
    required String trigger,
  }) async {
    try {
      if (!Backend.isReady) {
        await Firebase.initializeApp();
      }
      final FirebaseFirestore? firestore = Backend.firestoreOrNull;
      if (firestore == null) return;
      final QuerySnapshot<Map<String, dynamic>> snap = await firestore
          .collection('adminPosts')
          .where('notifyUsers', isEqualTo: true)
          .orderBy('createdAt', descending: true)
          .limit(10)
          .get();
      final List<QueryDocumentSnapshot<Map<String, dynamic>>> newestFirst =
          snap.docs;
      final List<String> ids = <String>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in newestFirst)
          doc.id,
      ];
      final bool primed = preferences.containsKey(
        StorageKeys.adminPostsNotified,
      );
      if (!primed) {
        // First run ever: remember what already exists without spamming the
        // user about older announcements.
        await preferences.setStringList(
          StorageKeys.adminPostsNotified,
          ids.take(200).toList(),
        );
        return;
      }
      final List<String> seen =
          preferences.getStringList(StorageKeys.adminPostsNotified) ??
          const <String>[];
      final Set<String> known = seen.toSet();
      final List<QueryDocumentSnapshot<Map<String, dynamic>>> fresh =
          <QueryDocumentSnapshot<Map<String, dynamic>>>[
            for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
                in newestFirst.reversed)
              if (!known.contains(doc.id)) doc,
          ];
      if (fresh.isEmpty) return;
      final DateTime now = DateTime.now();
      if (settings.isQuietAt(now)) return;
      final AppLocalizations l10n = _localizations(preferences);
      final List<String> delivered = <String>[];
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in fresh) {
        final Map<String, dynamic> data = doc.data();
        final String authorUid = data['authorUid'] is String
            ? data['authorUid']! as String
            : '';
        if (authorUid.isEmpty) continue;
        final String displayName = data['authorDisplayName'] is String
            ? (data['authorDisplayName']! as String).trim()
            : '';
        final String username = data['authorUsername'] is String
            ? (data['authorUsername']! as String).trim()
            : '';
        final String author = displayName.isNotEmpty
            ? displayName
            : (username.isNotEmpty ? '@$username' : l10n.appName);
        final String rawText = data['text'] is String
            ? (data['text']! as String).trim()
            : '';
        final String body = rawText.isNotEmpty
            ? (rawText.length > 180 ? rawText.substring(0, 180) : rawText)
            : l10n.postNotificationBody;
        final String title = l10n.postNotificationTitle(author);
        final String route = '/u/$authorUid';
        final bool posted = await NotificationService.instance.showAdminPost(
          id: notificationIdFor('adminpost:${doc.id}'),
          title: title,
          body: body,
          route: route,
        );
        if (!posted) continue;
        await addToNotificationInbox(
          preferences,
          AppNotification(
            id: 'admin-post:${doc.id}',
            kind: AppNotificationKind.adminPost,
            title: title,
            body: body,
            route: route,
            createdAt: now,
          ),
        );
        delivered.add(doc.id);
      }
      if (delivered.isNotEmpty) {
        final List<String> next = <String>[...seen, ...delivered];
        await preferences.setStringList(
          StorageKeys.adminPostsNotified,
          next.length > 200 ? next.sublist(next.length - 200) : next,
        );
        DiagnosticsLog.instance.event(
          'notify',
          'posts trigger=$trigger delivered=${delivered.length}',
        );
      }
    } on Object catch (error, stack) {
      DiagnosticsLog.instance.error('notify', error, stack);
    }
  }

  static Future<void> _ensureService(SharedPreferences preferences) async {
    if (NotificationService.instance.isReady) return;
    final AppLocalizations l10n = _localizations(preferences);
    try {
      await NotificationService.instance.initialize(
        episodesChannelName: l10n.notificationNewEpisodesChannel,
        libraryChannelName: l10n.notificationLibraryChannel,
        downloadsChannelName: l10n.downloadNotificationChannel,
      );
    } on Object catch (error) {
      // Notifications stay off for this run; the diagnostics log says why.
      DiagnosticsLog.instance.error('notify', error);
    }
  }

  /// The remote catalogue configuration the app last accepted, so a domain
  /// change applies to the background check too.
  static SourceConfig _sourceConfig(SharedPreferences preferences) =>
      SourceConfig.tryParse(preferences.getString(StorageKeys.sourceConfig)) ??
      SourceConfig.bundled;

  static AppLocalizations _localizations(SharedPreferences preferences) {
    final String? code = preferences.getString(StorageKeys.locale);
    return lookupAppLocalizations(
      code == 'en' ? const Locale('en') : const Locale('ar'),
    );
  }

  static Future<void> _check(
    SharedPreferences preferences,
    NotificationPreferences settings, {
    required String trigger,
  }) async {
    final DateTime now = DateTime.now();
    final NotificationSeenStore seenStore = NotificationSeenStore(preferences);
    final NotificationDiagnosticsStore diagnostics =
        NotificationDiagnosticsStore(preferences);
    final NotificationSeen seen = await seenStore.load();
    final ContentGate gate = ContentGate(
      hidesAdult: !(preferences.getBool(StorageKeys.adultContent) ?? false),
    );
    final SourceConfig config = _sourceConfig(preferences);

    // The shared gate handles politeness limits, the circuit breaker and
    // per-source isolation; the observer only remembers each answer for the
    // diagnostics page, labelled «مصدر 1/2/3».
    final Map<String, ({bool ok, int items})> observed =
        <String, ({bool ok, int items})>{};
    final AnimeRepository repository = buildAnimeRepository(
      config: config,
      gate: () => gate,
      onFeedSource: (String sourceId, bool ok, int items) {
        observed[sourceId] = (ok: ok, items: items);
      },
    );
    final List<SourceRunStatus> statuses = <SourceRunStatus>[];
    var sourceIndex = 0;
    for (final source in repository.sources) {
      sourceIndex++;
      final ({bool ok, int items})? hit = observed[source.id];
      statuses.add(
        SourceRunStatus(
          label: 'مصدر $sourceIndex',
          ok: hit?.ok ?? false,
          items: hit?.items ?? 0,
        ),
      );
    }

    final PagedResult<LatestEpisode> feed;
    try {
      // The background check asks the live feed rather than a cached page that
      // may only be minutes old, so a new episode is never missed.
      feed = await repository.latestEpisodes(forceRefresh: true);
    } on Object catch (error, stack) {
      DiagnosticsLog.instance.error('notify', error, stack);
      await _recordRun(
        diagnostics,
        trigger: trigger,
        result: 'error',
        errorType: error.runtimeType.toString(),
        sources: statuses,
        counts: const NotificationRunCounts(),
        now: now,
      );
      return;
    }

    // A saved title from the removed catalogue is never checked for new
    // episodes; the baseline cleanup removes its old keys once.
    final List<LatestEpisode> items = <LatestEpisode>[
      for (final LatestEpisode item in feed.items)
        if (isAvailableSourceId(item.animeRef.sourceId)) item,
    ];
    final FreshEpisodes selection = selectFreshEpisodes(
      items: items,
      seen: seen.keys,
      primed: seen.primed,
      lastRunAt: seen.lastRunAt,
      now: now,
      gate: gate,
      // The app has no incognito mode; the filter stays available for it.
      incognito: false,
    );

    // The very first run, and the first run after a long gap, only records the
    // current feed as the baseline, so installing never floods the user.
    if (selection.isBaseline) {
      await seenStore.save(
        NotificationSeen(
          primed: true,
          keys: <String>{...seen.keys, ...?selection.baselineKeys},
          lastRunAt: now,
        ),
      );
      await _recordRun(
        diagnostics,
        trigger: trigger,
        result: 'baseline',
        sources: statuses,
        counts: NotificationRunCounts(
          itemsFound: items.length,
          filteredBelowBaseline: selection.skippedAsBaseline,
        ),
        now: now,
      );
      await _syncStore();
      return;
    }

    if (selection.fresh.isEmpty) {
      await seenStore.save(
        NotificationSeen(primed: true, keys: seen.keys, lastRunAt: now),
      );
      await _recordRun(
        diagnostics,
        trigger: trigger,
        result: 'empty',
        sources: statuses,
        counts: NotificationRunCounts(
          itemsFound: items.length,
          filteredAdult: selection.filteredAdult,
          filteredIncognito: selection.filteredIncognito,
          filteredAlreadyNotified: selection.filteredAlreadyNotified,
        ),
        now: now,
      );
      await _syncStore();
      return;
    }

    if (settings.isQuietAt(now)) {
      final int queued = await _queue(preferences, selection.fresh, seen.keys);
      await NotificationScheduler.scheduleFlush(settings.quietRemaining(now));
      await seenStore.save(
        NotificationSeen(primed: true, keys: seen.keys, lastRunAt: now),
      );
      await _recordRun(
        diagnostics,
        trigger: trigger,
        result: 'queued',
        sources: statuses,
        counts: NotificationRunCounts(
          itemsFound: items.length,
          itemsNew: queued,
          filteredAdult: selection.filteredAdult,
          filteredIncognito: selection.filteredIncognito,
          filteredAlreadyNotified: selection.filteredAlreadyNotified,
        ),
        now: now,
      );
      return;
    }

    final Set<String> delivered = await _deliver(
      preferences,
      settings,
      selection.fresh,
    );
    // Keys enter the seen list only after the system accepted the card, so a
    // blocked permission or a failed post retries on the next check.
    await seenStore.save(
      NotificationSeen(
        primed: true,
        keys: <String>{...seen.keys, ...delivered},
        lastRunAt: now,
      ),
    );
    await _recordRun(
      diagnostics,
      trigger: trigger,
      result: delivered.isEmpty ? 'empty' : 'success',
      sources: statuses,
      counts: NotificationRunCounts(
        itemsFound: items.length,
        itemsNew: selection.fresh.length,
        filteredAdult: selection.filteredAdult,
        filteredIncognito: selection.filteredIncognito,
        filteredAlreadyNotified: selection.filteredAlreadyNotified,
        notificationsPosted: delivered.length,
      ),
      now: now,
    );
    await _syncStore();
  }

  static Future<NotificationDiagnosticsState> _recordRun(
    NotificationDiagnosticsStore store, {
    required String trigger,
    required String result,
    String errorType = '',
    required List<SourceRunStatus> sources,
    required NotificationRunCounts counts,
    required DateTime now,
  }) async {
    final NotificationDiagnosticsState previous = store.load();
    final NotificationDiagnosticsState next = NotificationDiagnosticsState(
      runs: previous.runs + 1,
      lastRunAt: now,
      lastResult: result,
      lastErrorType: errorType,
      lastTrigger: trigger,
      lastRun: counts,
      sources: sources,
    );
    await store.save(next);
    DiagnosticsLog.instance.event(
      'notify',
      'run trigger=$trigger result=$result runs=${next.runs} '
          'sources=${sources.length} items=${counts.itemsFound} '
          'new=${counts.itemsNew} adult=${counts.filteredAdult} '
          'incognito=${counts.filteredIncognito} '
          'dup=${counts.filteredAlreadyNotified} '
          'baseline=${counts.filteredBelowBaseline} '
          'posted=${counts.notificationsPosted}'
          '${errorType.isEmpty ? '' : ' error=$errorType'}',
    );
    return next;
  }

  static Future<int> _queue(
    SharedPreferences preferences,
    List<EpisodeAlert> alerts,
    Set<String> seenKeys,
  ) async {
    final List<EpisodeAlert> queued = _alertsFromQueue(_readQueue(preferences));
    final Set<String> queuedKeys = <String>{
      for (final EpisodeAlert alert in queued) alert.episodeId,
    };
    final List<EpisodeAlert> merged = <EpisodeAlert>[...queued];
    var added = 0;
    for (final EpisodeAlert alert in alerts) {
      if (seenKeys.contains(alert.episodeId)) continue;
      if (!queuedKeys.add(alert.episodeId)) continue;
      merged.add(alert);
      added++;
    }
    final List<EpisodeAlert> bounded = merged.length > kMaxQueuedAlerts
        ? merged.sublist(merged.length - kMaxQueuedAlerts)
        : merged;
    await preferences.setString(
      StorageKeys.notificationQueue,
      jsonEncode(<Map<String, Object?>>[
        for (final EpisodeAlert alert in bounded)
          <String, Object?>{'alert': alert.toJson()},
      ]),
    );
    return added;
  }

  static List<Map<String, Object?>> _readQueue(SharedPreferences preferences) {
    final String? raw = preferences.getString(StorageKeys.notificationQueue);
    if (raw == null || raw.isEmpty) return const <Map<String, Object?>>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return const <Map<String, Object?>>[];
      return <Map<String, Object?>>[
        for (final Object? entry in decoded)
          if (entry is Map) entry.cast<String, Object?>(),
      ];
    } on Object {
      return const <Map<String, Object?>>[];
    }
  }

  /// Reads the current queue shape and the older shape written before the
  /// queue stored alerts directly, so an upgrade keeps queued episodes.
  static List<EpisodeAlert> _alertsFromQueue(
    List<Map<String, Object?>> entries,
  ) {
    final List<EpisodeAlert> alerts = <EpisodeAlert>[];
    for (final Map<String, Object?> entry in entries) {
      final Object? alert = entry['alert'];
      if (alert is Map) {
        alerts.add(EpisodeAlert.fromJson(alert.cast<String, Object?>()));
        continue;
      }
      final Object? item = entry['item'];
      if (item is Map) {
        final LatestEpisode episode = LatestEpisode.fromJson(
          item.cast<String, Object?>(),
        );
        alerts.add(
          EpisodeAlert(
            workId: episode.animeRef.opaque,
            episodeId: episode.episodeRef.opaque,
            title: episode.animeTitle,
            episodeNumber: episode.episodeNumber,
            coverUrl: episode.coverUrl,
            isMovie: episode.isMovie,
          ),
        );
      }
    }
    return alerts;
  }

  static Future<void> _flushIfDue(
    SharedPreferences preferences,
    NotificationPreferences settings,
  ) async {
    if (preferences.getString(StorageKeys.notificationQueue) == null) return;
    if (settings.isQuietAt(DateTime.now())) return;

    final List<EpisodeAlert> queued = _alertsFromQueue(_readQueue(preferences));
    await preferences.remove(StorageKeys.notificationQueue);
    if (queued.isEmpty) return;
    final NotificationSeenStore seenStore = NotificationSeenStore(preferences);
    final NotificationSeen seen = await seenStore.load();
    final List<EpisodeAlert> fresh = <EpisodeAlert>[
      for (final EpisodeAlert alert in queued)
        if (!seen.keys.contains(alert.episodeId)) alert,
    ];
    if (fresh.isEmpty) return;
    final Set<String> delivered = await _deliver(preferences, settings, fresh);
    if (delivered.isNotEmpty) {
      await seenStore.save(
        NotificationSeen(
          primed: true,
          keys: <String>{...seen.keys, ...delivered},
          lastRunAt: DateTime.now(),
        ),
      );
    }
    DiagnosticsLog.instance.event(
      'notify',
      'flush queued=${queued.length} posted=${delivered.length}',
    );
    await _syncStore();
  }

  /// Posts one check's alerts and returns the ids the system accepted.
  static Future<Set<String>> _deliver(
    SharedPreferences preferences,
    NotificationPreferences settings,
    List<EpisodeAlert> candidates,
  ) async {
    final Set<String> library = <String>{
      ...?preferences.getStringList(StorageKeys.libraryAlertIndex),
    };
    final bool smart = _smartDownloadEnabled(preferences);
    // Library titles come first, then the rest; at most three individual
    // cards and one grouped summary for everything beyond them.
    final List<EpisodeAlert> ordered = <EpisodeAlert>[
      for (final EpisodeAlert alert in candidates)
        if (library.contains(alert.workId)) alert,
      for (final EpisodeAlert alert in candidates)
        if (!library.contains(alert.workId)) alert,
    ];
    final AlertPlan plan = planEpisodeAlerts(
      candidates: ordered,
      notifiedKeys: const <String>{},
      libraryWorkIds: library,
      newEpisodes: settings.newEpisodes,
      libraryAlerts: settings.libraryAlerts,
    );
    if (plan.isEmpty) return const <String>{};

    final AppLocalizations l10n = _localizations(preferences);
    final AppNumbers numbers = AppNumbers.fromPreferences(preferences);
    final Set<String> delivered = <String>{};

    for (final EpisodeAlert alert in plan.individual) {
      final bool inLibrary = library.contains(alert.workId);
      final String body = episodeAlertBody(
        alert: alert,
        l10n: l10n,
        numbers: numbers,
      );
      final String route = '/watch/${alert.episodeId}';
      final bool posted = await NotificationService.instance.showLibraryEpisode(
        id: notificationIdFor('episode:${alert.key}'),
        title: alert.title,
        body: body,
        coverUrl: alert.coverUrl,
        route: route,
        highPriority: inLibrary,
        watchLabel: inLibrary ? l10n.watchNow : '',
      );
      if (!posted) continue;
      delivered.add(alert.episodeId);
      if (inLibrary && smart) {
        await _queueSmartDownload(preferences, alert);
      }
      // The same episode reaches the in-app centre, so the bell is not empty
      // when the shade card was missed.
      await addToNotificationInbox(
        preferences,
        AppNotification(
          id: 'episode:${alert.key}',
          kind: AppNotificationKind.episode,
          title: alert.title,
          body: body,
          coverUrl: alert.coverUrl,
          route: route,
          createdAt: DateTime.now(),
        ),
      );
    }

    if (plan.digest.isNotEmpty) {
      final bool posted = await NotificationService.instance.showDigest(
        title: numbers.text(l10n.notificationsEpisodeGroup(plan.digest.length)),
        lines: <String>[
          for (final EpisodeAlert alert in plan.digest.take(8)) alert.title,
        ],
        route: AppRoutes.notifications,
      );
      if (posted) {
        for (final EpisodeAlert alert in plan.digest) {
          delivered.add(alert.episodeId);
          if (library.contains(alert.workId) && smart) {
            await _queueSmartDownload(preferences, alert);
          }
          await addToNotificationInbox(
            preferences,
            AppNotification(
              id: 'episode:${alert.key}',
              kind: AppNotificationKind.episode,
              title: alert.title,
              body: episodeAlertBody(
                alert: alert,
                l10n: l10n,
                numbers: numbers,
              ),
              coverUrl: alert.coverUrl,
              route: '/watch/${alert.episodeId}',
              createdAt: DateTime.now(),
            ),
          );
        }
      }
    }
    return delivered;
  }

  /// Whether the download settings ask for automatic downloads of new
  /// episodes of «مكتبتي» titles.
  static bool _smartDownloadEnabled(SharedPreferences preferences) {
    final String? raw = preferences.getString(StorageKeys.downloadPreferences);
    if (raw == null || raw.isEmpty) return false;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map) {
        return DownloadPreferences.fromJson(<String, Object?>{
          for (final MapEntry<Object?, Object?> entry in decoded.entries)
            entry.key.toString(): entry.value,
        }).smartDownload;
      }
    } on Object {
      // Fall back to the default.
    }
    return false;
  }

  /// Saves one new library episode for the download engine. Only titles in
  /// «مكتبتي» reach this path, and the queue is consumed by the engine, so an
  /// episode is never queued twice.
  static Future<void> _queueSmartDownload(
    SharedPreferences preferences,
    EpisodeAlert alert,
  ) async {
    final List<Map<String, Object?>> entries = <Map<String, Object?>>[];
    final String? raw = preferences.getString(StorageKeys.downloadSmartQueue);
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final Object? entry in decoded) {
            if (entry is Map) entries.add(entry.cast<String, Object?>());
          }
        }
      } on Object {
        // A damaged queue is replaced.
      }
    }
    if (entries.any(
      (Map<String, Object?> entry) =>
          entry['episodeId']?.toString() == alert.episodeId,
    )) {
      return;
    }
    entries.add(<String, Object?>{
      'episodeId': alert.episodeId,
      'title': alert.title,
      'episodeNumber': alert.episodeNumber,
      'coverUrl': alert.coverUrl,
      'isMovie': alert.isMovie,
    });
    while (entries.length > 20) {
      entries.removeAt(0);
    }
    await preferences.setString(
      StorageKeys.downloadSmartQueue,
      jsonEncode(entries),
    );
  }

  /// The foreground store only sees the inbox rows after a merge, so the bell
  /// updates as soon as an in-app check posts something.
  static Future<void> _syncStore() async {
    final NotificationStore? store = NotificationStore.instance;
    if (store == null) return;
    try {
      await store.mergeInbox();
    } on Object catch (error) {
      DiagnosticsLog.instance.error('notify', error);
    }
  }

  static Future<void> _reload(SharedPreferences preferences) async {
    try {
      await preferences.reload();
    } on Object {
      // Keep the cached copy when the platform cannot reload.
    }
  }
}
