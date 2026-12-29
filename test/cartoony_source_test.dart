import 'dart:convert';
import 'dart:typed_data';

import 'package:anilord/core/sources/anime_repository.dart';
import 'package:anilord/core/sources/anime_source.dart';
import 'package:anilord/core/sources/failures/anime_failure.dart';
import 'package:anilord/core/sources/models/anime_details.dart';
import 'package:anilord/core/sources/models/anime_filters.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/sources/models/latest_episode.dart';
import 'package:anilord/core/sources/models/paged_result.dart';
import 'package:anilord/core/sources/models/video_stream.dart';
import 'package:anilord/core/sources/sources/cartoony_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Serves saved or synthetic bodies by URL path, with no network.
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
    final Object? body = routes[path] ?? routes[options.uri.toString()];
    if (body == null) return ResponseBody.fromString('', 404);
    final String text = body is String ? body : jsonEncode(body);
    return ResponseBody.fromString(
      text,
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[
          path.endsWith('.m3u8')
              ? 'application/vnd.apple.mpegurl'
              : Headers.jsonContentType,
        ],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _tgShow() => <String, Object?>{
  'id': 1,
  'title': 'سبيستونيات',
  'description': '<p>وصف العمل</p>',
  'description_technical':
      'نوع المسلسل: مغامرات، أكشن\n'
      'إنتاج شركة: استوديو تجريبي\n'
      'سنة الإنتاج والعرض: 2024\n'
      'مدة الحلقة: 30 دقيقة تقريباً\n'
      'عدد الحلقات: 26\n'
      'الجودة: 1080p\n'
      'الدبلجة للغة العربية: مدبلج',
  'poster_cover': 'tg-cover.jpg',
  'poster_banner': 'tg-banner.jpg',
  'category': 'مسلسل مدبلج',
  'release_year': '2024',
  'episodes_count_real': 26,
  'quality': '1080p',
  'views': 500,
  'rating': 4.5,
  'created_at': '2025-01-01T00:00:00Z',
};

Map<String, Object?> _tgSecondShow() => <String, Object?>{
  'id': 2,
  'title': 'سبيستونيات 2',
  'description_technical':
      'نوع المسلسل: أكشن\n'
      'إنتاج شركة: استوديو آخر\n'
      'مدة الحلقة: 20 دقيقة\n'
      'عدد الحلقات: 12\n'
      'الجودة: 720p',
  'poster_cover': 'tg2.jpg',
  'category': 'مسلسل',
  'release_year': '2025',
  'episodes_count_real': 12,
  'views': 900,
  'rating': 3.5,
  'created_at': '2025-03-01T00:00:00Z',
};

Map<String, Object?> _tgOtherShow() => <String, Object?>{
  'id': 3,
  'title': 'عمل آخر تماماً',
  'description_technical': 'نوع المسلسل: كوميديا\nعدد الحلقات: 5',
  'poster_cover': 'tg3.jpg',
  'category': 'فيلم',
  'views': 50,
  'rating': 4,
  'created_at': '2024-06-01T00:00:00Z',
};

Map<String, Object?> _spShow() => <String, Object?>{
  'id': 5,
  'name': 'أعمال سبيس تون',
  'pref': 'وصف مختصر',
  'cover_full_path': 'sp-cover.jpg',
  'trailer_cover_full_path': 'sp-banner.jpg',
  'tags': 'أكشن، مغامرات، أطفال',
  'planet_name': 'سبيس تون',
  'ep_count': 30,
  'is_movie': 0,
  'is_completed': 1,
  'rating': 4,
  'views': 800,
  'ep_duration': 1200,
  'created_at': '2025-02-01T00:00:00Z',
};

Map<String, Object?> _routes() => <String, Object?>{
  '/api/tvshows': <Object?>[_tgShow(), _tgSecondShow(), _tgOtherShow()],
  '/api/sp/tvshows': <Object?>[_spShow()],
  '/api/v2/shows/tg/1': <String, Object?>{
    'show': _tgShow(),
    'episodes': <Object?>[
      <String, Object?>{
        'id': 102,
        'title': 'الحلقة الثانية',
        'order_id': 2,
        'duration': 1500,
        'thumbnail': 'ep2.jpg',
        'created_at': '2025-01-08T00:00:00Z',
      },
      <String, Object?>{
        'id': 101,
        'title': 'الحلقة الأولى',
        'order_id': 1,
        'duration': 1400,
        'thumbnail': 'ep1.jpg',
        'created_at': '2025-01-01T00:00:00Z',
      },
    ],
    'related': <Object?>[
      <String, Object?>{
        'id': 5,
        's': 'sp',
        'name': 'أعمال سبيس تون',
        'img': 'sp-rel.jpg',
      },
    ],
  },
  '/api/v2/shows/sp/5': <String, Object?>{
    'show': _spShow(),
    'episodes': <Object?>[
      <String, Object?>{
        'id': 9002,
        'slug': 'sp-ep-2',
        'number': 2,
        'pref': 'الحلقة ٢',
        'season': 'الموسم الأول',
        'cover_full_path': 'sp-ep2.jpg',
        'duration': 1300,
        'order_id': 2,
      },
      <String, Object?>{
        'id': 9001,
        'slug': 'sp-ep-1',
        'number': 1,
        'pref': 'الحلقة ١',
        'season': 'الموسم الأول',
        'cover_full_path': 'sp-ep1.jpg',
        'duration': 1250,
        'order_id': 1,
      },
    ],
    'related': <Object?>[
      <String, Object?>{'id': 1, 's': 'tg', 'name': 'سبيستونيات', 'img': 'tg-rel.jpg'},
    ],
  },
  '/api/episode': <String, Object?>{
    'streamUrl': 'https://cdn.fixture.test/tg/master.m3u8',
    'next_epid': 102,
    'prev_epid': null,
    'hls_supported': true,
  },
  '/api/sp/episode/link': <String, Object?>{
    'success': true,
    'link': 'https://cdn.fixture.test/sp/master.m3u8',
  },
  '/tg/master.m3u8':
      '#EXTM3U\n'
      '#EXT-X-STREAM-INF:BANDWIDTH=2000000,RESOLUTION=1280x720\n'
      '720/index.m3u8\n'
      '#EXT-X-STREAM-INF:BANDWIDTH=5000000,RESOLUTION=1920x1080\n'
      '1080/index.m3u8\n',
  '/sp/master.m3u8':
      '#EXTM3U\n'
      '#EXT-X-STREAM-INF:BANDWIDTH=900000,RESOLUTION=854x480\n'
      '480/index.m3u8\n',
};

CartoonySource _source(Map<String, Object?> routes) {
  final Dio dio = Dio();
  dio.httpClientAdapter = _FixtureAdapter(routes);
  return CartoonySource(dio);
}

class _CatalogueFake implements AnimeSource {
  @override
  String get id => 'catalogue';

  AnimeSummary get _summary => const AnimeSummary(
    ref: AnimeRef(sourceId: 'catalogue', key: 'a1'),
    title: 'عمل أنمي',
    coverUrl: '',
  );

  @override
  FilterCapabilities get filterCapabilities => const FilterCapabilities();

  @override
  bool isRealCover(String? url) => url != null && url.isNotEmpty;

  @override
  Future<PagedResult<LatestEpisode>> getLatestEpisodes(int page) async =>
      PagedResult<LatestEpisode>(
        items: <LatestEpisode>[
          LatestEpisode(
            animeRef: _summary.ref,
            animeTitle: 'عمل أنمي',
            episodeRef: const EpisodeRef(
              sourceId: 'catalogue',
              animeKey: 'a1',
              key: 'e1',
            ),
            episodeNumber: 1,
            coverUrl: 'https://img.test/ep.jpg',
            releasedAt: DateTime(2026, 12, 20),
          ),
        ],
        hasNextPage: false,
      );

  @override
  Future<PagedResult<AnimeSummary>> getFeatured(int page) async =>
      PagedResult<AnimeSummary>(
        items: <AnimeSummary>[_summary],
        hasNextPage: false,
      );

  @override
  Future<PagedResult<AnimeSummary>> search(
    String query,
    AnimeFilters filters,
    int page,
  ) async => PagedResult<AnimeSummary>(
    items: <AnimeSummary>[_summary],
    hasNextPage: false,
  );

  @override
  Future<AnimeDetails> getDetails(AnimeRef ref) async =>
      AnimeDetails(summary: _summary);

  @override
  Future<List<Episode>> getEpisodes(AnimeRef ref) async => <Episode>[
    const Episode(
      ref: EpisodeRef(sourceId: 'catalogue', animeKey: 'a1', key: 'e1'),
      number: 1,
    ),
  ];

  @override
  Future<List<VideoServer>> getServers(EpisodeRef ref) async => <VideoServer>[
    const VideoServer(
      streams: <VideoStream>[
        VideoStream(
          url: 'https://media.test/v.mp4',
          quality: '720p',
          format: VideoFormat.mp4,
        ),
      ],
    ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Cartoony catalogue mapping', () {
    test('featured merges both sections, ranks by views and maps metadata', () async {
      final CartoonySource source = _source(_routes());
      final PagedResult<AnimeSummary> page = await source.getFeatured(0);
      expect(
        page.items.map((AnimeSummary item) => item.ref.key).toList(),
        <String>['tg:2', 'sp:5', 'tg:1', 'tg:3'],
      );
      final AnimeSummary tg = page.items.firstWhere(
        (AnimeSummary item) => item.ref.key == 'tg:1',
      );
      expect(tg.ref.sourceId, 'cartoony');
      expect(tg.title, 'سبيستونيات');
      expect(tg.rating, 9);
      expect(tg.year, 2024);
      expect(tg.totalEpisodes, 26);
      expect(tg.genres, containsAll(<String>['مغامرات', 'أكشن']));
      expect(tg.dubbed, isTrue);
      expect(tg.coverUrl, 'https://cartoony.net/assets/img/posters/tg-cover.jpg');
      expect(tg.bannerUrl, 'https://cartoony.net/assets/img/posters/tg-banner.jpg');

      final AnimeSummary sp = page.items.firstWhere(
        (AnimeSummary item) => item.ref.key == 'sp:5',
      );
      expect(sp.title, 'أعمال سبيس تون');
      expect(sp.rating, 8);
      expect(sp.totalEpisodes, 30);
      expect(sp.genres, contains('سبيس تون'));
      expect(sp.type.name, 'tv');
      expect(sp.coverUrl, 'https://cartoony.net/assets/img/posters/sp-cover.jpg');
    });

    test('newest-episodes feed stays empty for this catalogue', () async {
      final CartoonySource source = _source(_routes());
      final PagedResult<LatestEpisode> page = await source.getLatestEpisodes(0);
      expect(page.items, isEmpty);
      expect(page.hasNextPage, isFalse);
    });

    test('search is ranked with exact title first and matches Arabic text', () async {
      final CartoonySource source = _source(_routes());
      final PagedResult<AnimeSummary> page = await source.search(
        'سبيستونيات',
        const AnimeFilters(),
        0,
      );
      expect(
        page.items.map((AnimeSummary item) => item.ref.key).toList(),
        <String>['tg:1', 'tg:2'],
      );

      final PagedResult<AnimeSummary> sp = await source.search(
        'سبيس تون',
        const AnimeFilters(),
        0,
      );
      expect(sp.items.first.ref.key, 'sp:5');
    });

    test('details, episodes and related map every field', () async {
      final CartoonySource source = _source(_routes());
      final PagedResult<AnimeSummary> featured = await source.getFeatured(0);
      final AnimeRef tgRef = featured.items
          .firstWhere((AnimeSummary item) => item.ref.key == 'tg:1')
          .ref;

      final AnimeDetails details = await source.getDetails(tgRef);
      expect(details.synopsis, 'وصف العمل');
      expect(details.studio, 'استوديو تجريبي');
      expect(details.episodeDuration, const Duration(minutes: 30));
      expect(details.totalEpisodes, 26);
      expect(details.related.map((AnimeSummary item) => item.ref.key), <String>[
        'sp:5',
      ]);

      final List<Episode> episodes = await source.getEpisodes(tgRef);
      expect(episodes, hasLength(2));
      expect(episodes.map((Episode e) => e.number).toList(), <int>[1, 2]);
      expect(episodes.first.ref.sourceId, 'cartoony');
      expect(episodes.first.ref.animeKey, 'tg:1');
      expect(episodes.first.ref.key, '101');
      expect(episodes.first.title, 'الحلقة الأولى');
      expect(episodes.first.duration, const Duration(seconds: 1400));
      expect(
        episodes.first.thumbnailUrl,
        'https://cartoony.net/assets/img/thumbnails/ep1.jpg',
      );

      final AnimeRef spRef = featured.items
          .firstWhere((AnimeSummary item) => item.ref.key == 'sp:5')
          .ref;
      final List<Episode> spEpisodes = await source.getEpisodes(spRef);
      expect(spEpisodes.map((Episode e) => e.ref.key).toList(), <String>[
        'sp-ep-1',
        'sp-ep-2',
      ]);
      expect(spEpisodes.first.number, 1);
      expect(spEpisodes.first.title, contains('الحلقة ١'));
      expect(spEpisodes.first.duration, const Duration(seconds: 1250));
    });

    test('TG servers expand the HLS ladder with the required headers', () async {
      final CartoonySource source = _source(_routes());
      final AnimeRef ref = (await source.getFeatured(0)).items
          .firstWhere((AnimeSummary item) => item.ref.key == 'tg:1')
          .ref;
      final Episode episode = (await source.getEpisodes(ref)).first;
      final List<VideoServer> servers = await source.getServers(episode.ref);
      expect(servers, hasLength(2));
      expect(
        servers.map((VideoServer s) => s.streams.first.quality).toList(),
        <String>['1080p', '720p'],
      );
      final VideoStream first = servers.first.streams.first;
      expect(first.format, VideoFormat.hls);
      expect(first.url, 'https://cdn.fixture.test/tg/1080/index.m3u8');
      expect(first.headers['X-Cartoony-Client'], 'web-frontend-v1');
      expect(first.headers['Referer'], 'https://cartoony.net/');
    });

    test('SP servers resolve through the link endpoint', () async {
      final CartoonySource source = _source(_routes());
      final AnimeRef ref = (await source.getFeatured(0)).items
          .firstWhere((AnimeSummary item) => item.ref.key == 'sp:5')
          .ref;
      final Episode episode = (await source.getEpisodes(ref)).first;
      final List<VideoServer> servers = await source.getServers(episode.ref);
      expect(servers, hasLength(1));
      final VideoStream first = servers.first.streams.first;
      expect(first.format, VideoFormat.hls);
      expect(first.quality, '480p');
      expect(first.url, 'https://cdn.fixture.test/sp/480/index.m3u8');
      expect(first.headers['X-Cartoony-Client'], 'web-frontend-v1');
    });

    test('one failing section never hides the other', () async {
      final Map<String, Object?> routes = _routes()..remove('/api/sp/tvshows');
      final CartoonySource source = _source(routes);
      final PagedResult<AnimeSummary> page = await source.getFeatured(0);
      expect(
        page.items.map((AnimeSummary item) => item.ref.key),
        containsAll(<String>['tg:1', 'tg:2', 'tg:3']),
      );
      expect(
        page.items.where((AnimeSummary item) => item.ref.key.startsWith('sp:')),
        isEmpty,
      );
    });
  });

  group('Cartoony stays out of latest and never breaks the other catalogue', () {
    test('latest feed uses only the anime catalogue while featured has both', () async {
      final AnimeRepository repository = AnimeRepository(
        sources: <AnimeSource>[_CatalogueFake(), _source(_routes())],
        timeout: const Duration(milliseconds: 300),
      );
      final PagedResult<LatestEpisode> latest = await repository.latestEpisodes(
        forceRefresh: true,
      );
      expect(
        latest.items.map((LatestEpisode item) => item.animeRef.sourceId),
        everyElement('catalogue'),
      );
      expect(latest.items, hasLength(1));

      final PagedResult<AnimeSummary> featured = await repository.featured();
      expect(
        featured.items.map((AnimeSummary item) => item.ref.sourceId).toSet(),
        <String>{'catalogue', 'cartoony'},
      );
    });

    test('a failing new catalogue does not fail featured or search of the other', () async {
      final AnimeRepository repository = AnimeRepository(
        sources: <AnimeSource>[
          _CatalogueFake(),
          _source(<String, Object?>{}),
        ],
        timeout: const Duration(milliseconds: 200),
      );
      final PagedResult<AnimeSummary> featured = await repository.featured();
      expect(
        featured.items.map((AnimeSummary item) => item.ref.sourceId),
        contains('catalogue'),
      );

      final List<PagedResult<AnimeSummary>> batches = await repository
          .searchBatches('أنمي', const AnimeFilters())
          .toList();
      expect(
        batches.last.items.map((AnimeSummary item) => item.ref.sourceId),
        contains('catalogue'),
      );
    });
  });

  test('unknown episode key never throws a non-failure type', () async {
    final CartoonySource source = _source(_routes());
    await expectLater(
      source.getServers(
        const EpisodeRef(sourceId: 'cartoony', animeKey: 'bad', key: 'x'),
      ),
      throwsA(isA<AnimeFailure>()),
    );
  });
}
