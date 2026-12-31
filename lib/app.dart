import 'dart:async';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/diagnostics/diagnostics_log.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/l10n/language_transition.dart';
import 'package:anilord/core/l10n/locale_controller.dart';
import 'package:anilord/core/navigation/focus_policy.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/session/session_providers.dart';
import 'package:anilord/core/session/session_scope.dart';
import 'package:anilord/core/settings/adult_content.dart';
import 'package:anilord/core/settings/app_settings.dart';
import 'package:anilord/core/sources/anime_repository.dart';
import 'package:anilord/core/sources/config/source_config_provider.dart';
import 'package:anilord/core/sources/providers.dart';
import 'package:anilord/core/sources/support/cover_placeholder.dart';
import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/startup/backend_readiness_keeper.dart';
import 'package:anilord/core/system/connectivity_status.dart';
import 'package:anilord/core/system/launcher_icon_scheduler.dart';
import 'package:anilord/core/system/night_mode.dart';
import 'package:anilord/core/system/orientation_guard.dart';
import 'package:anilord/core/theme/app_theme.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/theme/theme_controller.dart';
import 'package:anilord/core/updates/app_update.dart';
import 'package:anilord/core/updates/app_update_download.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:anilord/core/updates/update_config_sync.dart';
import 'package:anilord/core/updates/update_download.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/core/widgets/app_offline_strip.dart';
import 'package:anilord/core/widgets/app_scroll_behavior.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/system_ui_frame.dart';
import 'package:anilord/features/account/presentation/consent_gate.dart';
import 'package:anilord/features/admin/presentation/session_admin_gate.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/devices/presentation/device_session_host.dart';
import 'package:anilord/features/downloads/data/download_notifications.dart';
import 'package:anilord/features/downloads/data/download_providers.dart';
import 'package:anilord/features/downloads/data/download_service.dart';
import 'package:anilord/features/explore/data/recent_searches.dart';
import 'package:anilord/features/game/presentation/game_bootstrap.dart';
import 'package:anilord/features/library/data/continue_watching.dart';
import 'package:anilord/features/library/data/library_providers.dart';
import 'package:anilord/features/library/domain/library_entry.dart';
import 'package:anilord/features/notifications/data/library_alert_index.dart';
import 'package:anilord/features/notifications/data/notification_service.dart';
import 'package:anilord/features/notifications/data/notification_settings_controller.dart';
import 'package:anilord/features/notifications/data/notification_worker.dart';
import 'package:anilord/features/notifications/domain/notification_target.dart';
import 'package:anilord/features/public_profile/data/public_profile_providers.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
import 'package:anilord/features/sync/data/sync_providers.dart';
import 'package:anilord/features/sync/data/sync_scheduler.dart';
import 'package:anilord/features/sync/domain/sync_mode.dart';
import 'package:anilord/features/watch_stats/data/watch_stats_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class AnilordApp extends ConsumerStatefulWidget {
  const AnilordApp({super.key});

  @override
  ConsumerState<AnilordApp> createState() => _AnilordAppState();
}

class _AnilordAppState extends ConsumerState<AnilordApp> {
  String? _syncedUserId;
  SyncMode? _syncedMode;
  bool _verifiedSynced = false;
  Timer? _publicProfileTimer;

  late final LauncherIconScheduler _iconScheduler = LauncherIconScheduler(
    apply: syncNativeLauncherIcon,
    isBlocked: _iconSwitchBlocked,
    onLog: (String message) =>
        DiagnosticsLog.instance.event('launcherIcon', message),
  );

  bool _iconSwitchBlocked() {
    if (ref.read(authControllerProvider).isLoading) return true;
    if (ref.read(activeDownloadCountProvider) > 0) return true;
    if (AppUpdateDownload.busy) return true;
    try {
      final String path = ref
          .read(routerProvider)
          .routerDelegate
          .currentConfiguration
          .uri
          .path;
      if (path.startsWith('/auth') || path == AppRoutes.setup) return true;
    } on Object {
      // A missing router at early startup is not a blocking flow.
    }
    return false;
  }

  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () {
      _sideEffect(() async {
        _iconScheduler.onResumed();
        ref.read(sourceConfigProvider.notifier).refreshIfStale();
      });
      // Returning from the install-permission page finishes the install
      // with the already downloaded file; a resume also re-checks reminders.
      _sideEffect(() async {
        await UpdateDownloadManager.instance.resumePendingInstall();
      });
      _sideEffect(() => UpdateCenter.instance.tick());
      // A deleted or disabled account signs out on every device when that
      // device returns to the app.
      _sideEffect(
        () => ref.read(authControllerProvider.notifier).revalidateSession(),
      );
      // Coming back to the app pulls what the other devices wrote meanwhile.
      _syncOnResume();
      final AppUser? publicUser = _publicProfileUser();
      if (publicUser != null) {
        _sideEffect(
          () => ref.read(publicProfileServiceProvider).onAppOpen(publicUser),
        );
      }
      // A launch that lasted for hours still gets the newest episodes, instead
      // of waiting for the next periodic background check.
      _sideEffect(
        () => NotificationRunner.checkNow(
          ref.read(sharedPreferencesProvider),
        ).then((_) => _processSmartDownloads()),
      );
    },
    onPause: () {
      _sideEffect(() async {
        _iconScheduler.onPaused();
      });
      // Flush the content cache index while paused instead of on every read.
      _sideEffect(() async {
        final AnimeRepository repository = ref.read(animeRepositoryProvider);
        await repository.flushCache();
        repository.logCollectionSizes();
      });
      if (_hasAccount()) {
        _sideEffect(() => ref.read(syncServiceProvider).onBackground());
      }
      final AppUser? publicUser = _publicProfileUser();
      if (publicUser != null) {
        _sideEffect(
          () => ref.read(publicProfileServiceProvider).onBackground(publicUser),
        );
      }
    },
  );

  AppUser? _publicProfileUser() {
    final AppUser? user = ref.read(authControllerProvider).asData?.value;
    if (user == null || user.isGuest) return null;
    if (user.username == null || user.username!.isEmpty) return null;
    return user;
  }

  bool _hasAccount() {
    final AppUser? user = ref.read(authControllerProvider).asData?.value;
    return user != null && !user.isGuest && user.emailVerified;
  }

  /// Runs a background side effect that depends on Firebase or on the update
  /// state. A failure is reported, never allowed to escape into the UI.
  void _sideEffect(Future<void> Function() action) {
    try {
      unawaited(
        action().catchError((Object error, StackTrace stack) {
          Backend.recordError(error, stack);
        }),
      );
    } on Object catch (error, stack) {
      Backend.recordError(error, stack);
    }
  }

  /// Resume only flushes dirty items and reattaches listeners with the
  /// stored cursor. It never reads a collection.
  void _syncOnResume() {
    final AppUser? user = ref.read(authControllerProvider).asData?.value;
    if (user == null || user.isGuest || !user.emailVerified) return;
    final SyncMode mode = SyncModeX.fromName(
      ref.read(sharedPreferencesProvider).getString(SyncModeX.preferenceKey),
    );
    if (mode.isOff) return;
    _sideEffect(() => ref.read(syncServiceProvider).onResume());
  }

  @override
  void initState() {
    super.initState();
    // Verification and reset emails follow the app language.
    ref
        .read(authControllerProvider.notifier)
        .setLanguageCode(ref.read(localeControllerProvider).languageCode);
    ref.listenManual<AppThemeMode>(themeControllerProvider, (
      AppThemeMode? previous,
      AppThemeMode next,
    ) {
      _iconScheduler.onThemeChanged(next.name);
    });
    ref.listenManual<Locale>(localeControllerProvider, (
      Locale? previous,
      Locale next,
    ) {
      ref
          .read(authControllerProvider.notifier)
          .setLanguageCode(next.languageCode);
    });
    ref.listenManual<AsyncValue<AppUser?>>(authControllerProvider, (
      AsyncValue<AppUser?>? previous,
      AsyncValue<AppUser?> next,
    ) {
      // A local-only hint for the next cold start's splash: the account
      // backend is never awaited by the splash. The router corrects the
      // entrance when the real session state arrives.
      if (next is AsyncData<AppUser?>) {
        final AppUser? known = next.value;
        final String kind = known == null
            ? LastAuthKind.signedOut
            : (known.isGuest ? LastAuthKind.guest : LastAuthKind.account);
        final preferences = ref.read(sharedPreferencesProvider);
        if (preferences.getString(StorageKeys.lastAuthKind) != kind) {
          unawaited(preferences.setString(StorageKeys.lastAuthKind, kind));
        }
      }
      final AppUser? user = next.asData?.value;
      if (user == null || user.isGuest) {
        if (_syncedUserId != null) {
          _syncedUserId = null;
          _syncedMode = null;
          _verifiedSynced = false;
          _sideEffect(() => ref.read(syncServiceProvider).detach());
          _sideEffect(() => SyncScheduler.apply(SyncMode.off));
        }
        return;
      }
      final SyncMode mode = SyncModeX.fromName(
        ref.read(sharedPreferencesProvider).getString(SyncModeX.preferenceKey),
      );
      if (user.username != null && user.username!.isNotEmpty) {
        _sideEffect(
          () => ref.read(publicProfileServiceProvider).onAppOpen(user),
        );
      }
      if (_syncedUserId == user.id && _syncedMode == mode) {
        // The account data only becomes readable after the address is
        // verified, so a fresh sign-in on a new device pulls the library at
        // that moment instead of waiting for the next start.
        if (user.emailVerified && !_verifiedSynced) {
          _verifiedSynced = true;
          _sideEffect(
            () => ref
                .read(syncServiceProvider)
                .attach(user.id, enabled: true, mode: mode, verified: true),
          );
        }
        return;
      }
      _syncedUserId = user.id;
      _syncedMode = mode;
      _verifiedSynced = user.emailVerified;
      _sideEffect(
        () => ref
            .read(syncServiceProvider)
            .attach(
              user.id,
              enabled: true,
              mode: mode,
              verified: user.emailVerified,
            ),
      );
      _sideEffect(() => SyncScheduler.apply(mode));
    });
    _publicProfileTimer = Timer.periodic(kPublicSyncInterval, (_) {
      final AppUser? user = _publicProfileUser();
      if (user == null) return;
      _sideEffect(
        () => ref.read(publicProfileServiceProvider).syncIfDue(user),
      );
    });
    notificationIntent.addListener(_openNotification);
    downloadNotificationIntent.addListener(_applyDownloadIntent);
    updateNotificationIntent.addListener(_applyUpdateIntent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openNotification();
      // Warms the downloader so interrupted episodes resume on start-up.
      _sideEffect(() async {
        ref.read(downloadServiceProvider);
      });
      // An action pressed while the app was closed arrives before this
      // widget exists, so it is applied once the first frame is up.
      _applyDownloadIntent();
      _applyUpdateIntent();
      _sideEffect(_processSmartDownloads);
      // The cold-start Application handles the icon; keep the desired mode in
      // step for the next background switch.
      _sideEffect(() async {
        _iconScheduler.onThemeChanged(ref.read(themeControllerProvider).name);
      });
    });
  }

  @override
  void dispose() {
    _publicProfileTimer?.cancel();
    _lifecycle.dispose();
    _iconScheduler.dispose();
    notificationIntent.removeListener(_openNotification);
    downloadNotificationIntent.removeListener(_applyDownloadIntent);
    updateNotificationIntent.removeListener(_applyUpdateIntent);
    super.dispose();
  }

  /// Starts the smart downloads the background check queued for library
  /// titles, once the download engine is ready.
  Future<void> _processSmartDownloads() async {
    try {
      final DownloadService service = await ref.read(
        downloadServiceProvider.future,
      );
      await service.checkSmartQueue();
    } on Object {
      // Smart downloads are retried on the next resume.
    }
  }

  /// A notification button pauses, resumes or cancels the very task the
  /// interface is showing, whether the app was in the background or closed.
  void _applyDownloadIntent() {
    final DownloadNotificationIntent? intent = downloadNotificationIntent.value;
    if (intent == null) return;
    downloadNotificationIntent.value = null;
    unawaited(() async {
      try {
        final DownloadService service = await ref.read(
          downloadServiceProvider.future,
        );
        switch (intent.action) {
          case DownloadNotificationAction.pause:
            await service.pause(intent.downloadId);
          case DownloadNotificationAction.resume:
          case DownloadNotificationAction.retry:
            await service.resume(intent.downloadId);
          case DownloadNotificationAction.cancel:
            await service.cancel(intent.downloadId);
        }
      } on Object {
        // A notification action is a shortcut; the page stays authoritative.
      }
    }());
  }

  /// A pause, resume or cancel pressed on the update notification card.
  void _applyUpdateIntent() {
    final String? action = updateNotificationIntent.value;
    if (action == null) return;
    updateNotificationIntent.value = null;
    _sideEffect(() => UpdateCenter.instance.handleNotificationAction(action));
  }

  /// A notification tapped while the app is running opens its own screen: the
  /// player for a library episode, the latest tab for the digest.
  void _openNotification() {
    final NotificationTarget? target = notificationIntent.value;
    if (target == null || !mounted) return;
    try {
      final GoRouter router = ref.read(routerProvider);
      // The splash decides where the entrance lands and reads the same target.
      if (router.state.uri.path == AppRoutes.splash) return;
      notificationIntent.value = null;
      router.push(target.path);
    } on Object catch (error, stack) {
      Backend.recordError(error, stack);
    }
  }

  @override
  Widget build(BuildContext context) {
    final GoRouter router = ref.watch(routerProvider);
    final Locale locale = ref.watch(localeControllerProvider);
    final AppThemeMode themeMode = ref.watch(themeControllerProvider);
    final bool amoled = ref.watch(amoledModeProvider);
    final AppSettings settings = ref.watch(appSettingsProvider);
    final bool offline = ref.watch(offlineProvider);

    // The device holds one account at a time. When the scope changes, every
    // preference-backed state is rebuilt from the new, empty scope; the
    // providers that read a box already watch the scope themselves.
    ref.listen<SessionScope>(sessionScopeProvider, (
      SessionScope? previous,
      SessionScope next,
    ) {
      if (previous?.id == next.id) return;
      // Learned cover signals belong to the previous session only.
      CoverPlaceholderDetector.instance.reset();
      ref.invalidate(adultContentPreferenceProvider);
      ref.invalidate(recentSearchesProvider);
      ref.invalidate(notificationSettingsProvider);
      ref.invalidate(appSettingsProvider);
      ref.invalidate(libraryEntriesProvider);
      ref.invalidate(watchProgressProvider);
      ref.invalidate(watchStatsDailyProvider);
      ref.invalidate(watchStatsTotalsProvider);
      ref.invalidate(continueWatchingProvider);
      ref.invalidate(downloadStoreFutureProvider);
      ref.invalidate(downloadItemsProvider);
    });

    // Turning +18 content on or off, or the age lock lifting, applies to every
    // open list at once instead of after a restart.
    ref.listen<bool>(adultContentEnabledProvider, (bool? previous, bool next) {
      if (previous == next) return;
      ref.invalidate(animeRepositoryProvider);
      ref.invalidate(latestFeedProvider);
      ref.invalidate(featuredBatchesProvider);
      ref.invalidate(featuredFeedProvider);
      ref.invalidate(searchFeedProvider);
      ref.invalidate(libraryEntriesProvider);
      ref.invalidate(downloadItemsProvider);
      ref.invalidate(continueWatchingProvider);
    });

    ref.listen<AsyncValue<List<LibraryEntry>>>(libraryEntriesProvider, (
      AsyncValue<List<LibraryEntry>>? previous,
      AsyncValue<List<LibraryEntry>> next,
    ) {
      final List<LibraryEntry>? entries = next.asData?.value;
      if (entries == null) return;
      updateLibraryAlertIndex(ref.read(sharedPreferencesProvider), entries);
    });

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (BuildContext context) =>
          AppLocalizations.of(context).appName,
      theme: AppTheme.light,
      darkTheme: amoled ? AppTheme.black : AppTheme.dark,
      themeMode: themeMode.themeMode,
      themeAnimationDuration: AppDurations.themeSwitch,
      themeAnimationCurve: AppCurves.themeSwitch,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      routerConfig: router,
      scrollBehavior: const AppScrollBehavior(),
      builder: (BuildContext context, Widget? child) => AppFocusLifecycle(
        child: SystemUiFrame(
          child: Column(
            children: <Widget>[
              if (offline) const AppOfflineStrip(),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: offline,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(settings.textScale.factor),
                    ),
                    child: Stack(
                      children: <Widget>[
                        LanguageTransitionHost(
                          controller: ref.read(languageTransitionProvider),
                          child: OrientationGuard(
                            router: router,
                            child: child ?? const SizedBox.shrink(),
                          ),
                        ),
                        const AppUpdateGate(),
                        const UpdateConfigSync(),
                        const ConsentGate(),
                        const DeviceSessionHost(),
                        const GameBootstrap(child: SizedBox.shrink()),
                        const BackendReadinessKeeper(),
                        const SessionAdminGate(),
                        AppToastHost(ignoreTopInset: offline),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
