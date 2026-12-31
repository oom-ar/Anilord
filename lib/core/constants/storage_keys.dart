// Preference keys used to persist the user's choices.

/// Values of [StorageKeys.lastAuthKind].
abstract final class LastAuthKind {
  static const String account = 'account';
  static const String guest = 'guest';
  static const String signedOut = 'signedOut';
}

abstract final class StorageKeys {
  static const String themeMode = 'appearance.themeMode';
  static const String amoledBlack = 'appearance.amoledBlack';
  static const String adultContent = 'settings.adultContent';
  static const String setupDone = 'settings.setupDone';
  static const String cardLayout = 'appearance.cardLayout';
  static const String textScale = 'appearance.textScale';
  static const String digits = 'appearance.digits';
  static const String density = 'appearance.density';
  static const String locale = 'appearance.locale';

  /// Device-level: the tab the last session ended on.
  static const String lastTab = 'appearance.lastTab';

  static const String authSession = 'auth.session';
  static const String authAccounts = 'auth.accounts';

  /// The account whose data the device currently holds.
  static const String sessionScope = 'session.scope';

  /// Local hint of the last known session kind ([LastAuthKind]). It lets the
  /// splash pick the entrance from local state without waiting for the
  /// account backend; the router corrects it when the real state arrives.
  static const String lastAuthKind = 'session.lastKind';

  /// A Firestore cache wipe that has to be retried on the next cold start.
  static const String firestorePendingWipe = 'system.firestorePendingWipe';

  /// Local marker of an account deletion that started but did not finish.
  static const String pendingDeletion = 'auth.pendingDeletion';

  /// Last known profile completion state per account uid.
  static const String profileCompletePrefix = 'auth.profileComplete.';

  static const String playerPreferences = 'player.preferences';
  static const String playerAnimeOptions = 'player.animeOptions';
  static const String playerServerScores = 'player.serverScores';

  static const String downloadPreferences = 'downloads.preferences';

  /// New library episodes the background check queued for smart download.
  static const String downloadSmartQueue = 'downloads.smartQueue';

  static const String notificationPreferences = 'notifications.preferences';
  static const String notificationSeenEpisodes = 'notifications.seenEpisodes';
  static const String notificationPrimed = 'notifications.primed';
  static const String notificationLastRun = 'notifications.lastRun';
  static const String notificationDiagnostics = 'notifications.diagnostics';
  static const String notificationSchedule = 'notifications.schedule';
  static const String notificationQueue = 'notifications.queue';
  static const String notificationInbox = 'notifications.inbox';
  static const String libraryAlertIndex = 'notifications.libraryIndex';

  static const String sourceConfig = 'sources.config';
  static const String sourceConfigFetchedAt = 'sources.fetchedAt';

  /// Device-level: the language chosen for voice search (`null` = app
  /// language). Never synced.
  static const String voiceLocale = 'voice.locale';

  static const String librarySort = 'library.sort';
  static const String librarySortAscending = 'library.sortAscending';
  static const String continueWatchingHidden = 'library.continueHidden';
  static const String recentSearches = 'explore.recentSearches';

  static const String updateDismissedVersion = 'app.updateDismissed';

  /// The version the update notice was already shown and announced for.
  static const String updateNotifiedVersion = 'app.updateNotified';

  /// The newest release the app has seen, kept so the settings dot and the
  /// highlighted row survive a restart and work offline.
  static const String updateLatestVersion = 'app.updateLatest';

  /// The release whose green dot was cleared by opening settings.
  static const String updateDotDismissedVersion = 'app.updateDotDismissed';

  /// The release list cached for «ما الجديد» and the release history.
  static const String updateReleaseCache = 'app.updateReleaseCache';

  /// The installed version seen at the previous open.
  static const String updateLastRunVersion = 'app.updateLastRun';

  /// The version whose «جديد» badge is active, and when it started.
  static const String updateBadgeVersion = 'app.updateBadgeVersion';
  static const String updateBadgeStartedAt = 'app.updateBadgeStartedAt';

  /// «ما الجديد» waiting to open once after an update.
  static const String updateWhatsNewPending = 'app.updateWhatsNewPending';

  /// The last time the update reminder was posted, and for which version.
  static const String updateReminderAt = 'app.updateReminderAt';
  static const String updateReminderVersion = 'app.updateReminderVersion';

  /// The update download state and the update preferences (auto update).
  static const String updateDownloadState = 'app.updateDownload';
  static const String updatePreferences = 'app.updatePreferences';
  static const String updatePendingInstallVersion = 'app.updatePendingInstall';

  /// The newest minimum version announced by an admin. Kept on the device so
  /// closing the internet cannot bypass a forced update.
  static const String minimumVersion = 'app.minimumVersion';

  /// Admin posts that were already announced by the notification check.
  static const String adminPostsNotified = 'notifications.adminPostsSeen';

  /// Cached first page of admin posts and their comments (offline read).
  static const String postsCache = 'posts.cache';
  static const String postCommentsCachePrefix = 'posts.comments.';

  static const String dataSaverMode = 'settings.dataSaverMode';
  static const String randomHistory = 'explore.randomHistory';

  /// Device-level: the tab restored after the splash.
  static const String lastTabRestored = 'appearance.lastTabRestored';

  /// The titles the last session's suggestions opened with.
  static const String suggestionsHistory = 'explore.suggestionsHistory';

  /// Set after the one-time cleanup of the removed catalogue's local data.
  static const String removedSourceCleanup = 'migration.removedSourceV1';

  /// Set after the one-time cleanup of the other removed catalogues.
  static const String removedSourceCleanupV2 = 'migration.removedSourceV2';
}
