import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/features/library/domain/watch_progress.dart';
import 'package:anilord/features/sync/domain/sync_rules.dart';
import 'package:flutter_test/flutter_test.dart';

WatchProgress _progress({
  required int positionMs,
  required DateTime at,
  bool watched = false,
}) {
  return WatchProgress(
    animeRef: const AnimeRef(sourceId: 'test', key: 'a1'),
    episodeRef: const EpisodeRef(sourceId: 'test', animeKey: 'a1', key: 'e1'),
    episodeNumber: 1,
    positionMs: positionMs,
    durationMs: 1440000,
    isWatched: watched,
    updatedAt: at,
    animeTitle: 'Test',
    coverUrl: '',
  );
}

void main() {
  group('mergeProgress', () {
    test('the newest edit wins the position and watched is OR-merged', () {
      final DateTime now = DateTime.utc(2026, 1, 10);
      final WatchProgress local = _progress(positionMs: 900000, at: now);
      final WatchProgress remote = _progress(
        positionMs: 300000,
        at: now.add(const Duration(minutes: 5)),
        watched: true,
      );
      final WatchProgress merged = mergeProgress(local, remote);
      expect(merged.positionMs, 300000);
      expect(merged.isWatched, isTrue);
      expect(merged.updatedAt, remote.updatedAt);
    });

    test('a remote document that only adds watched is worth importing', () {
      final DateTime now = DateTime.utc(2026, 1, 10);
      final WatchProgress local = _progress(positionMs: 5000, at: now);
      final WatchProgress remote = _progress(
        positionMs: 5000,
        at: now,
        watched: true,
      );
      expect(progressNeedsImport(local, remote), isTrue);
      expect(progressNeedsImport(remote, local), isFalse);
    });
  });

  group('tombstones', () {
    test('removed ids are exactly the previously synced ids now gone', () {
      expect(removedIds(<String>{'a', 'b', 'c'}, <String>{'a', 'c'}), <String>[
        'b',
      ]);
    });

    test('a tombstone is recognisable and expires after the ttl', () {
      final DateTime at = DateTime.utc(2026, 1, 1);
      final Map<String, Object?> marker = tombstone(at);
      expect(isTombstone(marker), isTrue);
      expect(marker['schemaVersion'], kSyncSchemaVersion);
      expect(
        tombstoneExpired(
          at,
          now: at.add(kTombstoneTtl - const Duration(days: 1)),
        ),
        isFalse,
      );
      expect(
        tombstoneExpired(
          at,
          now: at.add(kTombstoneTtl + const Duration(days: 1)),
        ),
        isTrue,
      );
    });
  });

  group('chunked', () {
    test('splits into batches of at most 500', () {
      final List<int> items = List<int>.generate(1201, (int i) => i);
      final List<List<int>> chunks = chunked(items);
      expect(chunks.length, 3);
      expect(chunks.first.length, 500);
      expect(chunks.last.length, 201);
      expect(chunks.expand((List<int> c) => c).length, 1201);
    });

    test('an empty list has no chunks', () {
      expect(chunked(<int>[]), isEmpty);
    });
  });

  group('isSyncedSettingKey', () {
    test('keeps appearance, library and player settings', () {
      for (final String key in <String>[
        'appearance.themeMode',
        'appearance.locale',
        'library.sort',
        'player.preferences',
      ]) {
        expect(isSyncedSettingKey(key), isTrue, reason: key);
      }
    });

    test('never leaves the device with notifications or downloads', () {
      for (final String key in <String>[
        'notifications.preferences',
        'notifications.inbox',
        'settings.setupDone',
        'session.scope',
        'downloads.preferences',
        'settings.dataSaverMode',
        'sources.config',
        'app.updateDismissed',
        'auth.session',
        'sync_outbox',
        'guest.syncPromptShown',
        'explore.randomHistory',
        'explore.suggestionsHistory',
      ]) {
        expect(isSyncedSettingKey(key), isFalse, reason: key);
      }
    });

    test('shares the recent searches between the devices', () {
      expect(isSyncedSettingKey('explore.recentSearches'), isTrue);
      expect(
        mergeRecentSearches(<String>['one', 'two'], <String>['two', 'three']),
        <String>['one', 'two', 'three'],
      );
    });
  });

  group('mergeSettings', () {
    test('a locally changed key wins, the rest take the remote value', () {
      final Map<String, Object?> merged = mergeSettings(
        local: <String, Object?>{
          'appearance.themeMode': 'light',
          'library.sort': 'title',
        },
        baseline: <String, Object?>{
          'appearance.themeMode': 'dark',
          'library.sort': 'title',
        },
        remote: <String, Object?>{
          'appearance.themeMode': 'light',
          'library.sort': 'added',
          'appearance.textScale': 1.2,
        },
      );
      expect(merged['appearance.themeMode'], 'light');
      expect(merged['library.sort'], 'added');
      expect(merged['appearance.textScale'], 1.2);
    });

    test('a clear on another device wins when this device did not change', () {
      final Map<String, Object?> merged = mergeSettings(
        local: <String, Object?>{
          'explore.recentSearches': <String>['one', 'two'],
        },
        baseline: <String, Object?>{
          'explore.recentSearches': <String>['one', 'two'],
        },
        remote: <String, Object?>{
          'explore.recentSearches': <String>[],
        },
      );
      expect(merged['explore.recentSearches'], isEmpty);
    });

    test('only changed keys are pushed', () {
      expect(
        changedSettings(
          local: <String, Object?>{'a': 1, 'b': 2},
          baseline: <String, Object?>{'a': 1, 'b': 3},
        ),
        <String, Object?>{'b': 2},
      );
    });
  });

  group('SyncWriteBudget', () {
    test('records per day and stops at the limit', () {
      final Map<String, int> store = <String, int>{};
      final DateTime day = DateTime.utc(2026, 3, 4, 12);
      final SyncWriteBudget budget = SyncWriteBudget(
        limit: 10,
        read: (String key) => store[key] ?? 0,
        write: (String key, int value) => store[key] = value,
        clock: () => day,
      );
      expect(budget.canWrite(cost: 8), isTrue);
      budget.record(cost: 8);
      expect(budget.canWrite(cost: 3), isFalse);
      expect(budget.canWrite(cost: 2), isTrue);
      budget.record(cost: 2);
      expect(store[writeDayKey(day)], 10);
    });
  });

  group('conflict and deletion rules', () {
    test('a newer rewind wins, while watched stays merged', () {
      final DateTime t1 = DateTime.utc(2026, 1, 10, 10);
      final DateTime t2 = t1.add(const Duration(minutes: 1));
      final WatchProgress older = _progress(positionMs: 900000, at: t1);
      final WatchProgress newer = _progress(positionMs: 1000, at: t2, watched: true);
      final WatchProgress merged = mergeProgress(older, newer);
      expect(merged.positionMs, 1000);
      expect(merged.isWatched, isTrue);
      expect(merged.updatedAt, t2);
    });

    test('search history merges additions and deletions against the baseline', () {
      final Map<String, Object?> merged = mergeSettings(
        local: <String, Object?>{
          'explore.recentSearches': <String>['three', 'one', 'two'],
        },
        baseline: <String, Object?>{
          'explore.recentSearches': <String>['one', 'two'],
        },
        remote: <String, Object?>{
          'explore.recentSearches': <String>['two'],
        },
      );
      expect(
        merged['explore.recentSearches'],
        <String>['three', 'two'],
        reason: 'the new search travels and the removed one does not return',
      );
    });

    test('continue-watching hidden ids merge hide and restore independently', () {
      final Map<String, Object?> merged = mergeSettings(
        local: <String, Object?>{
          'library.continueHidden': <String>['a', 'b'],
        },
        baseline: <String, Object?>{
          'library.continueHidden': <String>['a'],
        },
        remote: <String, Object?>{
          'library.continueHidden': <String>[],
        },
      );
      expect(
        merged['library.continueHidden'],
        <String>['b'],
        reason: 'b stays hidden and a restored on the other device stays visible',
      );
    });
  });
}
