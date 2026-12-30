import 'dart:convert';

import 'package:anilord/features/library/domain/watch_progress.dart';
import 'package:anilord/features/watch_stats/domain/watch_stats_models.dart';

/// The schema version written on every synced document, so a future migration
/// can read old documents without guessing.
const int kSyncSchemaVersion = 1;

/// At most this many writes per batch (the Firestore limit is 500).
const int kSyncBatchLimit = 500;

/// Library and profile writes wait for the burst to settle.
const Duration kLibraryDebounce = Duration(milliseconds: 1500);

/// Progress is written at most once every 30 seconds while playing; pause, an
/// episode change, exit and backgrounding flush it immediately.
const Duration kProgressMinInterval = Duration(seconds: 30);

/// Statistics move at most once a minute while watching, plus immediately on
/// pause, episode change, exit and backgrounding.
const Duration kStatsMinInterval = Duration(seconds: 60);

/// The first statistics change after the app starts is pushed quickly instead
/// of waiting a full interval.
const Duration kStatsChangeDebounce = Duration(seconds: 2);

/// Kept for source compatibility: «فوري» now uses the same low statistics
/// cadence as the other active modes.
const Duration kStatsInstantInterval = kStatsMinInterval;

/// A settings burst coalesces into one debounced document write. Detection
/// plus debounce stays under two seconds so a change reaches the other devices
/// quickly.
const Duration kSettingsDebounce = Duration(milliseconds: 600);

/// Local settings prefs are compared this often; it is a local check only.
const Duration kSettingsLocalCheckInterval = Duration(milliseconds: 400);

/// A playing position must move at least this much before the interval push.
const int kProgressMeaningfulDeltaMs = 5000;

/// Cursor queries re-read this small window so equal timestamps are not lost.
/// Applying a document twice is idempotent.
const Duration kCursorOverlap = Duration(seconds: 2);

/// Cursor changes are persisted in batches, not once per delivered document.
const Duration kCursorPersistDelay = Duration(seconds: 2);

/// Tombstones are kept this long so a removal reaches every device before it
/// is cleaned up. A device offline longer than this does a full reconciliation.
const Duration kTombstoneTtl = Duration(days: 60);

/// Local tombstones older than the retention are deleted by id at most this
/// often, on Wi-Fi, in the background and only when idle.
const Duration kTombstoneCleanupInterval = Duration(days: 1);
const int kTombstoneCleanupBatch = 50;

/// A full integrity read is allowed at most once every this many days.
const Duration kIntegrityCheckInterval = Duration(days: 7);

/// In throttled (safety-valve) mode pulls are interval-based like a schedule.
const Duration kThrottledPullInterval = Duration(minutes: 15);

/// Listeners detach after this long in the background and reattach with the
/// stored cursor on return (no full read).
const Duration kBackgroundListenerGrace = Duration(minutes: 2);

/// Daily local budget guard. Crossing either threshold switches the rest of
/// the day to throttled sync; a new day returns to the chosen mode.
const int kDailyReadBudget = 3000;
const int kDailyWriteBudget = 4000;

/// A push retry backoff cap for failed outbox flushes.
const Duration kOutboxRetryMax = Duration(minutes: 5);

/// Listener re-attach backoff cap after an error.
const Duration kListenerRetryMax = Duration(minutes: 1);

/// A removal marker: kept instead of hard-deleting, so another device cannot
/// bring the entry back.
Map<String, Object?> tombstone(DateTime at) => <String, Object?>{
  'deleted': true,
  'updatedAt': at.toIso8601String(),
  'schemaVersion': kSyncSchemaVersion,
};

/// Whether a remote document marks a removal.
bool isTombstone(Map<String, Object?> data) => data['deleted'] == true;

/// Whether a tombstone is old enough to be cleaned up.
bool tombstoneExpired(DateTime updatedAt, {DateTime? now}) =>
    (now ?? DateTime.now()).difference(updatedAt) > kTombstoneTtl;

/// Splits a batch into chunks of at most [size].
List<List<T>> chunked<T>(List<T> items, [int size = kSyncBatchLimit]) {
  if (size <= 0) return <List<T>>[items];
  final List<List<T>> chunks = <List<T>>[];
  for (int start = 0; start < items.length; start += size) {
    final int end = (start + size).clamp(0, items.length);
    chunks.add(items.sublist(start, end));
  }
  return chunks;
}

/// The local library leaves on the device must never reappear from another
/// device: every id that was synced before and is gone now becomes a
/// tombstone.
List<String> removedIds(Set<String> previouslySynced, Set<String> current) {
  return previouslySynced
      .where((String id) => !current.contains(id))
      .toList(growable: false);
}

/// Progress: the newest edit wins (so a deliberate rewind is respected), while
/// «watched» is OR-merged so an episode finished on either device stays watched.
WatchProgress mergeProgress(WatchProgress local, WatchProgress remote) {
  // Newer timestamp wins; equal timestamps (clocks with second precision or
  // restored backups) fall back to the further position, then «watched», so
  // the merge stays commutative and both devices converge.
  final bool remoteWins =
      remote.updatedAt.isAfter(local.updatedAt) ||
      (remote.updatedAt.isAtSameMomentAs(local.updatedAt) &&
          (remote.positionMs > local.positionMs ||
              (remote.positionMs == local.positionMs &&
                  remote.isWatched &&
                  !local.isWatched)));
  final WatchProgress newer = remoteWins ? remote : local;
  final WatchProgress older = remoteWins ? local : remote;
  return WatchProgress(
    animeRef: newer.animeRef,
    episodeRef: newer.episodeRef,
    episodeNumber: newer.episodeNumber,
    positionMs: newer.positionMs,
    durationMs: newer.durationMs > 0 ? newer.durationMs : older.durationMs,
    isWatched: local.isWatched || remote.isWatched,
    updatedAt: newer.updatedAt,
    animeTitle: newer.animeTitle.isNotEmpty
        ? newer.animeTitle
        : older.animeTitle,
    coverUrl: newer.coverUrl.isNotEmpty ? newer.coverUrl : older.coverUrl,
    nextEpisodeRef: newer.nextEpisodeRef ?? older.nextEpisodeRef,
    nextEpisodeNumber: newer.nextEpisodeNumber ?? older.nextEpisodeNumber,
  );
}

/// Whether a remote progress document changes the local one: a newer edit, or
/// a watched mark that this device does not have yet.
bool progressNeedsImport(WatchProgress local, WatchProgress remote) {
  if (remote.updatedAt.isAfter(local.updatedAt)) {
    if (remote.positionMs != local.positionMs ||
        remote.durationMs != local.durationMs ||
        remote.animeRef != local.animeRef ||
        remote.episodeNumber != local.episodeNumber ||
        remote.animeTitle != local.animeTitle ||
        remote.coverUrl != local.coverUrl ||
        remote.nextEpisodeRef != local.nextEpisodeRef ||
        remote.nextEpisodeNumber != local.nextEpisodeNumber) {
      return true;
    }
  }
  if (remote.isWatched && !local.isWatched) return true;
  return false;
}

/// A stable JSON-like form used to compare settings values (lists and maps
/// compare by content, never by object identity).
String canonicalValue(Object? value) {
  if (value is Map) {
    final List<String> keys =
        value.keys.map((Object? key) => key.toString()).toList()..sort();
    return '{${<String>[for (final String key in keys) '${jsonEncode(key)}:${canonicalValue(value[key])}'].join(',')}}';
  }
  if (value is List) {
    return '[${value.map<Object?>(canonicalValue).join(',')}]';
  }
  return jsonEncode(value);
}

/// Whether two setting values are the same content.
bool sameSettingValue(Object? a, Object? b) =>
    canonicalValue(a) == canonicalValue(b);

/// The exact set of general settings that travel with the account. It is an
/// allow-list, not a deny-list: every other preference (notifications,
/// downloads, device choices, updates, migration flags, sync bookkeeping)
/// stays on the device. The Firestore rules accept exactly this set, so one
/// unknown key can never make the whole settings document fail to save.
const Set<String> kSyncedSettingKeys = <String>{
  'appearance.themeMode',
  'appearance.amoledBlack',
  'appearance.cardLayout',
  'appearance.textScale',
  'appearance.digits',
  'appearance.density',
  'appearance.locale',
  'settings.adultContent',
  'library.sort',
  'library.sortAscending',
  'library.continueHidden',
  'explore.recentSearches',
  'player.preferences',
  'player.animeOptions',
  'player.serverScores',
  'search.vocab.safe',
  'search.vocab.adult',
};

/// Whether [key] is a general setting that is shared between the devices of
/// one account.
bool isSyncedSettingKey(String key) => kSyncedSettingKeys.contains(key);

/// The recent search list, the only Explore key that is shared.
const String kRecentSearchesKey = 'explore.recentSearches';

/// The hidden ids of the «تابع المشاهدة» shelf.
const String kContinueHiddenKey = 'library.continueHidden';

/// The list keeps the newest ten queries, as the Explore screen does.
const int kRecentSearchesLimit = 10;

List<String> _stringList(Object? value) {
  if (value is! List) return const <String>[];
  return <String>[
    for (final Object? item in value)
      if (item != null && item.toString().trim().isNotEmpty)
        item.toString().trim(),
  ];
}

/// Joins two recent-search lists: [first] keeps its order, then every query
/// that only [second] has, capped at [kRecentSearchesLimit] and without
/// repeated queries.
List<String> mergeRecentSearches(List<String> first, List<String> second) {
  final List<String> out = <String>[];
  for (final String raw in <String>[...first, ...second]) {
    final String query = raw.trim();
    if (query.isEmpty) continue;
    if (out.any((String item) => item.toLowerCase() == query.toLowerCase())) {
      continue;
    }
    out.add(query);
    if (out.length == kRecentSearchesLimit) break;
  }
  return out;
}

/// The recent searches merge as a three-way list against the last synced
/// baseline: new searches from this device are added to the remote list, while
/// queries removed on either device stay removed (a clear never comes back).
List<String> _mergeSearchKey({
  required Object? local,
  required Object? baseline,
  required Object? remote,
}) {
  final List<String> localList = _stringList(local);
  final List<String> remoteList = _stringList(remote);
  final List<String> baselineList = _stringList(baseline);
  String norm(String value) => value.trim().toLowerCase();
  final Set<String> baselineKeys = baselineList.map(norm).toSet();
  final Set<String> localKeys = localList.map(norm).toSet();
  final List<String> localAdded = <String>[
    for (final String query in localList)
      if (!baselineKeys.contains(norm(query))) query,
  ];
  final Set<String> localRemoved = <String>{
    for (final String query in baselineList)
      if (!localKeys.contains(norm(query))) norm(query),
  };
  final List<String> out = <String>[];
  void add(String raw) {
    final String query = raw.trim();
    if (query.isEmpty) return;
    if (out.any((String item) => item.toLowerCase() == query.toLowerCase())) {
      return;
    }
    if (out.length >= kRecentSearchesLimit) return;
    out.add(query);
  }

  for (final String query in localAdded) {
    add(query);
  }
  for (final String query in remoteList) {
    if (localRemoved.contains(norm(query))) continue;
    add(query);
  }
  return out;
}

/// «تابع المشاهدة» hidden ids merge as a three-way set against the baseline:
/// a hide on one device and a restore on another both survive, and a removed
/// id never returns from a stale copy.
List<String> _mergeHiddenKey({
  required Object? local,
  required Object? baseline,
  required Object? remote,
}) {
  final List<String> localList = _stringListRaw(local);
  final List<String> remoteList = _stringListRaw(remote);
  final List<String> baselineList = _stringListRaw(baseline);
  final Set<String> baselineSet = baselineList.toSet();
  final Set<String> localSet = localList.toSet();
  final List<String> localAdded = <String>[
    for (final String id in localList)
      if (!baselineSet.contains(id)) id,
  ];
  final Set<String> localRemoved = <String>{
    for (final String id in baselineList)
      if (!localSet.contains(id)) id,
  };
  final Set<String> added = localAdded.toSet();
  return <String>[
    ...localAdded,
    for (final String id in remoteList)
      if (!localRemoved.contains(id) && !added.contains(id)) id,
  ];
}

List<String> _stringListRaw(Object? value) {
  if (value is! List) return const <String>[];
  return <String>[
    for (final Object? item in value)
      if (item != null && item.toString().isNotEmpty) item.toString(),
  ];
}

/// Per-setting merge: a setting the user changed on this device since the last
/// pull wins; every other setting takes the remote value. Recent searches and
/// the continue-watching hidden list merge by content so deletions travel.
Map<String, Object?> mergeSettings({
  required Map<String, Object?> local,
  required Map<String, Object?> baseline,
  required Map<String, Object?> remote,
}) {
  final Map<String, Object?> result = <String, Object?>{};
  for (final MapEntry<String, Object?> entry in remote.entries) {
    final String key = entry.key;
    if (key == kRecentSearchesKey) {
      result[key] = _mergeSearchKey(
        local: local[key],
        baseline: baseline[key],
        remote: entry.value,
      );
      continue;
    }
    if (key == kContinueHiddenKey) {
      result[key] = _mergeHiddenKey(
        local: local[key],
        baseline: baseline[key],
        remote: entry.value,
      );
      continue;
    }
    // A key this device removed since the baseline stays removed.
    if (!local.containsKey(key) && baseline.containsKey(key)) continue;
    final bool localChanged =
        local.containsKey(key) &&
        !sameSettingValue(local[key], baseline[key]);
    result[key] = localChanged ? local[key] : entry.value;
  }
  // A key that only exists locally is kept; a merge never drops it. A key the
  // remote removed stays removed unless this device changed it locally.
  for (final MapEntry<String, Object?> entry in local.entries) {
    if (remote.containsKey(entry.key)) continue;
    if (entry.key == kRecentSearchesKey ||
        entry.key == kContinueHiddenKey) {
      final List<String> merged = entry.key == kRecentSearchesKey
          ? _mergeSearchKey(
              local: entry.value,
              baseline: baseline[entry.key],
              remote: const <String>[],
            )
          : _mergeHiddenKey(
              local: entry.value,
              baseline: baseline[entry.key],
              remote: const <String>[],
            );
      if (merged.isNotEmpty) result[entry.key] = merged;
      continue;
    }
    final bool hadBaseline = baseline.containsKey(entry.key);
    final bool localChanged =
        hadBaseline && !sameSettingValue(baseline[entry.key], entry.value);
    if (hadBaseline && !localChanged) continue;
    result[entry.key] = entry.value;
  }
  return result;
}

/// Adds two daily statistics snapshots field by field. Used with a per-device
/// delta (local minus its last synced baseline) so remote totals are never
/// double counted.
DailyWatchStats addDailyStats(DailyWatchStats a, DailyWatchStats b) {
  final Map<String, AnimeWatchTime> anime = <String, AnimeWatchTime>{
    for (final MapEntry<String, AnimeWatchTime> entry in a.animeSeconds.entries)
      entry.key: entry.value,
  };
  for (final MapEntry<String, AnimeWatchTime> entry in b.animeSeconds.entries) {
    final AnimeWatchTime? previous = anime[entry.key];
    if (previous == null) {
      anime[entry.key] = entry.value;
    } else {
      anime[entry.key] = previous.copyWith(
        title: entry.value.title.isNotEmpty
            ? entry.value.title
            : previous.title,
        coverUrl: entry.value.coverUrl.isNotEmpty
            ? entry.value.coverUrl
            : previous.coverUrl,
        seconds: previous.seconds + entry.value.seconds,
      );
    }
  }
  final Map<String, int> genres = <String, int>{
    for (final MapEntry<String, int> entry in a.genreSeconds.entries)
      entry.key: entry.value,
  };
  for (final MapEntry<String, int> entry in b.genreSeconds.entries) {
    genres[entry.key] = (genres[entry.key] ?? 0) + entry.value;
  }
  final List<int> hours = List<int>.filled(24, 0);
  for (int i = 0; i < 24; i++) {
    final int first = i < a.hourSeconds.length ? a.hourSeconds[i] : 0;
    final int second = i < b.hourSeconds.length ? b.hourSeconds[i] : 0;
    hours[i] = first + second;
  }
  return DailyWatchStats(
    date: a.date,
    watchedSeconds: a.watchedSeconds + b.watchedSeconds,
    episodes: a.episodes + b.episodes,
    animeSeconds: anime,
    genreSeconds: genres,
    hourSeconds: hours,
  );
}

/// The part of [local] that has not been synced since [baseline], clamped at
/// zero so a reset can never subtract from another device's totals.
DailyWatchStats statsDelta(DailyWatchStats local, DailyWatchStats? baseline) {
  if (baseline == null) return local;
  int nonNegative(int value) => value < 0 ? 0 : value;
  final Map<String, AnimeWatchTime> anime = <String, AnimeWatchTime>{};
  for (final MapEntry<String, AnimeWatchTime> entry
      in local.animeSeconds.entries) {
    final int previous = baseline.animeSeconds[entry.key]?.seconds ?? 0;
    final int seconds = nonNegative(entry.value.seconds - previous);
    if (seconds > 0) {
      anime[entry.key] = entry.value.copyWith(seconds: seconds);
    }
  }
  final Map<String, int> genres = <String, int>{};
  for (final MapEntry<String, int> entry in local.genreSeconds.entries) {
    final int seconds = nonNegative(
      entry.value - (baseline.genreSeconds[entry.key] ?? 0),
    );
    if (seconds > 0) genres[entry.key] = seconds;
  }
  final List<int> hours = List<int>.filled(24, 0);
  for (int i = 0; i < 24; i++) {
    final int current = i < local.hourSeconds.length ? local.hourSeconds[i] : 0;
    final int previous = i < baseline.hourSeconds.length
        ? baseline.hourSeconds[i]
        : 0;
    hours[i] = nonNegative(current - previous);
  }
  return DailyWatchStats(
    date: local.date,
    watchedSeconds: nonNegative(local.watchedSeconds - baseline.watchedSeconds),
    episodes: nonNegative(local.episodes - baseline.episodes),
    animeSeconds: anime,
    genreSeconds: genres,
    hourSeconds: hours,
  );
}

/// Merges a device's daily statistics with the cloud copy without double
/// counting: remote total + the local change since the last baseline.
DailyWatchStats mergeDailyStats({
  required DailyWatchStats local,
  required DailyWatchStats? baseline,
  required DailyWatchStats? remote,
}) {
  final DailyWatchStats delta = statsDelta(local, baseline);
  if (remote == null) return delta;
  return addDailyStats(remote, delta);
}

/// The settings that changed locally since the last successful push.
Map<String, Object?> changedSettings({
  required Map<String, Object?> local,
  required Map<String, Object?> baseline,
}) {
  final Map<String, Object?> changed = <String, Object?>{};
  for (final MapEntry<String, Object?> entry in local.entries) {
    if (!baseline.containsKey(entry.key) ||
        !sameSettingValue(baseline[entry.key], entry.value)) {
      changed[entry.key] = entry.value;
    }
  }
  // A removed key is a change too; null marks the removal.
  for (final String key in baseline.keys) {
    if (!local.containsKey(key)) changed[key] = null;
  }
  return changed;
}

/// The day key of the local write counter.
String writeDayKey(DateTime at) =>
    'sync_writes_${at.toIso8601String().substring(0, 10)}';

/// A local daily write counter. When a day goes over [limit], the service
/// only writes on pause/exit instead of on every change.
class SyncWriteBudget {
  SyncWriteBudget({
    this.limit = kDailyWriteBudget,
    required this.read,
    required this.write,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int limit;
  final int Function(String key) read;
  final void Function(String key, int value) write;
  final DateTime Function() _clock;

  bool canWrite({int cost = 1}) {
    final int used = read(writeDayKey(_clock()));
    return used + cost <= limit;
  }

  void record({int cost = 1}) {
    final String key = writeDayKey(_clock());
    write(key, read(key) + cost);
  }
}
