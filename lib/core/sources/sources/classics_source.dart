import 'dart:async';
import 'dart:math' as math;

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
import 'package:anilord/core/sources/support/cover_placeholder.dart';
import 'package:anilord/core/sources/support/search_match.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

/// One series of the classic-cartoon archive.
class _Work {
  const _Work({
    required this.slug,
    required this.title,
    required this.coverPath,
    this.synopsis = '',
    this.count = 0,
  });

  final String slug;
  final String title;
  final String coverPath;
  final String synopsis;
  final int count;
}

/// One episode card on a series page.
class _Card {
  const _Card({
    required this.slug,
    required this.title,
    this.thumbnailPath,
    this.duration,
  });

  final String slug;
  final String title;
  final String? thumbnailPath;
  final Duration? duration;
}

/// One page of a series episode list.
class _SeriesPage {
  const _SeriesPage({
    required this.cards,
    required this.count,
    required this.maxPage,
    this.title,
    this.synopsis,
    this.coverPath,
  });

  final List<_Card> cards;
  final int count;
  final int maxPage;
  final String? title;
  final String? synopsis;
  final String? coverPath;
}

/// The classic-cartoon archive behind the unified contract.
///
/// Each series on the site is one work in the app and every cartoon inside
/// the series is an episode of that work. The site publishes no status,
/// genres or rating, so the adapter carries the app's fixed values for them:
/// completed, the four classic-cartoon genres, and a rating between 8 and 10
/// derived from the series slug so it never changes between runs.
///
/// Every episode plays from one direct MP4 file on the same host. The source
/// stays out of the newest-episodes feed and appears in the hero, search,
/// details and recommendations.
class ClassicsSource implements AnimeSource, NoLatestFeedSource {
  ClassicsSource(
    this._dio, {
    List<String> bases = defaultBases,
    Map<String, String> headers = const <String, String>{},
  }) : _bases = bases.isEmpty
           ? List<String>.of(defaultBases)
           : List<String>.of(bases),
       _headers = Map<String, String>.unmodifiable(<String, String>{
         'User-Agent': _desktopUserAgent,
         'Accept': 'text/html,application/xhtml+xml,*/*;q=0.8',
         ...headers,
       }),
       _lastBase = bases.isEmpty ? defaultBases.first : bases.first;

  static const String _id = 'classics';

  /// Host used when the remote configuration does not name one.
  static const List<String> defaultBases = <String>[
    'https://www.supercartoons.net',
  ];

  static const String _desktopUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

  static const int _pageSize = 24;

  /// The fixed genres every work of this archive carries.
  static const List<String> fixedGenres = <String>[
    'قديم',
    'كلاسيك',
    'طفولة',
    'الزمن الجميل',
  ];

  /// Series listed when the site's series page cannot be read.
  static const List<({String slug, String title})> _fallbackSeries =
      <({String slug, String title})>[
        (slug: 'disney', title: 'Disney'),
        (slug: 'looney-tunes', title: 'Looney Tunes'),
        (slug: 'merrie-melodies', title: 'Merrie Melodies'),
        (slug: 'tom-and-jerry', title: 'Tom and Jerry'),
        (slug: 'the-pink-panther-show', title: 'The Pink Panther Show'),
        (slug: 'tom-and-jerry-tales', title: 'Tom and Jerry Tales'),
        (slug: 'duck-dodgers', title: 'Duck Dodgers'),
        (slug: 'the-looney-tunes-show', title: 'The Looney Tunes Show'),
        (slug: 'the-tom-and-jerry-show', title: 'The Tom and Jerry Show'),
        (slug: 'popeye-the-sailor', title: 'Popeye the Sailor'),
      ];

  static final RegExp _slugPattern = RegExp(r'^[a-z0-9][a-z0-9-]*$');

  final Dio _dio;
  final List<String> _bases;
  final Map<String, String> _headers;
  String _lastBase;

  Future<List<_Work>>? _catalogPending;
  List<_Work>? _catalogCache;

  final Map<String, AnimeDetails> _details = <String, AnimeDetails>{};
  final Map<String, Future<AnimeDetails>> _detailPending =
      <String, Future<AnimeDetails>>{};

  final Map<String, List<Episode>> _episodes = <String, List<Episode>>{};
  final Map<String, Future<List<Episode>>> _episodePending =
      <String, Future<List<Episode>>>{};

  final Map<String, String> _streams = <String, String>{};

  @override
  String get id => _id;

  @override
  FilterCapabilities get filterCapabilities => const FilterCapabilities.none();

  @override
  bool isRealCover(String? url) {
    final String clean = url?.trim() ?? '';
    if (clean.isEmpty) return false;
    return !CoverPlaceholderDetector.instance.isKnownBad(clean, sourceId: id);
  }

  /// A stable rating between 8.0 and 10.0 for one work.
  @visibleForTesting
  static double ratingFor(String slug) {
    int hash = 0x811c9dc5;
    for (final int unit in slug.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return 8 + (hash % 21) / 10;
  }

  /// This source never publishes a newest-episodes feed.
  @override
  Future<PagedResult<LatestEpisode>> getLatestEpisodes(int page) async =>
      const PagedResult<LatestEpisode>.empty();

  @override
  Future<PagedResult<AnimeSummary>> getFeatured(int page) async {
    final List<_Work> works = List<_Work>.of(await _catalog())
      ..sort((a, b) {
        final int byCount = b.count.compareTo(a.count);
        if (byCount != 0) return byCount;
        return a.title.compareTo(b.title);
      });
    final int start = page * _pageSize;
    if (start >= works.length || page < 0) {
      return const PagedResult<AnimeSummary>.empty();
    }
    final int end = math.min(start + _pageSize, works.length);
    return PagedResult<AnimeSummary>(
      items: <AnimeSummary>[
        for (final _Work work in works.sublist(start, end)) _summaryOf(work),
      ],
      hasNextPage: end < works.length,
    );
  }

  @override
  Future<PagedResult<AnimeSummary>> search(
    String query,
    AnimeFilters filters,
    int page,
  ) async {
    if (page < 0) return const PagedResult<AnimeSummary>.empty();
    final List<_Work> works = await _catalog();
    final String trimmed = query.trim();
    final List<({_Work work, AnimeSummary summary})> matched =
        <({_Work work, AnimeSummary summary})>[];
    for (final _Work work in works) {
      final AnimeSummary summary = _summaryOf(work);
      final String haystack = <String>[
        summary.title,
        ...summary.genres,
      ].join(' ');
      if (trimmed.isNotEmpty && !matchesSearch(haystack, trimmed)) continue;
      if (!filters.matches(summary, filterCapabilities)) continue;
      matched.add((work: work, summary: summary));
    }
    if (trimmed.isNotEmpty) {
      matched.sort((a, b) {
        final int byRank = searchRank(
          b.summary.title,
          trimmed,
        ).compareTo(searchRank(a.summary.title, trimmed));
        if (byRank != 0) return byRank;
        final int byRating = (b.summary.rating ?? 0).compareTo(
          a.summary.rating ?? 0,
        );
        if (byRating != 0) return byRating;
        return a.summary.title.compareTo(b.summary.title);
      });
    } else {
      matched.sort((a, b) => _compareSort(a.summary, b.summary, filters.sort));
    }
    final int start = page * _pageSize;
    if (start >= matched.length) {
      return const PagedResult<AnimeSummary>.empty();
    }
    final int end = math.min(start + _pageSize, matched.length);
    return PagedResult<AnimeSummary>(
      items: <AnimeSummary>[
        for (final item in matched.sublist(start, end)) item.summary,
      ],
      hasNextPage: end < matched.length,
    );
  }

  int _compareSort(AnimeSummary a, AnimeSummary b, AnimeSort sort) {
    switch (sort) {
      case AnimeSort.newest:
        return a.title.compareTo(b.title);
      case AnimeSort.topRated:
        final int byRating = (b.rating ?? 0).compareTo(a.rating ?? 0);
        if (byRating != 0) return byRating;
        return a.title.compareTo(b.title);
      case AnimeSort.alphabetical:
        return a.title.compareTo(b.title);
    }
  }

  @override
  Future<AnimeDetails> getDetails(AnimeRef ref) async {
    final String slug = ref.key.trim();
    if (!_slugPattern.hasMatch(slug)) throw const NotFoundFailure();
    final AnimeDetails? cached = _details[slug];
    if (cached != null) return cached;
    final Future<AnimeDetails>? pending = _detailPending[slug];
    if (pending != null) return pending;
    final Future<AnimeDetails> future = _loadDetails(slug);
    _detailPending[slug] = future;
    try {
      final AnimeDetails details = await future;
      _details[slug] = details;
      return details;
    } finally {
      _detailPending.remove(slug)?.ignore();
    }
  }

  Future<AnimeDetails> _loadDetails(String slug) async {
    final String body = await _get('/serie/$slug/');
    final dom.Document doc = html.parse(body);
    _Work? known;
    try {
      for (final _Work work in await _catalog()) {
        if (work.slug == slug) {
          known = work;
          break;
        }
      }
    } on Object {
      // The series page alone is enough for the details.
    }
    final _SeriesPage parsed = _parseSeriesPage(doc, slug);
    final String title = parsed.title ?? known?.title ?? _titleFromSlug(slug);
    final String coverPath = parsed.coverPath ?? known?.coverPath ?? '';
    final int count = parsed.count > 0 ? parsed.count : (known?.count ?? 0);
    final String synopsis = parsed.synopsis ?? known?.synopsis ?? '';
    final _Work work = _Work(
      slug: slug,
      title: title,
      coverPath: coverPath,
      synopsis: synopsis,
      count: count,
    );
    List<AnimeSummary> related = const <AnimeSummary>[];
    try {
      related = <AnimeSummary>[
        for (final _Work other in await _catalog())
          if (other.slug != slug) _summaryOf(other),
      ].take(12).toList(growable: false);
    } on Object {
      // Related titles are a bonus; the details still load without them.
    }
    return AnimeDetails(
      summary: _summaryOf(work),
      synopsis: synopsis.trim().isEmpty ? null : synopsis.trim(),
      totalEpisodes: count > 0 ? count : null,
      related: related,
    );
  }

  @override
  Future<List<Episode>> getEpisodes(AnimeRef ref) async {
    final String slug = ref.key.trim();
    if (!_slugPattern.hasMatch(slug)) return const <Episode>[];
    final List<Episode>? cached = _episodes[slug];
    if (cached != null) return cached;
    final Future<List<Episode>>? pending = _episodePending[slug];
    if (pending != null) return pending;
    final Future<List<Episode>> future = _loadEpisodes(slug);
    _episodePending[slug] = future;
    try {
      final List<Episode> episodes = await future;
      if (episodes.isNotEmpty) _episodes[slug] = episodes;
      return episodes;
    } finally {
      _episodePending.remove(slug)?.ignore();
    }
  }

  Future<List<Episode>> _loadEpisodes(String slug) async {
    final String firstBody = await _get('/serie/$slug/');
    final dom.Document firstDoc = html.parse(firstBody);
    final _SeriesPage first = _parseSeriesPage(firstDoc, slug);
    int totalPages = first.maxPage;
    if (first.count > 0) {
      final int byCount = (first.count + _pageSize - 1) ~/ _pageSize;
      if (byCount > totalPages) totalPages = byCount;
    }
    // Guard against a malformed pager on the site.
    totalPages = totalPages.clamp(1, 60);
    final List<List<_Card>> pages = <List<_Card>>[first.cards];
    if (totalPages > 1) {
      final List<int> rest = <int>[
        for (int page = 2; page <= totalPages; page++) page,
      ];
      final List<List<_Card>> loaded = await _mapLimit<int, List<_Card>>(
        rest,
        4,
        (int page) async {
          try {
            final String body = await _get('/serie/$slug/page/$page/');
            return _parseSeriesPage(html.parse(body), slug).cards;
          } on Object catch (error) {
            // One unreadable page keeps the rest of the series.
            if (error is RequestCancelledFailure) rethrow;
            return const <_Card>[];
          }
        },
      );
      pages.addAll(loaded);
    }
    final List<Episode> episodes = <Episode>[];
    final Set<String> seen = <String>{};
    for (final List<_Card> cards in pages) {
      for (final _Card card in cards) {
        if (!seen.add(card.slug)) continue;
        final int number = episodes.length + 1;
        final String? thumbnail = card.thumbnailPath == null
            ? null
            : _absolute(card.thumbnailPath!);
        episodes.add(
          Episode(
            ref: EpisodeRef(
              sourceId: _id,
              animeKey: slug,
              animePath: slug,
              key: card.slug,
            ),
            number: number,
            title: card.title,
            thumbnailUrl: thumbnail,
            duration: card.duration,
          ),
        );
      }
    }
    return episodes;
  }

  @override
  Future<List<VideoServer>> getServers(EpisodeRef ref) async {
    final String slug = ref.key.trim();
    if (!_slugPattern.hasMatch(slug)) throw const NoServersFailure();
    String? url = _streams[slug];
    if (url == null) {
      final String body = await _get('/cartoon/$slug/');
      final dom.Document doc = html.parse(body);
      String? found = doc.querySelector('video')?.attributes['src']?.trim();
      found ??= doc
          .querySelector('video source')
          ?.attributes['src']
          ?.trim();
      found ??= doc
          .querySelector('meta[property="og:video"]')
          ?.attributes['content']
          ?.trim();
      if (found == null || !found.startsWith('http')) {
        throw const NoServersFailure();
      }
      url = found;
      _streams[slug] = url;
    }
    return <VideoServer>[
      VideoServer(
        streams: <VideoStream>[
          VideoStream(
            url: url,
            quality: '480p',
            format: VideoFormat.fromUrl(url),
          ),
        ],
      ),
    ];
  }

  AnimeSummary _summaryOf(_Work work) {
    final String cover = _coverUrl(work.coverPath);
    return AnimeSummary(
      ref: AnimeRef(sourceId: _id, key: work.slug, path: work.slug),
      title: work.title,
      coverUrl: cover,
      bannerUrl: cover.isEmpty ? null : cover,
      genres: fixedGenres,
      rating: ratingFor(work.slug),
      status: AnimeStatus.completed,
      type: AnimeType.tv,
      totalEpisodes: work.count > 0 ? work.count : null,
    );
  }

  Future<List<_Work>> _catalog() {
    final List<_Work>? cached = _catalogCache;
    if (cached != null) return Future<List<_Work>>.value(cached);
    final Future<List<_Work>>? pending = _catalogPending;
    if (pending != null) return pending;
    final Future<List<_Work>> future = _loadCatalog();
    _catalogPending = future;
    return future
        .then((List<_Work> works) {
          _catalogCache = works;
          return works;
        })
        .whenComplete(() => _catalogPending = null);
  }

  Future<List<_Work>> _loadCatalog() async {
    final String body = await _get('/serie/series/');
    final dom.Document doc = html.parse(body);
    final List<_Work> works = <_Work>[];
    final Set<String> seen = <String>{};
    for (final dom.Element anchor in doc.querySelectorAll('a.scard')) {
      final String href = anchor.attributes['href'] ?? '';
      final RegExpMatch? match = RegExp(
        r'^/serie/([a-z0-9-]+)/?$',
      ).firstMatch(href.trim());
      if (match == null) continue;
      final String slug = match.group(1)!;
      if (!_slugPattern.hasMatch(slug) || !seen.add(slug)) continue;
      final String title = _cleanText(
        anchor.querySelector('b')?.text ?? '',
      );
      if (title.isEmpty) continue;
      final String countText = anchor.querySelector('i')?.text ?? '';
      final int count = _firstInt(countText);
      final String coverPath =
          anchor.querySelector('img')?.attributes['src']?.trim() ?? '';
      final String synopsis = _cleanText(anchor.querySelector('p')?.text ?? '');
      works.add(
        _Work(
          slug: slug,
          title: title,
          coverPath: coverPath,
          synopsis: synopsis,
          count: count,
        ),
      );
    }
    if (works.isNotEmpty) {
      return List<_Work>.unmodifiable(works);
    }
    // The site changed its markup: the known series list still works and
    // every details or episodes request reads the live pages.
    return List<_Work>.unmodifiable(<_Work>[
      for (final item in _fallbackSeries)
        _Work(
          slug: item.slug,
          title: item.title,
          coverPath: '/art/series/${item.slug}-320.jpg',
        ),
    ]);
  }

  _SeriesPage _parseSeriesPage(dom.Document doc, String slug) {
    final String? title = () {
      final String value = _cleanText(doc.querySelector('h1')?.text ?? '');
      return value.isEmpty ? null : value;
    }();
    final String? coverPath =
        doc.querySelector('.phead img')?.attributes['src']?.trim();
    final List<String> synopsisParts = <String>[
      _cleanText(doc.querySelector('p.about')?.text ?? ''),
      for (final dom.Element p in doc.querySelectorAll('.phead details p'))
        _cleanText(p.text),
    ].where((String part) => part.isNotEmpty).toList(growable: false);
    final String? synopsis = synopsisParts.isEmpty
        ? null
        : synopsisParts.join(' ');
    final int count = _firstInt(doc.querySelector('p.counts')?.text ?? '');
    int maxPage = 1;
    for (final dom.Element link in doc.querySelectorAll('nav.pager a')) {
      final String href = link.attributes['href'] ?? '';
      final RegExpMatch? match = RegExp(
        r'/serie/[a-z0-9-]+/page/(\d+)/',
      ).firstMatch(href);
      final int? page = int.tryParse(match?.group(1) ?? '');
      if (page != null && page > maxPage) maxPage = page;
    }
    final List<_Card> cards = <_Card>[];
    for (final dom.Element anchor in doc.querySelectorAll('a.c')) {
      final String href = anchor.attributes['href'] ?? '';
      final RegExpMatch? match = RegExp(
        r'^/cartoon/([a-z0-9-]+)/?$',
      ).firstMatch(href.trim());
      if (match == null) continue;
      final String cardSlug = match.group(1)!;
      if (!_slugPattern.hasMatch(cardSlug)) continue;
      final String cardTitle = _cleanText(anchor.querySelector('b')?.text ?? '');
      if (cardTitle.isEmpty) continue;
      final String? thumb =
          anchor.querySelector('img')?.attributes['src']?.trim();
      final Duration? duration = _parseDuration(
        anchor.querySelector('.d')?.text ?? '',
      );
      cards.add(
        _Card(
          slug: cardSlug,
          title: cardTitle,
          thumbnailPath: thumb == null || thumb.isEmpty ? null : thumb,
          duration: duration,
        ),
      );
    }
    return _SeriesPage(
      cards: cards,
      count: count,
      maxPage: maxPage,
      title: title,
      synopsis: synopsis,
      coverPath: coverPath == null || coverPath.isEmpty ? null : coverPath,
    );
  }

  static String _cleanText(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), ' ').trim();

  static int _firstInt(String raw) {
    final RegExpMatch? match = RegExp(
      r'([\d,]+)\s+cartoons',
    ).firstMatch(raw);
    if (match != null) {
      return int.tryParse(match.group(1)!.replaceAll(',', '')) ?? 0;
    }
    final RegExpMatch? digits = RegExp(r'\d[\d,]*').firstMatch(raw);
    return int.tryParse(digits?.group(0)?.replaceAll(',', '') ?? '') ?? 0;
  }

  static Duration? _parseDuration(String raw) {
    final String text = raw.trim();
    if (text.isEmpty) return null;
    final List<int> parts = <int>[];
    for (final String part in text.split(':')) {
      final int? value = int.tryParse(part.trim());
      if (value == null || value < 0) return null;
      parts.add(value);
    }
    if (parts.isEmpty || parts.length > 3) return null;
    int seconds = 0;
    for (final int part in parts) {
      seconds = seconds * 60 + part;
    }
    if (seconds <= 0) return null;
    return Duration(seconds: seconds);
  }

  static String _titleFromSlug(String slug) => slug
      .split('-')
      .where((String part) => part.isNotEmpty)
      .map((String part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');

  String _coverUrl(String path) {
    final String clean = path.trim();
    if (clean.isEmpty) return '';
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return clean;
    }
    return _absolute(clean);
  }

  String _absolute(String path) {
    final String clean = path.trim();
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return clean;
    }
    final String base = _lastBase.isNotEmpty ? _lastBase : _bases.first;
    if (clean.startsWith('/')) return '$base$clean';
    return '$base/$clean';
  }

  Future<String> _get(String path) async {
    Object? failure;
    for (final String base in _bases) {
      try {
        final Response<String> response = await _dio.get<String>(
          '$base$path',
          options: Options(
            responseType: ResponseType.plain,
            headers: <String, String>{
              ..._headers,
              'Referer': '$base/',
            },
            validateStatus: (int? status) => status != null && status < 500,
          ),
        );
        final String? body = response.data;
        final int status = response.statusCode ?? 0;
        if (status == 200 && body != null && body.isNotEmpty) {
          _rememberBase(base);
          return body;
        }
        failure = DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
        );
        if (status == 403 || status == 404 || status == 410 || status == 429) {
          break;
        }
      } on DioException catch (error) {
        if (error.type == DioExceptionType.cancel) rethrow;
        failure = error;
        final int status = error.response?.statusCode ?? 0;
        if (status == 403 || status == 404 || status == 410 || status == 429) {
          break;
        }
      } on Object catch (error) {
        failure = error;
      }
    }
    final Object? error = failure;
    if (error != null) throw error;
    throw const NetworkFailure();
  }

  void _rememberBase(String base) {
    _lastBase = base;
    if (_bases.first != base) {
      _bases
        ..remove(base)
        ..insert(0, base);
    }
  }

  static Future<List<R>> _mapLimit<T, R>(
    List<T> items,
    int limit,
    Future<R> Function(T item) run,
  ) async {
    final List<R?> out = List<R?>.filled(items.length, null);
    int next = 0;
    Future<void> worker() async {
      while (true) {
        final int index = next++;
        if (index >= items.length) return;
        out[index] = await run(items[index]);
      }
    }

    final int workers = math.min(limit, items.length);
    await Future.wait(<Future<void>>[
      for (int i = 0; i < workers; i++) worker(),
    ]);
    return <R>[for (final R? value in out) value as R];
  }
}
