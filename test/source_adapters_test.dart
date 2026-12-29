import 'dart:convert';
import 'dart:typed_data';

import 'package:anilord/core/sources/extractors/video_extractors.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/latest_episode.dart';
import 'package:anilord/core/sources/sources/catalogue_source.dart';
import 'package:anilord/core/sources/support/search_index.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Serves saved JSON bodies by URL path, with no network.
class _FixtureAdapter implements HttpClientAdapter {
  _FixtureAdapter(this.routes);

  final Map<String, Object?> routes;
  final List<String> requested = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requested.add(options.uri.toString());
    final String path = options.uri.path;
    final Object? body =
        routes[path] ?? routes['${options.uri.path}?${options.uri.query}'];
    if (body == null) {
      return ResponseBody.fromString('', 404);
    }
    final String text = body is String ? body : jsonEncode(body);
    return ResponseBody.fromString(
      text,
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

CatalogueSource _catalogueSource() {
  final Dio dio = Dio(BaseOptions(baseUrl: 'https://fixture.test'));
  dio.httpClientAdapter = _FixtureAdapter(<String, Object?>{});
  final FirestoreClient firestore = FirestoreClient(dio);
  final SearchIndexClient index = SearchIndexClient(dio, firestore);
  return CatalogueSource(index, firestore, VideoExtraction(dio));
}


void main() {
  group('Catalogue adapter parsing', () {
    final CatalogueSource source = _catalogueSource();

    test('latest maps rating, genres, cover fallback, real episode number and date', () {
      final LatestEpisode item = source.parseLatestForTest(<String, dynamic>{
        'anime_id': 'anime-1',
        'name': 'عنوان',
        'episode_id': '998877',
        'episode_name': 'الحلقة ١٢',
        'poster': <String, dynamic>{'large': 'https://img.test/p.jpg'},
        'tags': <String>['أكشن', 'مغامرة'],
        'type': 'TV',
        'rating': <String, dynamic>{'rate': 8.2},
        'date': <String, dynamic>{
          'seconds': <String, dynamic>{'value': '1700000000'},
        },
      });
      expect(item.episodeNumber, 12);
      expect(item.rating, 8);
      expect(item.genres, <String>['أكشن', 'مغامرة']);
      expect(item.coverUrl, 'https://img.test/p.jpg');
      expect(item.releasedAt, isNotNull);
      expect(item.releasedAt!.year, 2023);
      expect(item.isMovie, isFalse);
    });

    test(
      'timestamp accepts seconds, milliseconds, strings and nested maps',
      () {
        final DateTime? seconds = CatalogueSource.parseTimestampForTest(
          1700000000,
        );
        final DateTime? millis = CatalogueSource.parseTimestampForTest(
          1700000000000,
        );
        final DateTime? iso = CatalogueSource.parseTimestampForTest(
          '2024-02-03T10:00:00Z',
        );
        final DateTime? nested = CatalogueSource.parseTimestampForTest(
          <String, dynamic>{'_seconds': 1700000000},
        );
        expect(seconds, millis);
        expect(nested, seconds);
        expect(iso!.year, 2024);
        expect(CatalogueSource.parseTimestampForTest(null), isNull);
        expect(CatalogueSource.parseTimestampForTest('not a date'), isNull);
      },
    );

    test(
      'summary detects movie, upcoming, canonical path and rating scale',
      () {
        final AnimeSummary movie = source.parseSummaryForTest(<String, dynamic>{
          'objectID': 'm1',
          'name': 'فيلم تجريبي',
          'doc_ref': '/anime_list/m1/',
          'details': <String, dynamic>{'type': 'Movie', 'state': 'قريباً'},
          'rating': 7.5,
        });
        expect(movie.type, AnimeType.movie);
        expect(movie.status, AnimeStatus.upcoming);
        expect(movie.ref.path, 'anime_list/m1');
        expect(movie.rating, 7.5);

        final AnimeSummary high = source.parseSummaryForTest(<String, dynamic>{
          'anime_id': 's1',
          'name': 'مسلسل',
          'rating': <String, dynamic>{'rate': 85},
        });
        expect(high.rating, 8.5);
      },
    );
  });
}
