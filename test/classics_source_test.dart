import 'dart:async';
import 'dart:typed_data';

import 'package:anilord/core/sources/anime_repository.dart';
import 'package:anilord/core/sources/anime_source.dart';
import 'package:anilord/core/sources/models/anime_details.dart';
import 'package:anilord/core/sources/models/anime_filters.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/sources/models/latest_episode.dart';
import 'package:anilord/core/sources/models/paged_result.dart';
import 'package:anilord/core/sources/models/video_stream.dart';
import 'package:anilord/core/sources/sources/classics_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _HtmlAdapter implements HttpClientAdapter {
  _HtmlAdapter(this.routes);

  final Map<String, String> routes;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final String? body = routes[options.uri.path];
    if (body == null) return ResponseBody.fromString('', 404);
    return ResponseBody.fromString(
      body,
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>['text/html'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _CatalogueFake implements AnimeSource {
  @override
  String get id => 'catalogue';

  @override
  FilterCapabilities get filterCapabilities => const FilterCapabilities.none();

  @override
  bool isRealCover(String? url) => url != null && url.isNotEmpty;

  @override
  Future<PagedResult<LatestEpisode>> getLatestEpisodes(int page) async =>
      PagedResult<LatestEpisode>(
        items: <LatestEpisode>[
          LatestEpisode(
            animeRef: const AnimeRef(sourceId: 'catalogue', key: 'a1'),
            animeTitle: 'أنمي',
            episodeRef: const EpisodeRef(
              sourceId: 'catalogue',
              animeKey: 'a1',
              key: 'e1',
            ),
            episodeNumber: 1,
            coverUrl: 'https://img.test/c.jpg',
            releasedAt: DateTime(2026, 12, 20),
          ),
        ],
        hasNextPage: false,
      );

  @override
  Future<PagedResult<AnimeSummary>> getFeatured(int page) async =>
      const PagedResult<AnimeSummary>(
        items: <AnimeSummary>[
          AnimeSummary(
            ref: AnimeRef(sourceId: 'catalogue', key: 'a1'),
            title: 'أنمي',
            coverUrl: 'https://img.test/p.jpg',
          ),
        ],
        hasNextPage: false,
      );

  @override
  Future<PagedResult<AnimeSummary>> search(
    String query,
    AnimeFilters filters,
    int page,
  ) async => const PagedResult<AnimeSummary>.empty();

  @override
  Future<AnimeDetails> getDetails(AnimeRef ref) async =>
      AnimeDetails(summary: (await getFeatured(0)).items.first);

  @override
  Future<List<Episode>> getEpisodes(AnimeRef ref) async => const <Episode>[];

  @override
  Future<List<VideoServer>> getServers(EpisodeRef ref) async =>
      const <VideoServer>[];
}

const Map<String, String> _routes = <String, String>{
  '/serie/series/': '''
<html><body>
<a class="scard" href="/serie/disney/">
  <span class="art"><picture><img src="/art/series/disney-320.jpg"></picture></span>
  <span><b>Disney</b><i>1 cartoon · 1 hour</i><p>Disney shorts.</p></span>
</a>
<a class="scard" href="/serie/tom-and-jerry/">
  <span class="art"><picture><img src="/art/series/tom-and-jerry-320.jpg"></picture></span>
  <span><b>Tom and Jerry</b><i>3 cartoons · 15 min</i><p>Tom and Jerry shorts.</p></span>
</a>
</body></html>
''',
  '/serie/tom-and-jerry/': '''
<html><body>
<div class="phead"><img src="/art/series/tom-and-jerry-320.jpg">
<h1>Tom and Jerry</h1>
<p class="counts">3 cartoons · 15 min</p>
<p class="about">Tom invites Toots to an elegant dinner.</p>
<details><summary>Read more</summary><p>Jerry gets revenge on Tom.</p></details>
</div>
<a class="c" href="/cartoon/the-mouse-comes-to-dinner/">
  <picture><img src="/art/ep/tom-and-jerry-the-mouse-comes-to-dinner-320.jpg"></picture>
  <span class="d">7:28</span><b>The <span class="nb">Mouse</span> Comes to Dinner</b>
</a>
<a class="c" href="/cartoon/the-bodyguard/">
  <picture><img src="/art/ep/tom-and-jerry-the-bodyguard-320.jpg"></picture>
  <span class="d">6:48</span><b>The Bodyguard</b>
</a>
<nav class="pager"><a href="/serie/tom-and-jerry/page/2/" rel="next">Next</a></nav>
</body></html>
''',
  '/serie/tom-and-jerry/page/2/': '''
<html><body>
<a class="c" href="/cartoon/cat-concerto/">
  <img src="/art/ep/tom-and-jerry-cat-concerto-320.jpg">
  <span class="d">7:48</span><b>The Cat Concerto</b>
</a>
</body></html>
''',
  '/cartoon/the-mouse-comes-to-dinner/': '''
<html><head>
<meta property="og:video" content="https://www.supercartoons.net/tom-and-jerry/the-mouse-comes-to-dinner.mp4">
</head><body>
<video id="v" src="https://www.supercartoons.net/tom-and-jerry/the-mouse-comes-to-dinner.mp4"></video>
</body></html>
''',
};

ClassicsSource _source(Map<String, String> routes) {
  final Dio dio = Dio(BaseOptions(baseUrl: 'https://fixture.test'));
  dio.httpClientAdapter = _HtmlAdapter(routes);
  return ClassicsSource(dio, bases: <String>['https://fixture.test']);
}

void main() {
  group('Classics catalogue', () {
    test('featured maps works with fixed info and a stable rating', () async {
      final ClassicsSource source = _source(_routes);
      final PagedResult<AnimeSummary> page = await source.getFeatured(0);
      expect(page.items, hasLength(2));
      expect(page.hasNextPage, isFalse);
      final AnimeSummary first = page.items.first;
      expect(first.ref.sourceId, 'classics');
      expect(first.title, 'Tom and Jerry');
      expect(first.coverUrl, 'https://fixture.test/art/series/tom-and-jerry-320.jpg');
      expect(first.genres, ClassicsSource.fixedGenres);
      expect(first.status, AnimeStatus.completed);
      expect(first.type, AnimeType.tv);
      expect(first.totalEpisodes, 3);
      expect(first.rating, inInclusiveRange(8, 10));
      final double? again =
          (await _source(_routes).getFeatured(0)).items.first.rating;
      expect(again, first.rating);
      expect(ClassicsSource.ratingFor('tom-and-jerry'), first.rating);
      expect(ClassicsSource.ratingFor('tom-and-jerry'), inInclusiveRange(8, 10));
    });

    test('search matches title and fixed genres like other sources', () async {
      final ClassicsSource source = _source(_routes);
      final PagedResult<AnimeSummary> tom = await source.search(
        'tom',
        const AnimeFilters(),
        0,
      );
      expect(tom.items.map((AnimeSummary s) => s.title), <String>['Tom and Jerry']);

      final PagedResult<AnimeSummary> genre = await source.search(
        'كلاسيك',
        const AnimeFilters(),
        0,
      );
      expect(genre.items, hasLength(2));

      final PagedResult<AnimeSummary> wrongStatus = await source.search(
        '',
        const AnimeFilters(status: AnimeStatus.ongoing),
        0,
      );
      expect(wrongStatus.items, isEmpty);
    });

    test('details and episodes stay one work with grouped episodes', () async {
      final ClassicsSource source = _source(_routes);
      const AnimeRef ref = AnimeRef(
        sourceId: 'classics',
        key: 'tom-and-jerry',
        path: 'tom-and-jerry',
      );
      final AnimeDetails details = await source.getDetails(ref);
      expect(details.summary.title, 'Tom and Jerry');
      expect(details.synopsis, contains('Tom invites Toots'));
      expect(details.synopsis, contains('Jerry gets revenge'));
      expect(details.totalEpisodes, 3);
      expect(
        details.related.map((AnimeSummary s) => s.title),
        <String>['Disney'],
      );

      final List<Episode> episodes = await source.getEpisodes(ref);
      expect(episodes, hasLength(3));
      expect(episodes.map((Episode e) => e.number), <int>[1, 2, 3]);
      expect(episodes.first.title, 'The Mouse Comes to Dinner');
      expect(episodes.first.thumbnailUrl,
          'https://fixture.test/art/ep/tom-and-jerry-the-mouse-comes-to-dinner-320.jpg');
      expect(episodes.first.duration, const Duration(minutes: 7, seconds: 28));
      expect(episodes.first.ref.animeKey, 'tom-and-jerry');
      expect(episodes[1].ref.key, 'the-bodyguard');
      expect(episodes[1].title, 'The Bodyguard');
      expect(episodes[2].ref.key, 'cat-concerto');

      final List<VideoServer> servers =
          await source.getServers(episodes.first.ref);
      expect(servers, hasLength(1));
      final VideoStream stream = servers.first.streams.first;
      expect(stream.url,
          'https://www.supercartoons.net/tom-and-jerry/the-mouse-comes-to-dinner.mp4');
      expect(stream.format, VideoFormat.mp4);
      expect(stream.quality, '480p');
    });

    test('never publishes latest episodes and never breaks the other source', () async {
      final ClassicsSource source = _source(_routes);
      expect(await source.getLatestEpisodes(0), const PagedResult<LatestEpisode>.empty());

      final AnimeRepository repository = AnimeRepository(
        sources: <AnimeSource>[_CatalogueFake(), source],
        timeout: const Duration(milliseconds: 300),
      );
      final PagedResult<LatestEpisode> latest =
          await repository.latestEpisodes(forceRefresh: true);
      expect(
        latest.items.map((LatestEpisode e) => e.animeRef.sourceId),
        everyElement('catalogue'),
      );
      expect(latest.items, hasLength(1));

      final PagedResult<AnimeSummary> featured = await repository.featured();
      expect(
        featured.items.map((AnimeSummary s) => s.ref.sourceId).toSet(),
        <String>{'catalogue', 'classics'},
      );

      final List<PagedResult<AnimeSummary>> batches =
          await repository.searchBatches('tom', const AnimeFilters()).toList();
      expect(
        batches.last.items.map((AnimeSummary s) => s.title),
        contains('Tom and Jerry'),
      );
    });
  });
}
