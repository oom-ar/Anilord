import 'dart:convert';
import 'dart:typed_data';

import 'package:anilord/core/sources/models/anime_filters.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/sources/models/latest_episode.dart';
import 'package:anilord/core/sources/models/paged_result.dart';
import 'package:anilord/core/sources/models/video_stream.dart';
import 'package:anilord/core/sources/sources/arabic_toons_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Serves saved pages by path and query, with no network.
class _FixtureAdapter implements HttpClientAdapter {
  _FixtureAdapter(this.routes);

  final Map<String, String> routes;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final String key = options.uri.hasQuery
        ? '${options.uri.path}?${options.uri.query}'
        : options.uri.path;
    final String? body = routes[key] ?? routes[options.uri.path];
    if (body == null) return ResponseBody.fromString('', 404);
    return ResponseBody.fromString(
      body,
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>['text/html; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const String _ua = 'TestAgent/1.0';
const String _base = 'https://toons.test';

ArabicToonsSource _source(
  Map<String, String> routes,
  _FixtureAdapter adapter,
) {
  final Dio dio = Dio(BaseOptions(baseUrl: _base));
  dio.httpClientAdapter = adapter;
  return ArabicToonsSource(
    dio,
    baseUrl: _base,
    headers: const <String, String>{'User-Agent': _ua},
  );
}

String _seriesPage({String extraEpisodes = ''}) => '''
<html><head>
<meta property="og:title" content="فارس وفادي الموسم 1 - الحلقة 1 مدبلجة">
<meta property="og:image" content="$_base/images/anime/cat_1740913487.jpg">
<title>فارس وفادي الموسم 1 - الحلقة 1 مدبلجة</title>
</head><body>
<div class="series-poster"><img src="$_base/images/anime/cat_1740913487.jpg" alt="فارس وفادي الموسم 1"></div>
<h1 class="series-title">فارس وفادي الموسم 1</h1>
<span id="score" style="color:#000">3.58</span>
<div class="description-text collapsed" id="descriptionText">
  لأخوان فارس وفادي ينقلانكم إلى عالم مليء بالفكاهة والمرح.
</div>
<h2 class="episodes-title">جميع الحلقات</h2>
<span class="episodes-count">2 حلقة</span>
<div class="episodes-grid">
<a href="fares-wa-fady-s1-1740913487-46770.html#sets" title="فارس وفادي الموسم 1 1">
  <div class="episode-item current" data-episode-id="46770" data-series-id="1740913487">
    <div class="episode-thumbnail"><img src="$_base/images/anime/mqdefault_46770.jpg" alt="1"><div class="episode-number">1</div></div>
    <div class="cinema-info"><div class="cinema-title"> الحلقة 1</div></div>
  </div>
</a>
<a href="fares-wa-fady-s1-1740913487-46771.html#sets" title="فارس وفادي الموسم 1 2">
  <div class="episode-item " data-episode-id="46771" data-series-id="1740913487">
    <div class="episode-thumbnail"><img src="$_base/images/anime/mqdefault_46771.jpg" alt="2"><div class="episode-number">2</div></div>
    <div class="cinema-info"><div class="cinema-title"> الحلقة 2</div></div>
  </div>
</a>
$extraEpisodes
</div>
</body></html>
''';

String _episodePage(String url) => '''
<html><body>
<script>
const videoSrc = "$url" + "&_=" + Date.now();
</script>
</body></html>
''';

String _moviePage() => '''
<html><head><meta property="og:title" content="ذئب الجبل الأبيض مدبلج كامل - مشاهدة وتحميل"></head><body>
<div class="series-poster"><img src="$_base/images/anime/film_38055.jpg" alt="ذئب الجبل الأبيض"></div>
<h1 class="series-title">ذئب الجبل الأبيض</h1>
<span id="score" style="...">4.09</span>
<div class="description-text collapsed" id="descriptionText">تدور أحداث القصة عن الذئب بني.</div>
<script>const videoSrc = "https://stream.test/film.mp4?tkn=1&tms=2";</script>
</body></html>
''';

const String _home = '''
<div class="swiper episodeSwiper"><div class="swiper-wrapper">
<div class="swiper-slide">
  <a href="fares-wa-fady-s1-1740913487-46772.html#sets" title="فارس وفادي الموسم 1">
    <div class="episode-card"><div class="episode-img-container">
      <img src="$_base/images/anime/mqdefault_46772.jpg" alt="فارس وفادي" class="episode-img">
    </div><div class="episode-info"><div class="episode-title">فارس وفادي الموسم 1</div>
      <div class="episode-meta">الحلقة 3</div>
    </div></div>
  </a>
</div>
<div class="swiper-slide">
  <a href="sponge-bob-11-1740913514-47702.html#sets" title="سبونج بوب الموسم 11">
    <div class="episode-card"><div class="episode-img-container">
      <img src="$_base/images/anime/mqdefault_47702.jpg" alt="سبونج بوب" class="episode-img">
    </div><div class="episode-info"><div class="episode-title">سبونج بوب الموسم 11</div>
      <div class="episode-meta">الحلقة 26</div>
    </div></div>
  </a>
</div>
</div></div>
<h2 class="section-header">مسلسلات جديدة</h2>
''';

const String _searchJson = '''
{"query":"فارس","total":3,"results":{
 "series":[
  {"id":"1740913491","title":"فارس وفادي الموسم 4","subtitle":"fares wa fady s4","image":"images/anime/cat_1740913491.jpg","type":"series","order":"1740913491"},
  {"id":"1740913487","title":"فارس وفادي الموسم 1","subtitle":"fares wa fady s1","image":"images/anime/cat_1740913487.jpg","type":"series","order":"1740913487"}
 ],
 "movies":[
  {"id":"80","title":"فيلم فارس","subtitle":"faris","image":"images/anime/film_80.jpg","type":"movie","order":"24387"}
 ],
 "books":[],"wallpapers":[]},
 "counts":{"movies":1,"series":2}}
''';

void main() {
  group('Arabic Toons adapter', () {
    test('latest feed maps titles, numbers, covers and handles', () async {
      final _FixtureAdapter adapter = _FixtureAdapter(<String, String>{
        '/index.php': _home,
      });
      final ArabicToonsSource source = _source(const <String, String>{}, adapter);
      final PagedResult<LatestEpisode> first = await source.getLatestEpisodes(0);
      expect(first.hasNextPage, isFalse);
      expect(first.items, hasLength(2));
      final LatestEpisode item = first.items.first;
      expect(item.animeTitle, 'فارس وفادي الموسم 1');
      expect(item.episodeNumber, 3);
      expect(item.coverUrl, '$_base/images/anime/mqdefault_46772.jpg');
      expect(item.animeRef.sourceId, 'arabic-toons');
      expect(item.animeRef.key, '1740913487');
      expect(item.animeRef.path, 'x-1740913487-anime-streaming.html');
      expect(item.episodeRef.key, 'x-1740913487-46772.html');
      expect(item.isMovie, isFalse);
      expect(item.releasedAt, isNull);
      expect((await source.getLatestEpisodes(1)).items, isEmpty);
    });

    test('series details carry story, rating, seasons and total episodes', () async {
      final _FixtureAdapter adapter = _FixtureAdapter(<String, String>{
        '/x-1740913487-anime-streaming.html': _seriesPage(),
        '/cartoon.php': '',
        '/movies.php': '',
        '/search_results.php?q=${Uri.encodeQueryComponent('فارس وفادي')}&ajax=1':
            _searchJson,
      });
      final ArabicToonsSource source = _source(const <String, String>{}, adapter);
      final details = await source.getDetails(
        const AnimeRef(
          sourceId: 'arabic-toons',
          key: '1740913487',
          path: 'x-1740913487-anime-streaming.html',
        ),
      );
      expect(details.summary.title, 'فارس وفادي الموسم 1');
      expect(details.summary.coverUrl, '$_base/images/anime/cat_1740913487.jpg');
      expect(details.summary.type, AnimeType.tv);
      expect(details.summary.rating, 7.0);
      expect(details.summary.totalEpisodes, 2);
      expect(details.synopsis, contains('فارس وفادي'));
      expect(details.season, 'الموسم 1');
      // Other seasons come from search and are ordered by season number.
      expect(details.related.map((e) => e.title).toList(), <String>[
        'فارس وفادي الموسم 4',
      ]);
    });

    test('episodes come from the episode grid with real numbers', () async {
      final _FixtureAdapter adapter = _FixtureAdapter(<String, String>{
        '/x-1740913487-anime-streaming.html': _seriesPage(),
      });
      final ArabicToonsSource source = _source(const <String, String>{}, adapter);
      final List<Episode> episodes = await source.getEpisodes(
        const AnimeRef(
          sourceId: 'arabic-toons',
          key: '1740913487',
          path: 'x-1740913487-anime-streaming.html',
        ),
      );
      expect(episodes.map((e) => e.number).toList(), <int>[1, 2]);
      expect(episodes.first.title, 'الحلقة 1');
      expect(episodes.first.ref.key, 'x-1740913487-46770.html');
      expect(
        episodes.first.thumbnailUrl,
        '$_base/images/anime/mqdefault_46770.jpg',
      );
    });

    test('servers parse the signed MP4 link and reuse the page user agent', () async {
      const String stream = 'https://stream.test/video/fares.mp4?tkn=1&tms=2';
      final _FixtureAdapter adapter = _FixtureAdapter(<String, String>{
        '/x-1740913487-46771.html': _episodePage(stream),
      });
      final ArabicToonsSource source = _source(const <String, String>{}, adapter);
      final List<VideoServer> servers = await source.getServers(
        const EpisodeRef(
          sourceId: 'arabic-toons',
          animeKey: '1740913487',
          animePath: 'x-1740913487-anime-streaming.html',
          key: 'x-1740913487-46771.html',
        ),
      );
      expect(servers, hasLength(1));
      final VideoStream best = servers.single.best!;
      expect(best.url, stream);
      expect(best.quality, 'auto');
      expect(best.format, VideoFormat.mp4);
      expect(best.headers['User-Agent'], _ua);
      final RequestOptions pageRequest = adapter.requests.single;
      expect(pageRequest.headers['User-Agent'], _ua);
    });

    test('movie details, episode and stream work without an episode grid', () async {
      const String stream = 'https://stream.test/film.mp4?tkn=1&tms=2';
      final _FixtureAdapter adapter = _FixtureAdapter(<String, String>{
        '/x-38055-movies-streaming.html': _moviePage(),
      });
      final ArabicToonsSource source = _source(const <String, String>{}, adapter);
      const AnimeRef ref = AnimeRef(
        sourceId: 'arabic-toons',
        key: '38055',
        path: 'x-38055-movies-streaming.html',
      );
      final details = await source.getDetails(ref);
      expect(details.summary.title, 'ذئب الجبل الأبيض');
      expect(details.summary.type, AnimeType.movie);
      expect(details.totalEpisodes, 1);
      expect(details.related, isEmpty);
      final List<Episode> episodes = await source.getEpisodes(ref);
      expect(episodes, hasLength(1));
      expect(episodes.single.ref.key, 'x-38055-movies-streaming.html');
      final servers = await source.getServers(episodes.single.ref);
      expect(servers.single.best!.url, stream);
    });

    test('search returns series and movies with clean covers and paths', () async {
      final _FixtureAdapter adapter = _FixtureAdapter(<String, String>{
        '/search_results.php?q=${Uri.encodeQueryComponent('فارس')}&ajax=1':
            _searchJson,
      });
      final ArabicToonsSource source = _source(const <String, String>{}, adapter);
      final result = await source.search(
        'فارس',
        const AnimeFilters(),
        0,
      );
      expect(result.hasNextPage, isFalse);
      expect(result.items.map((e) => e.title), contains('فيلم فارس'));
      expect(result.items.map((e) => e.title), contains('فارس وفادي الموسم 1'));
      final movie = result.items.firstWhere((e) => e.type == AnimeType.movie);
      expect(movie.ref.path, 'x-80-movies-streaming.html');
      expect(movie.coverUrl, '$_base/images/anime/film_80.jpg');
      final series = result.items.firstWhere(
        (e) => e.title == 'فارس وفادي الموسم 1',
      );
      expect(series.ref.path, 'x-1740913487-anime-streaming.html');
    });

    test('featured merges series and movie pages with paging', () async {
      String card(String href, String title, String image) => '''
<a href="$href" title="$title">
  <div class="series-item-swiper">
    <div class="series-img-container-swiper"><img src="$_base/images/anime/$image" alt="$title" class="series-img-swiper"></div>
  </div>
</a>''';
      final _FixtureAdapter adapter = _FixtureAdapter(<String, String>{
        '/cartoon.php?next=1':
            '${card('fares-wa-fady-s1-1740913487-anime-streaming.html', 'فارس وفادي الموسم 1', 'cat_1.jpg')}'
            '<a href="cartoon.php?next=2">2</a><a href="cartoon.php?next=55">55</a>',
        '/movies.php?next=1':
            card('King-Fang-38055-movies-streaming.html', 'ذئب الجبل الأبيض', 'film_1.jpg'),
      });
      final ArabicToonsSource source = _source(const <String, String>{}, adapter);
      final first = await source.getFeatured(0);
      expect(first.hasNextPage, isTrue);
      expect(first.items, hasLength(2));
      expect(first.items.map((e) => e.type), containsAll(<AnimeType>[AnimeType.tv, AnimeType.movie]));
      expect(first.items.first.coverUrl, '$_base/images/anime/cat_1.jpg');
      // Every item has its own opaque ref and a clean path.
      expect(first.items.first.ref.path, 'x-1740913487-anime-streaming.html');
      expect(first.items.last.ref.path, 'x-38055-movies-streaming.html');
    });

    test('search JSON decoding ignores unknown shapes safely', () async {
      final _FixtureAdapter adapter = _FixtureAdapter(<String, String>{
        '/search_results.php?q=x&ajax=1': jsonEncode(<String, Object?>{
          'results': <String, Object?>{
            'series': <Object?>[
              <String, Object?>{'id': '5', 'title': 'عمل', 'image': 'cat_5.jpg'},
              'garbage',
            ],
          },
        }),
      });
      final ArabicToonsSource source = _source(const <String, String>{}, adapter);
      final result = await source.search('x', const AnimeFilters(), 0);
      expect(result.items, hasLength(1));
      expect(result.items.single.coverUrl, '$_base/images/anime/cat_5.jpg');
    });
  });
}
