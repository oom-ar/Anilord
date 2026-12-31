import 'dart:async';
import 'dart:ui';

import 'package:anilord/app.dart';
import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/diagnostics/diagnostics_log.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/settings/removed_source_migration.dart';
import 'package:anilord/core/sources/providers.dart';
import 'package:anilord/core/sources/support/cover_placeholder.dart';
import 'package:anilord/core/startup/app_bootstrap.dart';
import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/startup/startup_guard.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/core/system/night_mode.dart';
import 'package:anilord/core/theme/theme_controller.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/core/widgets/app_error_fallback.dart';
import 'package:anilord/features/downloads/data/download_background.dart';
import 'package:anilord/features/downloads/data/download_providers.dart';
import 'package:anilord/features/library/data/library_providers.dart';
import 'package:anilord/features/library/domain/library_entry.dart';
import 'package:anilord/features/library/domain/watch_progress.dart';
import 'package:anilord/features/notifications/data/library_alert_index.dart';
import 'package:anilord/features/notifications/data/notification_service.dart';
import 'package:anilord/features/notifications/data/notification_store.dart';
import 'package:anilord/features/notifications/data/notification_worker.dart';
import 'package:anilord/features/notifications/domain/notification_preferences.dart';
import 'package:anilord/features/watch_stats/data/hive_watch_stats_repository.dart';
import 'package:anilord/features/watch_stats/data/watch_stats_providers.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  // A failing frame shows the error panel instead of the red screen. Every
  // error is reported through the one gateway, which queues it for Crashlytics
  // even when Firebase has not started yet.
  ErrorWidget.builder = (FlutterErrorDetails details) {
    Backend.recordFlutterError(details);
    return const AppErrorFallback();
  };
  FlutterError.onError = (FlutterErrorDetails details) {
    Backend.recordFlutterError(details);
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    Backend.recordError(error, stack, fatal: true);
    if (!kReleaseMode) {
      // Debug builds still print through the zone handler.
      return true;
    }
    return true;
  };

  final WidgetsBinding binding = WidgetsFlutterBinding.ensureInitialized();
  // Keep the native launch window on screen until the first Flutter frame can
  // paint the splash mark. SplashScreen decodes the mark, then removes it.
  FlutterNativeSplash.preserve(widgetsBinding: binding);

  final StartupGuard startup = StartupGuard();
  final AppBootstrap bootstrap = AppBootstrap(
    guard: startup,
    openDiagnostics: () => DiagnosticsLog.instance.initialize(trim: false),
    loadPreferences: _loadPreferences,
    applyNightMode: _applyNightMode,
    openMinimumStorage: _openMinimumStorage,
    configureSystemChrome: _configureSystemChrome,
  );
  // Only the local preference store is read before runApp: it holds the
  // appearance and decides the first route. Every other step runs in the
  // background and is bounded, so nothing here can hold the native splash.
  final SharedPreferences? preferences = await bootstrap.preparePreferences();
  if (preferences == null) {
    // No preference store at all: paint the fallback rather than crashing.
    FlutterNativeSplash.remove();
    runApp(const AppErrorFallback());
    return;
  }

  final StartupContentGate contentGate = StartupContentGate();
  // Firebase starts behind the first screen, never during the splash: the
  // account is not needed for the first frame, and its native start-up work
  // must not block the launch or the splash hand-off. AuthController waits for
  // it before the pending Firestore wipe and before any Firestore/auth stream
  // is created.
  final BackendBootstrap backend = BackendBootstrap(
    () => _initializeBackend(startup, contentGate),
    retry: _retryBackend,
  );
  final Future<void> storageReady = bootstrap.startStorage();
  final ProviderContainer container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      backendBootstrapperProvider.overrideWithValue(backend),
      minimumStorageReadyProvider.overrideWithValue(storageReady),
      startupContentGateProvider.overrideWithValue(contentGate),
    ],
  );
  // Diagnostics, the native night-mode sync and the system chrome start in
  // the background; none of them is awaited by the first frame.
  bootstrap.startBackground(preferences: preferences);
  startup.stepSync('runApp', () {});
  runApp(
    UncontrolledProviderScope(container: container, child: const AnilordApp()),
  );
  // Release the native launch window as soon as the first Flutter frame is
  // produced. SplashScreen draws the same mark at the same place, so the
  // hand-off is invisible; doing it here means a failing widget can never
  // leave the system splash on screen forever.
  FlutterNativeSplash.remove();
  unawaited(_startHeadlessDownloads(container));

  // Nothing below is needed for the first frame. Every step is deferred with a
  // small stagger and guarded, so it never competes with the first screen.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    startup.firstFrame();
    // Deferred work waits for the first real screen; this timer guarantees the
    // wait ends even if the splash could not hand over.
    unawaited(
      Future<void>.delayed(const Duration(seconds: 5))
          .then((_) => contentGate.markShown()),
    );
    // Binding the cover placeholder detector is cheap and synchronous.
    CoverPlaceholderDetector.instance.bind(preferences);
    unawaited(
      runRemovedSourceCleanup(
        preferences: preferences,
        purgeCache: (String sourceId) =>
            container.read(animeRepositoryProvider).purgeSourceCache(sourceId),
      ),
    );
    unawaited(
      _afterFirstFrame(
        preferences,
        startup,
        container,
        storageReady,
        contentGate,
      ),
    );
  });
}

Future<SharedPreferences?> _loadPreferences() async {
  try {
    // A stuck platform channel must not hold the launch.
    return await SharedPreferences.getInstance().timeout(
      const Duration(milliseconds: 1200),
    );
  } on Object {
    // A broken preference store must not exit the app on launch: continue
    // with an empty in-memory store so the first screen still paints.
    try {
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues(<String, Object>{});
      return await SharedPreferences.getInstance().timeout(
        const Duration(milliseconds: 300),
      );
    } on Object {
      return null;
    }
  }
}

Future<void> _applyNightMode(SharedPreferences? preferences) async {
  if (preferences == null) return;
  await syncNativeNightMode(
    AppThemeModeX.fromName(preferences.getString(StorageKeys.themeMode)).name,
  );
}

/// Only Hive and the two boxes the first screen reads: library entries and
/// watch progress. The downloads, lists and watch-stats boxes open later or on
/// demand.
Future<void> _openMinimumStorage() async {
  await Hive.initFlutter();
  await openMinimumLibraryStorage();
  // Watch statistics must be readable as soon as an account attaches, so the
  // sync service can import a returning user's cloud data on the first launch.
  await openWatchStatsStorage();
}

void _configureSystemChrome() {
  unawaited(
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]),
  );
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
}

Future<void> _initializeBackend(
  StartupGuard startup,
  StartupContentGate contentGate,
) async {
  // The backend starts only after the first real screen is on screen, so its
  // native initialisation never delays the splash or the first frame.
  await contentGate.whenShown;
  final Object? firebase = await startup.step<Object?>('firebase', () async {
    if (!await _initFirebase()) {
      throw StateError('firebase not ready');
    }
    return true;
  }, timeout: const Duration(seconds: 6));
  if (firebase != null) {
    unawaited(Backend.onCrashlyticsReady());
  }
}

/// Starts Firebase with a hard time limit. Never throws; true when ready.
Future<bool> _initFirebase() async {
  try {
    await Firebase.initializeApp().timeout(const Duration(seconds: 6));
  } on Object catch (error, stack) {
    if (!Backend.isReady) {
      Backend.recordError(error, stack);
      return false;
    }
  }
  return Backend.isReady;
}

/// One more attempt, requested by the readiness watcher after a failed or
/// slow start. The app stays usable without Firebase meanwhile.
Future<bool> _retryBackend() async {
  if (Backend.isReady) return true;
  if (!await _initFirebase()) return false;
  unawaited(Backend.onCrashlyticsReady());
  return true;
}

/// Warms the downloader when the foreground service started this process
/// without an activity, and registers the wake callback for a service restart.
Future<void> _startHeadlessDownloads(ProviderContainer container) async {
  try {
    final DownloadBackground background = DownloadBackground();
    background.bindWake(() async {
      await container.read(downloadServiceProvider.future);
    });
    final bool wake = await background.consumeWake();
    if (wake) {
      await container.read(downloadServiceProvider.future);
    }
  } on Object {
    // A missing service (tests, another platform) is harmless.
  }
}

/// Deferred start-up work, run only after the splash has handed over and the
/// first real screen content is on screen. Steps run one after another; each
/// delay precedes its own step.
Future<void> _afterFirstFrame(
  SharedPreferences preferences,
  StartupGuard startup,
  ProviderContainer container,
  Future<void> storageReady,
  StartupContentGate contentGate,
) async {
  await contentGate.whenShown;

  // The boxes opened here share Hive's initialisation with the minimum
  // storage; waiting for that future keeps the order without blocking the
  // first frame.
  Future<void> withStorage(Future<void> Function() open) async {
    await storageReady;
    await open();
  }

  // The pending Firestore wipe runs inside AuthController.build before any
  // Firestore read, so it is not started here in parallel.
  await runDeferredSteps(startup, <DeferredStep>[
    DeferredStep(
      name: 'downloadStorage',
      delay: const Duration(milliseconds: 120),
      run: () => withStorage(openDownloadStorage),
    ),
    DeferredStep(
      name: 'libraryListsStorage',
      delay: const Duration(milliseconds: 120),
      run: () => withStorage(openLibraryListsStorage),
    ),
    DeferredStep(
      name: 'watchStatsStorage',
      delay: const Duration(milliseconds: 120),
      run: () => withStorage(openWatchStatsStorage),
    ),
    DeferredStep(
      name: 'diagnosticsTrim',
      delay: const Duration(milliseconds: 150),
      run: DiagnosticsLog.instance.trimNow,
    ),
    DeferredStep(
      name: 'notificationStore',
      delay: const Duration(milliseconds: 250),
      run: () => withStorage(() async {
        await NotificationStore.open();
      }),
    ),
    const DeferredStep(
      name: 'watchStatsBackfill',
      delay: Duration(milliseconds: 250),
      run: _backfillWatchStats,
    ),
    DeferredStep(
      name: 'notifications',
      delay: const Duration(milliseconds: 300),
      run: () => _startNotifications(preferences),
    ),
    DeferredStep(
      name: 'notificationCheck',
      delay: const Duration(milliseconds: 200),
      timeout: const Duration(seconds: 12),
      run: () => NotificationRunner.checkNow(preferences),
    ),
    DeferredStep(
      name: 'updates',
      delay: const Duration(milliseconds: 350),
      run: () => UpdateCenter.instance.initialize(preferences: preferences),
    ),
    DeferredStep(
      name: 'collectionSizes',
      delay: const Duration(milliseconds: 300),
      run: () async =>
          container.read(animeRepositoryProvider).logCollectionSizes(),
    ),
  ]);
}

/// Prepares the channels in the app language, keeps the periodic check in
/// step with the switches, and delivers anything the quiet hours held back.
Future<void> _startNotifications(SharedPreferences preferences) async {
  final String? language = preferences.getString(StorageKeys.locale);
  final AppLocalizations l10n = lookupAppLocalizations(
    language == 'en' ? const Locale('en') : const Locale('ar'),
  );

  // Each step is guarded on its own: a missing plugin, channel or icon must
  // never stop scheduling, the permission request or the tap handler.
  try {
    await NotificationService.instance.initialize(
      episodesChannelName: l10n.notificationNewEpisodesChannel,
      libraryChannelName: l10n.notificationLibraryChannel,
      downloadsChannelName: l10n.downloadNotificationChannel,
      updatesChannelName: l10n.updateNotificationChannel,
    );
  } on Object catch (error) {
    DiagnosticsLog.instance.error('notify', error);
  }

  try {
    final NotificationPreferences alerts = NotificationPreferences.load(
      preferences,
    );
    await NotificationScheduler.initialize();
    await NotificationScheduler.sync(alerts);
    // Both alerts are on by default, so no switch ever asked for the Android
    // 13+ permission. Never ask during the first-run setup: ask once after
    // setup completes, or on later launches once the first content is shown.
    if (preferences.getBool(StorageKeys.setupDone) == true) {
      await NotificationRunner.requestPermissionIfEnabled(preferences);
    }
    await NotificationRunner.flushIfDue(preferences);
  } on Object catch (error) {
    DiagnosticsLog.instance.error('notify', error);
  }

  // The library index is written by the app once its entries load, which
  // happens after this point; read the box directly so the first check
  // already knows which titles are in «مكتبتي».
  try {
    if (Hive.isBoxOpen('library_entries')) {
      final Box<dynamic> libraryBox = Hive.box<dynamic>('library_entries');
      final List<LibraryEntry> entries = <LibraryEntry>[
        for (final Object? value in libraryBox.values)
          if (value is Map)
            LibraryEntry.fromJson(
              value.map<String, Object?>(
                (Object? key, Object? value) =>
                    MapEntry<String, Object?>(key.toString(), value),
              ),
            ),
      ];
      await updateLibraryAlertIndex(preferences, entries);
    }
  } on Object catch (error) {
    // The index is refreshed again when the library loads.
    DiagnosticsLog.instance.error('notify', error);
  }

  // The newest episodes are checked by the following deferred step, after
  // this one has finished. Consume the launch tap here.
  try {
    await NotificationService.instance.consumeLaunch();
  } on Object catch (error) {
    DiagnosticsLog.instance.error('notify', error);
  }
}

/// One-time migration of existing watch progress into the new statistics.
Future<void> _backfillWatchStats() async {
  try {
    if (!Hive.isBoxOpen('watch_progress') || !Hive.isBoxOpen('watch_stats')) {
      return;
    }
    final Box<dynamic> progressBox = Hive.box<dynamic>('watch_progress');
    final List<Map<String, Object?>> entries = <Map<String, Object?>>[];
    for (final Object? value in progressBox.values) {
      if (value is! Map) continue;
      final WatchProgress progress = WatchProgress.fromJson(
        value.map<String, Object?>(
          (Object? key, Object? value) =>
              MapEntry<String, Object?>(key.toString(), value),
        ),
      );
      entries.add(<String, Object?>{
        'episodeKey': progress.episodeRef.opaque,
        'isWatched': progress.isWatched,
        'fraction': progress.fraction,
        'seconds': progress.isWatched
            ? (progress.durationMs ~/ 1000)
            : (progress.positionMs ~/ 1000),
        'updatedAt': progress.updatedAt.toIso8601String(),
        'animeRef': progress.animeRef.toJson(),
        'title': progress.animeTitle,
        'coverUrl': progress.coverUrl,
      });
    }
    final HiveWatchStatsRepository repository = HiveWatchStatsRepository(
      Hive.box<dynamic>('watch_stats'),
    );
    await repository.backfillFromProgress(entries);
    repository.dispose();
  } on Object {
    // Backfill is best-effort; stats start empty otherwise.
  }
}
