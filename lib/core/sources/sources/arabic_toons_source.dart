import 'dart:convert';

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
import 'package:anilord/core/sources/support/arabic_text.dart';
import 'package:anilord/core/sources/support/cover_placeholder.dart';
import 'package:anilord/core/sources/support/episode_number.dart';
import 'package:anilord/core/sources/support/json_x.dart';
import 'package:anilord/core/sources/support/search_match.dart';
import 'package:anilord/core/sources/support/title_normalization.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// The classic Arabic cartoon catalogue behind the unified contract.
///
/// The site is server-rendered HTML: listings and search answer with the
/// title and its artwork, a title page carries its story, rating and every
/// episode, and an episode page carries one signed MP4 link. The link is tied
/// to the exact user agent that fetched the page, so every request and every
/// stream reuses the same header.
class ArabicToonsSource implements AnimeSource {
  ArabicToonsSource(
    this._dio, {
    String baseUrl = defaultBase,
    Map<String, String> headers = const <String, String>{},
  }) : _base = baseUrl.trim().replaceFirst(RegExp(r'/+$'), ''),
       _headers = Map<String, String>.unmodifiable(<String, String>{
         ...headers,
       }) {
    _userAgent = _readUserAgent(_headers) ?? defaultUserAgent;
  }

  static const String _id = 'arabic-toons';
  static const String defaultBase = 'https://www.arabic-toons.com';
  static const String defaultUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

  static const int _searchPageSize = 24;

  final Dio _dio;
  final String _base;
  final Map<String, String> _headers;
  late final String _userAgent;

  Future<List<LatestEpisode>>? _latestPending;
  final Map<int, Future<_ListingPage>> _listingPages =
      <int, Future<_ListingPage>>{};
  final Map<String, Future<String>> _pageHtml = <String, Future<String>>{};
  final Map<String, Future<List<AnimeSummary>>> _searchResults =
      <String, Future<List<AnimeSummary>>>{};

  /// Placeholder fragments served instead of real artwork.
  static const List<String> _placeholders = <String>[
    'placeholder',
    'no-image',
    'no_image',
    'default.jpg',
    'no-thumb',
  ];

  @override
  String get id => _id;

  @override
  FilterCapabilities get filterCapabilities => const FilterCapabilities.none();

  @override
  bool isRealCover(String? url) {
    final String clean = url?.trim() ?? '';
    if (clean.isEmpty) return false;
    final String lower = clean.toLowerCase();
    for (final String pattern in _placeholders) {
      if (lower.contains(pattern)) return false;
    }
    return !CoverPlaceholderDetector.instance.isKnownBad(clean, sourceId: id);
  }

  static String? _readUserAgent(Map<String, String> headers) {
    for (final MapEntry<String, String> entry in headers.entries) {
      if (entry.key.toLowerCase() == 'user-agent') {
        final String value = entry.value.trim();
        if (value.isNotEmpty) return value;
      }
    }
    return null;
  }

  String _seriesPath(String id) => 'x-$id-anime-streaming.html';
  String _moviePath(String id) => 'x-$id-movies-streaming.html';
  String _episodePath(String seriesId, String episodeId) =>
      'x-$seriesId-$episodeId.html';

  static bool _looksLikeMovie(String? path) =>
      path != null && path.contains('-movies-streaming.html');

  static String _clean(String raw) {
    final String text = raw
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&#x27;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
    return cleanHtml(text) ?? '';
  }

  String _absolute(String? raw) {
    final String value = raw?.trim() ?? '';
    if (value.isEmpty) return '';
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return _clean(value);
    }
    if (value.startsWith('//')) return 'https:${_clean(value)}';
    if (value.startsWith('/')) return '$_base${_clean(value)}';
    if (value.startsWith('images/')) return '$_base/${_clean(value)}';
    return '$_base/images/anime/${_clean(value)}';
  }

  Future<String> _fetch(String path, {Map<String, String>? query}) async {
    final Uri base = Uri.parse('$_base/');
    final Uri uri = base.resolve(path).replace(queryParameters: query);
    final Response<String> response = await _dio.get<String>(
      uri.toString(),
      options: Options(
        responseType: ResponseType.plain,
        followRedirects: true,
        maxRedirects: 5,
        headers: <String, String>{
          ..._headers,
          'User-Agent': _userAgent,
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          'Accept-Language': 'ar,en;q=0.8',
        },
      ),
    );
    final String? text = response.data;
    if (response.statusCode == 404 || response.statusCode == 410) {
      throw const NotFoundFailure();
    }
    if (response.statusCode != 200 || text == null || text.isEmpty) {
      throw const NetworkFailure();
    }
    return text;
  }

  Future<String> _page(String path) {
    final Future<String>? cached = _pageHtml[path];
    if (cached != null) return cached;
    final Future<String> future = _fetch(path);
    _pageHtml[path] = future;
    future.catchError((Object _) {
      _pageHtml.remove(path);
      return '';
    });
    return future;
  }

  @override
  Future<PagedResult<LatestEpisode>> getLatestEpisodes(int page) async {
    if (page > 0) return const PagedResult.empty();
    final List<LatestEpisode> items = await _latest();
    return PagedResult<LatestEpisode>(
      items: items,
      hasNextPage: false,
    );
  }

  Future<List<LatestEpisode>> _latest() {
    final Future<List<LatestEpisode>>? pending = _latestPending;
    if (pending != null) return pending;
    final Future<List<LatestEpisode>> future = _fetch('index.php').then(
      (String html) => _parseLatest(html),
    );
    _latestPending = future;
    future.catchError((Object _) {
      _latestPending = null;
      return const <LatestEpisode>[];
    });
    return future;
  }

  List<LatestEpisode> _parseLatest(String html) {
    final int start = html.indexOf('episodeSwiper');
    if (start < 0) return const <LatestEpisode>[];
    final int nextHeading = html.indexOf('<h2', start + 10);
    final String block = nextHeading > start
        ? html.substring(start, nextHeading)
        : html.substring(start);
    final RegExp slide = RegExp(
      r'''<a\s+href="([^"]+)"\s+title="([^"]*)"[^>]*>\s*'''
      r'''<div class="episode-card">.*?<img\s+src="([^"]+)".*?'''
      r'''<div class="episode-meta">([^<]*)</div>''',
      dotAll: true,
    );
    final List<LatestEpisode> items = <LatestEpisode>[];
    final Set<String> seen = <String>{};
    for (final RegExpMatch match in slide.allMatches(block)) {
      final String href = match.group(1)!.split('#').first.trim();
      final String title = _clean(match.group(2) ?? '');
      final String cover = _absolute(match.group(3));
      final String meta = _clean(match.group(4) ?? '');
      final RegExpMatch? ids = RegExp(
        r'^(.*)-(\d+)-(\d+)\.html$',
      ).firstMatch(href);
      if (ids == null || title.isEmpty) continue;
      final String seriesId = ids.group(2)!;
      final String episodeId = ids.group(3)!;
      final String animePath = _seriesPath(seriesId);
      final String episodePath = _episodePath(seriesId, episodeId);
      if (!seen.add(episodePath)) continue;
      items.add(
        LatestEpisode(
          animeRef: AnimeRef(sourceId: id, key: seriesId, path: animePath),
          animeTitle: title,
          episodeRef: EpisodeRef(
            sourceId: id,
            animeKey: seriesId,
            animePath: animePath,
            key: episodePath,
          ),
          episodeNumber: resolveEpisodeNumber(
            title: meta,
            key: episodeId,
            fallbackIndex: items.length + 1,
          ),
          coverUrl: cover,
          isMovie: false,
        ),
      );
    }
    return items;
  }

  @override
  Future<PagedResult<AnimeSummary>> getFeatured(int page) async {
    if (page < 0) return const PagedResult.empty();
    final _ListingPage result = await _listingPage(page);
    return PagedResult<AnimeSummary>(
      items: result.items,
      hasNextPage: result.hasNext,
    );
  }

  Future<_ListingPage> _listingPage(int page) {
    final Future<_ListingPage>? cached = _listingPages[page];
    if (cached != null) return cached;
    final Future<_ListingPage> future = _loadListingPage(page);
    _listingPages[page] = future;
    future.catchError((Object _) {
      _listingPages.remove(page);
      return const _ListingPage(items: <AnimeSummary>[], hasNext: false);
    });
    return future;
  }

  Future<_ListingPage> _loadListingPage(int page) async {
    final int pageNumber = page + 1;
    final List<({String html, bool movie})> pages = await Future.wait(
      <Future<({String html, bool movie})>>[
        _fetch(
          'cartoon.php',
          query: <String, String>{'next': '$pageNumber'},
        ).then((String html) => (html: html, movie: false)),
        _fetch(
          'movies.php',
          query: <String, String>{'next': '$pageNumber'},
        ).then((String html) => (html: html, movie: true)),
      ],
    );
    final List<AnimeSummary> items = <AnimeSummary>[];
    final Set<String> seen = <String>{};
    bool hasNext = false;
    for (final ({String html, bool movie}) entry in pages) {
      hasNext = hasNext || _hasNextPage(entry.html, pageNumber);
      for (final AnimeSummary item in _parseListing(
        entry.html,
        movie: entry.movie,
      )) {
        if (seen.add(item.ref.opaque)) items.add(item);
      }
    }
    return _ListingPage(items: items, hasNext: hasNext);
  }

  bool _hasNextPage(String html, int pageNumber) {
    int maxPage = 0;
    for (final RegExpMatch match in RegExp(
      r'[?&]next=(\d+)',
    ).allMatches(html)) {
      final int? number = int.tryParse(match.group(1)!);
      if (number != null && number > maxPage) maxPage = number;
    }
    if (maxPage > 0) return pageNumber < maxPage;
    return false;
  }

  List<AnimeSummary> _parseListing(String html, {required bool movie}) {
    final String suffix = movie
        ? '-movies-streaming.html'
        : '-anime-streaming.html';
    final RegExp item = RegExp(
      r'<a\s+href="([^"]+' '${RegExp.escape(suffix)}' r')"\s+title="([^"]*)"[^>]*>\s*<div class="series-item-swiper">'
          r'.*?<img\s+src="([^"]+)"',
      dotAll: true,
    );
    final List<AnimeSummary> items = <AnimeSummary>[];
    final Set<String> seen = <String>{};
    for (final RegExpMatch match in item.allMatches(html)) {
      final String href = match.group(1)!.trim();
      final String title = _clean(match.group(2) ?? '');
      final String cover = _absolute(match.group(3));
      final RegExpMatch? ids = RegExp(
        r'-(\d+)(?:-movies-streaming|-anime-streaming)\.html$',
      ).firstMatch(href);
      if (ids == null || title.isEmpty) continue;
      final String key = ids.group(1)!;
      if (!seen.add(key)) continue;
      items.add(_summary(key: key, title: title, cover: cover, movie: movie));
    }
    return items;
  }

  AnimeSummary _summary({
    required String key,
    required String title,
    required String cover,
    required bool movie,
    String? alternativeTitle,
  }) {
    final String path = movie ? _moviePath(key) : _seriesPath(key);
    return AnimeSummary(
      ref: AnimeRef(sourceId: id, key: key, path: path),
      title: title,
      alternativeTitle: alternativeTitle,
      coverUrl: cover,
      type: detectAnimeType(
        sourceType: movie ? AnimeType.movie : AnimeType.tv,
        title: title,
      ),
      dubbed: isDubbedTitle(title),
    );
  }

  @override
  Future<PagedResult<AnimeSummary>> search(
    String query,
    AnimeFilters filters,
    int page,
  ) async {
    final String trimmed = query.trim();
    if (trimmed.isEmpty) {
      final PagedResult<AnimeSummary> featured = await getFeatured(page);
      if (!filters.isActive) return featured;
      final List<AnimeSummary> filtered = featured.items
          .where((AnimeSummary item) => filters.matches(item, filterCapabilities))
          .toList(growable: false);
      return PagedResult<AnimeSummary>(
        items: filtered,
        hasNextPage: featured.hasNextPage,
      );
    }
    final List<AnimeSummary> all = await _search(trimmed);
    final List<AnimeSummary> matched = <AnimeSummary>[
      for (final AnimeSummary item in all)
        if (filters.matches(item, filterCapabilities)) item,
    ];
    if (matched.isEmpty) return const PagedResult.empty();
    final int start = page * _searchPageSize;
    if (start >= matched.length) return const PagedResult.empty();
    final int end = (start + _searchPageSize).clamp(0, matched.length);
    return PagedResult<AnimeSummary>(
      items: matched.sublist(start, end),
      hasNextPage: end < matched.length,
    );
  }

  Future<List<AnimeSummary>> _search(String query) {
    final String key = query.toLowerCase();
    final Future<List<AnimeSummary>>? cached = _searchResults[key];
    if (cached != null) return cached;
    final Future<List<AnimeSummary>> future = _fetchSearch(query);
    _searchResults[key] = future;
    future.catchError((Object _) {
      _searchResults.remove(key);
      return const <AnimeSummary>[];
    });
    return future;
  }

  Future<List<AnimeSummary>> _fetchSearch(String query) async {
    final String text = await _fetch(
      'search_results.php',
      query: <String, String>{'q': query, 'ajax': '1'},
    );
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const UnexpectedFailure();
    }
    if (decoded is! Map) throw const UnexpectedFailure();
    final Object? results = decoded['results'];
    if (results is! Map) return const <AnimeSummary>[];
    final List<AnimeSummary> items = <AnimeSummary>[];
    final Set<String> seen = <String>{};
    void addList(Object? raw, {required bool movie}) {
      if (raw is! List) return;
      for (final Object? entry in raw) {
        if (entry is! Map) continue;
        final Map<String, Object?> map = entry.cast<String, Object?>();
        final String? id = map['id']?.toString().trim();
        final String title = _clean(map['title']?.toString() ?? '');
        if (id == null || id.isEmpty || title.isEmpty) continue;
        if (!seen.add('${movie ? 'm' : 's'}:$id')) continue;
        final String? subtitle = map['subtitle']?.toString().trim();
        items.add(
          _summary(
            key: id,
            title: title,
            cover: _absolute(map['image']?.toString()),
            movie: movie,
            alternativeTitle: subtitle == null || subtitle.isEmpty
                ? null
                : subtitle,
          ),
        );
      }
    }

    addList(results['series'], movie: false);
    addList(results['movies'], movie: true);

    final List<int> ranks = <int>[
      for (final AnimeSummary item in items) searchRank(item.title, query),
    ];
    final List<int> order = List<int>.generate(items.length, (int i) => i)
      ..sort((int a, int b) {
        final int byRank = ranks[b].compareTo(ranks[a]);
        return byRank != 0 ? byRank : a.compareTo(b);
      });
    return <AnimeSummary>[for (final int index in order) items[index]];
  }

  @override
  Future<AnimeDetails> getDetails(AnimeRef ref) async {
    final String key = ref.key.trim();
    if (key.isEmpty) throw const NotFoundFailure();
    final bool movie = _looksLikeMovie(ref.path);
    final String path = ref.path ?? (movie ? _moviePath(key) : _seriesPath(key));
    final String html = await _page(path);
    final String title = _titleOf(html);
    if (title.isEmpty) throw const NotFoundFailure();
    final String cover = _coverOf(html);
    final double? rating = _ratingOf(html);
    final String? synopsis = _synopsisOf(html);
    final AnimeType type = detectAnimeType(
      sourceType: movie ? AnimeType.movie : AnimeType.tv,
      title: title,
    );
    final int episodeCount = movie
        ? 1
        : _episodeCountOf(html) ?? _episodeIdsOf(html).length;
    final AnimeSummary summary = AnimeSummary(
      ref: AnimeRef(sourceId: id, key: key, path: path),
      title: title,
      coverUrl: cover,
      bannerUrl: cover,
      rating: rating,
      type: type,
      totalEpisodes: episodeCount == 0 ? null : episodeCount,
      dubbed: isDubbedTitle(title),
    );
    final List<AnimeSummary> related = movie
        ? const <AnimeSummary>[]
        : await _relatedSeasons(summary);
    return AnimeDetails(
      summary: summary,
      synopsis: synopsis,
      season: movie ? null : seasonLabelFromTitle(title),
      totalEpisodes: episodeCount == 0 ? null : episodeCount,
      related: related,
    );
  }

  String _titleOf(String html) {
    final RegExpMatch? heading = RegExp(
      r'<h1[^>]*class="[^"]*series-title[^"]*"[^>]*>(.*?)</h1>',
      dotAll: true,
    ).firstMatch(html);
    if (heading != null) {
      final String title = _clean(heading.group(1) ?? '');
      if (title.isNotEmpty) return title;
    }
    final RegExpMatch? og = RegExp(
      r'<meta\s+property="og:title"\s+content="([^"]*)"',
    ).firstMatch(html);
    if (og != null) {
      String title = _clean(og.group(1) ?? '');
      final int dash = title.indexOf(' - ');
      if (dash > 0) title = title.substring(0, dash).trim();
      if (title.isNotEmpty) return title;
    }
    final RegExpMatch? tag = RegExp(
      r'<title>(.*?)</title>',
      dotAll: true,
    ).firstMatch(html);
    return _clean(tag?.group(1) ?? '');
  }

  String _coverOf(String html) {
    final RegExpMatch? poster = RegExp(
      r'<div class="series-poster">\s*<img\s+src="([^"]+)"',
      dotAll: true,
    ).firstMatch(html);
    if (poster != null) {
      final String cover = _absolute(poster.group(1));
      if (cover.isNotEmpty) return cover;
    }
    final RegExpMatch? og = RegExp(
      r'<meta\s+property="og:image"\s+content="([^"]*)"',
    ).firstMatch(html);
    return _absolute(og?.group(1));
  }

  double? _ratingOf(String html) {
    final RegExpMatch? match = RegExp(
      r'id="score"[^>]*>\s*([0-9]+(?:\.[0-9]+)?)',
      dotAll: true,
    ).firstMatch(html);
    final double? raw = double.tryParse(match?.group(1) ?? '');
    if (raw == null || raw <= 0) return null;
    final double scaled = raw > 10
        ? raw / 10
        : (raw <= 5 ? raw * 2 : raw);
    return (scaled.clamp(0, 10) * 2).round() / 2;
  }

  String? _synopsisOf(String html) {
    final RegExpMatch? match = RegExp(
      r'id="descriptionText"[^>]*>(.*?)</div>',
      dotAll: true,
    ).firstMatch(html);
    if (match == null) return null;
    final String text = _clean(match.group(1) ?? '');
    return text.isEmpty ? null : text;
  }

  int? _episodeCountOf(String html) {
    final RegExpMatch? match = RegExp(
      r'class="episodes-count"[^>]*>\s*([0-9]+)\s*(?:حلقة|حلقه)',
    ).firstMatch(html);
    return int.tryParse(match?.group(1) ?? '');
  }

  Future<List<AnimeSummary>> _relatedSeasons(AnimeSummary summary) async {
    final String group = seriesGroupKey(summary.title);
    if (group.isEmpty) return const <AnimeSummary>[];
    final String query = parseTitle(summary.title).queryTitle.trim();
    if (query.isEmpty) return const <AnimeSummary>[];
    try {
      final List<AnimeSummary> found = await _search(query);
      final List<AnimeSummary> seasons = <AnimeSummary>[
        for (final AnimeSummary item in found)
          if (item.ref.key != summary.ref.key &&
              !_looksLikeMovie(item.ref.path) &&
              seriesGroupKey(item.title) == group)
            item,
      ];
      seasons.sort((a, b) {
        final int left =
            seasonNumberFromTitle(a.title) ?? 1000;
        final int right =
            seasonNumberFromTitle(b.title) ?? 1000;
        final int bySeason = left.compareTo(right);
        return bySeason != 0 ? bySeason : a.title.compareTo(b.title);
      });
      return seasons.take(12).toList(growable: false);
    } on Object catch (error) {
      _log('related', error);
      return const <AnimeSummary>[];
    }
  }

  List<String> _episodeIdsOf(String html) {
    final List<String> ids = <String>[];
    final Set<String> seen = <String>{};
    for (final RegExpMatch match in RegExp(
      r'<div class="episode-item[^"]*"[^>]*data-episode-id="(\d+)"',
    ).allMatches(html)) {
      final String id = match.group(1)!;
      if (seen.add(id)) ids.add(id);
    }
    return ids;
  }

  @override
  Future<List<Episode>> getEpisodes(AnimeRef ref) async {
    final String key = ref.key.trim();
    if (key.isEmpty) return const <Episode>[];
    final bool movie = _looksLikeMovie(ref.path);
    final String path = ref.path ?? (movie ? _moviePath(key) : _seriesPath(key));
    final String html = await _page(path);
    final String showTitle = _titleOf(html);
    if (movie) {
      return <Episode>[
        Episode(
          ref: EpisodeRef(
            sourceId: id,
            animeKey: key,
            animePath: path,
            key: path,
          ),
          number: 1,
          title: showTitle.isEmpty ? null : showTitle,
          thumbnailUrl: _coverOf(html),
        ),
      ];
    }
    final RegExp block = RegExp(
      r'<a\s+href="([^"]+\.html)(?:#[^"]*)?"\s+title="([^"]*)"[^>]*>\s*'
      r'<div class="episode-item[^"]*"\s+data-episode-id="(\d+)"[^>]*>'
      r'.*?<img\s+src="([^"]+)".*?<div class="cinema-title">([^<]*)</div>',
      dotAll: true,
    );
    final List<Episode> episodes = <Episode>[];
    final Set<String> seen = <String>{};
    for (final RegExpMatch match in block.allMatches(html)) {
      final String episodeId = match.group(3)!;
      if (!seen.add(episodeId)) continue;
      final String rawTitle = _clean(match.group(5) ?? '');
      final String ariaTitle = _clean(match.group(2) ?? '');
      final int number = resolveEpisodeNumber(
        title: rawTitle.isEmpty ? ariaTitle : rawTitle,
        key: episodeId,
        fallbackIndex: episodes.length + 1,
      );
      episodes.add(
        Episode(
          ref: EpisodeRef(
            sourceId: id,
            animeKey: key,
            animePath: path,
            key: _episodePath(key, episodeId),
          ),
          number: number,
          title: rawTitle.isEmpty ? null : rawTitle,
          thumbnailUrl: _absolute(match.group(4)),
        ),
      );
    }
    if (episodes.isNotEmpty) {
      episodes.sort((a, b) {
        final int byNumber = a.number.compareTo(b.number);
        if (byNumber != 0) return byNumber;
        return a.ref.key.compareTo(b.ref.key);
      });
      return episodes;
    }
    // Some pages list no episode grid: keep the page itself as the one entry
    // so playback can still start.
    return <Episode>[
      Episode(
        ref: EpisodeRef(
          sourceId: id,
          animeKey: key,
          animePath: path,
          key: path,
        ),
        number: 1,
        title: showTitle.isEmpty ? null : showTitle,
      ),
    ];
  }

  @override
  Future<List<VideoServer>> getServers(EpisodeRef ref) async {
    final String key = ref.key.trim();
    if (key.isEmpty || !key.endsWith('.html')) {
      throw const NoServersFailure();
    }
    final String html = await _fetch(key);
    final String? streamUrl = _videoUrlOf(html);
    if (streamUrl == null) throw const NoServersFailure();
    final Map<String, String> headers = <String, String>{
      'User-Agent': _userAgent,
      'Accept': 'video/*,*/*;q=0.8',
    };
    return <VideoServer>[
      VideoServer(
        streams: <VideoStream>[
          VideoStream(
            url: streamUrl,
            quality: 'auto',
            format: VideoFormat.fromUrl(streamUrl),
            headers: headers,
          ),
        ],
      ),
    ];
  }

  /// Reads the signed MP4 link out of the player script. The page may write it
  /// as one literal or join several literals; all of them are joined back.
  String? _videoUrlOf(String html) {
    final RegExpMatch? assignment = RegExp(
      r'const\s+videoSrc\s*=\s*(.*?);',
      dotAll: true,
    ).firstMatch(html);
    if (assignment == null) return null;
    final String expression = assignment.group(1) ?? '';
    final List<String> literals = <String>[
      for (final RegExpMatch literal in RegExp(
        r'''["']([^"']*)["']''',
      ).allMatches(expression))
        if ((literal.group(1) ?? '').isNotEmpty) _clean(literal.group(1)!),
    ];
    if (literals.isEmpty) return null;
    // The live script writes the whole link as the first literal and appends
    // a cache-buster after it. A split link keeps every literal joined.
    final String joined = literals.first.startsWith('http')
        ? literals.first.trim()
        : literals.join().trim();
    if (!joined.startsWith('http')) return null;
    final Uri? uri = Uri.tryParse(joined);
    if (uri == null || uri.host.isEmpty) return null;
    return joined;
  }

  void _log(String step, Object error) {
    if (!kDebugMode) return;
    debugPrint('[$_id:$step] ${error.runtimeType}');
  }
}

class _ListingPage {
  const _ListingPage({required this.items, required this.hasNext});
  final List<AnimeSummary> items;
  final bool hasNext;
}
