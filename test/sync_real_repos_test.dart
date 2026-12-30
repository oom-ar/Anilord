import 'dart:io';

import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/features/library/data/hive_library_repository.dart';
import 'package:anilord/features/library/data/hive_watch_progress_repository.dart';
import 'package:anilord/features/library/domain/library_entry.dart';
import 'package:anilord/features/library/domain/library_section.dart';
import 'package:anilord/features/library/domain/watch_progress.dart';
import 'package:anilord/features/sync/data/sync_service.dart';
import 'package:anilord/features/watch_stats/data/hive_watch_stats_repository.dart';
import 'package:anilord/features/watch_stats/domain/watch_stats_models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('returning device with stored cursor pulls newer progress, stats and settings', () async {
    final Directory dir = await Directory.systemTemp.createTemp('diag2');
    Hive.init(dir.path);
    await Hive.openBox<dynamic>('library_entries');
    await Hive.openBox<dynamic>('watch_progress');
    await Hive.openBox<dynamic>('watch_stats');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final FakeFirebaseFirestore firestore = FakeFirebaseFirestore();

    const AnimeRef anime = AnimeRef(sourceId: 'test', key: 'a1');
    const EpisodeRef episode = EpisodeRef(sourceId: 'test', animeKey: 'a1', key: 'e1');
    final DateTime t0 = DateTime.utc(2026, 6, 1, 12);
    final DateTime t1 = t0.add(const Duration(minutes: 10));

    const AnimeSummary summary = AnimeSummary(ref: anime, title: 'T', coverUrl: '');
    final LibraryEntry entry = LibraryEntry(
      animeRef: anime,
      snapshot: summary,
      section: LibrarySection.watching,
      addedAt: t0,
      updatedAt: t0,
    );
    Future<void> seedLibrary(DateTime at) => firestore
        .doc('users/u1/library/${anime.opaque}')
        .set(<String, Object?>{...entry.toJson(), 'schemaVersion': 1, 'updatedAt': Timestamp.fromDate(at)});
    Future<void> seedProgress(int pos, bool watched, DateTime at) => firestore
        .doc('users/u1/progress/${episode.opaque}')
        .set(<String, Object?>{
          ...WatchProgress(
            animeRef: anime,
            episodeRef: episode,
            episodeNumber: 1,
            positionMs: pos,
            durationMs: 1440000,
            isWatched: watched,
            updatedAt: at,
            animeTitle: 'T',
            coverUrl: '',
          ).toJson(),
          'schemaVersion': 1,
          'updatedAt': Timestamp.fromDate(at),
        });
    Future<void> seedStats(int seconds, int episodes, DateTime at) => firestore
        .doc('users/u1/stats/2026-06-01')
        .set(<String, Object?>{
          ...DailyWatchStats(
            date: DateTime(2026, 6, 1),
            watchedSeconds: seconds,
            episodes: episodes,
            hourSeconds: List<int>.filled(24, 0),
          ).toJson(),
          'schemaVersion': 1,
          'updatedAt': Timestamp.fromDate(at),
        });
    Future<void> seedSettings(List<String> searches, DateTime at) => firestore
        .doc('users/u1/settings/app')
        .set(<String, Object?>{
          'values': <String, Object?>{'explore.recentSearches': searches},
          'schemaVersion': 1,
          'updatedAt': Timestamp.fromDate(at),
        });

    await seedLibrary(t0);
    await seedProgress(1000, false, t0);
    await seedStats(60, 0, t0);
    await seedSettings(<String>['first'], t0);

    final HiveLibraryRepository library = HiveLibraryRepository(Hive.box<dynamic>('library_entries'));
    final HiveWatchProgressRepository progressRepo = HiveWatchProgressRepository(Hive.box<dynamic>('watch_progress'));
    final HiveWatchStatsRepository stats = HiveWatchStatsRepository(Hive.box<dynamic>('watch_stats'));
    SyncService makeService() => SyncService(
      firestore: firestore,
      library: library,
      progress: progressRepo,
      preferences: prefs,
      stats: stats,
      deviceNamespace: 'B',
    );
    SyncService service = makeService();
    await service.attach('u1', enabled: true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(progressRepo.progress(episode)?.positionMs, 1000);
    expect(prefs.getStringList('explore.recentSearches'), <String>['first']);
    await service.detach();
    await Future<void>.delayed(const Duration(milliseconds: 100));

    // Another device writes newer data while this one is closed.
    await seedLibrary(t1);
    await seedProgress(90000, true, t1);
    await seedStats(600, 1, t1);
    await seedSettings(<String>['second', 'first'], t1);

    service = makeService();
    await service.attach('u1', enabled: true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    // ignore: avoid_print
    print('progress=${progressRepo.progress(episode)?.positionMs}/${progressRepo.progress(episode)?.isWatched} '
        'stats=${(await stats.watchDaily().first).single.watchedSeconds}/${(await stats.watchDaily().first).single.episodes} '
        'searches=${prefs.getStringList('explore.recentSearches')} '
        'diag=${service.diagnostics().lastFullReadReason}');
    expect(progressRepo.progress(episode)?.positionMs, 90000);
    expect(progressRepo.progress(episode)?.isWatched, isTrue);
    final DailyWatchStats d = (await stats.watchDaily().first).single;
    expect(d.watchedSeconds, 600);
    expect(d.episodes, 1);
    expect(prefs.getStringList('explore.recentSearches'), <String>['second', 'first']);

    await service.detach();
    library.dispose();
    progressRepo.dispose();
    stats.dispose();
    await Hive.close();
    await dir.delete(recursive: true);
  });
}
