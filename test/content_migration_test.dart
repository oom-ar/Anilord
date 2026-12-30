import 'dart:convert';
import 'dart:io';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/settings/available_sources.dart';
import 'package:anilord/core/settings/removed_source_migration.dart';
import 'package:anilord/core/sources/config/source_config.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/providers.dart';
import 'package:anilord/core/sources/support/content_cache.dart';
import 'package:anilord/features/notifications/domain/alert_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('removed sources are gone from the source list', () {
    test('bundled config and a legacy remote config never build them', () {
      expect(
        SourceConfig.bundled.sources.keys.toSet(),
        <String>{'catalogue', 'cartoony', 'classics'},
      );
      final SourceConfig legacy = SourceConfig.tryParse(
        jsonEncode(<String, Object?>{
          'version': 1,
          'sources': <String, Object?>{
            'catalogue': <String, Object?>{},
            kRemovedDubbedSourceId: <String, Object?>{},
            kRemovedToonsSourceId: <String, Object?>{},
            kRemovedSourceId: <String, Object?>{},
          },
        }),
      )!;
      expect(_build(legacy).ids, <String>[ 'catalogue', 'cartoony', 'classics']);
      // Even a remote kill switch cannot re-enable a removed source.
      final SourceConfig onlyRemoved = SourceConfig.tryParse(
        jsonEncode(<String, Object?>{
          'version': 1,
          'sources': <String, Object?>{kRemovedSourceId: <String, Object?>{}},
        }),
      )!;
      expect(_build(onlyRemoved).ids, <String>['catalogue', 'cartoony', 'classics']);
    });

    test('only the remaining catalogue id is available', () {
      expect(isAvailableSourceId('catalogue'), isTrue);
      expect(isAvailableSourceId('cartoony'), isTrue);
      expect(isAvailableSourceId('classics'), isTrue);
      expect(isAvailableSourceId(kRemovedDubbedSourceId), isFalse);
      expect(isAvailableSourceId(kRemovedToonsSourceId), isFalse);
      expect(isAvailableSourceId(kRemovedSourceId), isFalse);
      expect(isAvailableSourceId('unknown'), isFalse);
      expect(isAvailableSourceId(null), isFalse);
      expect(kAvailableSourceIds, <String>{'catalogue', 'cartoony', 'classics'});
    });
  });

  group('one-time cleanup of the removed source data', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('anilord_cleanup_');
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    tearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    test('purges only removed cache, files, baselines and queue', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Directory cacheDir = Directory('${temp.path}/cache');
      await cacheDir.create();
      final ContentCache cache = ContentCache(directory: cacheDir);

      Map<String, Object?> identity(Object value) =>
          value as Map<String, Object?>;
      for (final String removed in kRemovedSourceIds) {
        await cache.write(
          'source:$removed',
          'details|old|',
          <String, Object?>{'v': 1},
          identity,
        );
      }
      await cache.write(
        'feed',
        'latest|catalogue,$kRemovedDubbedSourceId,$kRemovedToonsSourceId'
            ',$kRemovedSourceId|adultHidden',
        <String, Object?>{'v': 2},
        identity,
      );
      await cache.write('source:catalogue', 'details|live|', <String, Object?>{
        'v': 3,
      }, identity);
      await cache.write(
        'feed',
        'latest|catalogue|adultHidden',
        <String, Object?>{'v': 4},
        identity,
      );

      final File oldCatalogue = File(
        '${temp.path}/catalogue_${kRemovedSourceId.split('-').last}.json',
      );
      await oldCatalogue.writeAsString('{}');
      final File oldDubbed = File('${temp.path}/catalogue_' 'sp.json');
      await oldDubbed.writeAsString('{}');

      const EpisodeRef oldEp = EpisodeRef(
        sourceId: kRemovedSourceId,
        animeKey: 'a',
        key: 'e',
      );
      const EpisodeRef dubbedEp = EpisodeRef(
        sourceId: kRemovedDubbedSourceId,
        animeKey: 'a',
        key: 'e',
      );
      const EpisodeRef toonsEp = EpisodeRef(
        sourceId: kRemovedToonsSourceId,
        animeKey: 'a',
        key: 'e',
      );
      const EpisodeRef liveEp = EpisodeRef(
        sourceId: 'catalogue',
        animeKey: 'b',
        key: 'e',
      );
      const AnimeRef oldAnime = AnimeRef(sourceId: kRemovedSourceId, key: 'a');
      const AnimeRef dubbedAnime = AnimeRef(
        sourceId: kRemovedDubbedSourceId,
        key: 'a',
      );
      const AnimeRef toonsAnime = AnimeRef(
        sourceId: kRemovedToonsSourceId,
        key: 'a',
      );
      const AnimeRef liveAnime = AnimeRef(sourceId: 'catalogue', key: 'b');
      await prefs.setStringList(StorageKeys.notificationSeenEpisodes, <String>[
        oldEp.opaque,
        dubbedEp.opaque,
        toonsEp.opaque,
        liveEp.opaque,
      ]);
      await prefs.setStringList(StorageKeys.libraryAlertIndex, <String>[
        oldAnime.opaque,
        dubbedAnime.opaque,
        toonsAnime.opaque,
        liveAnime.opaque,
      ]);
      await prefs.setString(
        StorageKeys.notificationQueue,
        jsonEncode(<Map<String, Object?>>[
          <String, Object?>{
            'alert': EpisodeAlert(
              workId: oldAnime.opaque,
              episodeId: oldEp.opaque,
              title: 'old',
              episodeNumber: 1,
            ).toJson(),
          },
          <String, Object?>{
            'alert': EpisodeAlert(
              workId: dubbedAnime.opaque,
              episodeId: dubbedEp.opaque,
              title: 'dubbed',
              episodeNumber: 1,
            ).toJson(),
          },
          <String, Object?>{
            'alert': EpisodeAlert(
              workId: toonsAnime.opaque,
              episodeId: toonsEp.opaque,
              title: 'toons',
              episodeNumber: 1,
            ).toJson(),
          },
          <String, Object?>{
            'alert': EpisodeAlert(
              workId: liveAnime.opaque,
              episodeId: liveEp.opaque,
              title: 'live',
              episodeNumber: 1,
            ).toJson(),
          },
        ]),
      );
      await prefs.setString(
        'settings.contentKinds',
        jsonEncode(<String>['anime', 'dubbed', 'arabicToons']),
      );
      // User data must survive untouched.
      await prefs.setStringList('libraryBox', <String>['kept']);
      await prefs.setString('watchProgressBox', 'kept');

      await runRemovedSourceCleanup(
        preferences: prefs,
        purgeCache: (String sourceId) => cache
            .clear(namespace: 'source:$sourceId')
            .then((_) => cache.purgeContaining(sourceId)),
        supportDirectory: temp,
      );

      for (final String removed in kRemovedSourceIds) {
        expect(
          await cache.read<Map<String, Object?>>(
            'source:$removed',
            'details|old|',
            (Map<String, Object?> json) => json,
          ),
          isNull,
        );
      }
      expect(
        await cache.read<Map<String, Object?>>(
          'feed',
          'latest|catalogue,$kRemovedDubbedSourceId,$kRemovedToonsSourceId'
              ',$kRemovedSourceId|adultHidden',
          (Map<String, Object?> json) => json,
        ),
        isNull,
      );
      expect(
        (await cache.read<Map<String, Object?>>(
          'source:catalogue',
          'details|live|',
          (Map<String, Object?> json) => json,
        ))?.value,
        <String, Object?>{'v': 3},
      );
      expect(
        (await cache.read<Map<String, Object?>>(
          'feed',
          'latest|catalogue|adultHidden',
          (Map<String, Object?> json) => json,
        ))?.value,
        <String, Object?>{'v': 4},
      );
      expect(await oldCatalogue.exists(), isFalse);
      expect(await oldDubbed.exists(), isFalse);
      expect(
        prefs.getStringList(StorageKeys.notificationSeenEpisodes),
        <String>[liveEp.opaque],
      );
      expect(prefs.getStringList(StorageKeys.libraryAlertIndex), <String>[
        liveAnime.opaque,
      ]);
      final List<Object?> queue = jsonDecode(
        prefs.getString(StorageKeys.notificationQueue)!,
      ) as List<Object?>;
      expect(queue, hasLength(1));
      expect(prefs.getString('settings.contentKinds'), isNull);
      expect(prefs.getBool(StorageKeys.removedSourceCleanup), isTrue);
      expect(prefs.getBool(StorageKeys.removedSourceCleanupV2), isTrue);
      expect(prefs.getStringList('libraryBox'), <String>['kept']);
      expect(prefs.getString('watchProgressBox'), 'kept');

      // A second launch does nothing and keeps the flags.
      await runRemovedSourceCleanup(
        preferences: prefs,
        purgeCache: (_) async => fail('cleanup must run once'),
        supportDirectory: temp,
      );
    });

    test('runs the second cleanup even when the first one already ran', () async {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(StorageKeys.removedSourceCleanup, true);
      await prefs.setString(
        'settings.contentKinds',
        jsonEncode(<String>['anime']),
      );
      final List<String> purged = <String>[];
      await runRemovedSourceCleanup(
        preferences: prefs,
        purgeCache: (String sourceId) async => purged.add(sourceId),
        supportDirectory: temp,
      );
      expect(
        purged,
        containsAll(<String>[kRemovedDubbedSourceId, kRemovedToonsSourceId]),
      );
      expect(purged, isNot(contains(kRemovedSourceId)));
      expect(prefs.getString('settings.contentKinds'), isNull);
      expect(prefs.getBool(StorageKeys.removedSourceCleanupV2), isTrue);
    });
  });
}

class AnimeRepositoryMeaning {
  const AnimeRepositoryMeaning(this.ids);

  final List<String> ids;
}

AnimeRepositoryMeaning _build(SourceConfig config) => AnimeRepositoryMeaning(
  buildAnimeRepository(config: config).sources
      .map((dynamic source) => source.id as String)
      .toList(growable: false),
);
