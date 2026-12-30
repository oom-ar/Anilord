import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
import 'package:anilord/core/sources/sources/cartoony_envelope.dart';
import 'package:anilord/core/sources/support/arabic_text.dart';
import 'package:anilord/core/sources/support/cover_placeholder.dart';
import 'package:anilord/core/sources/support/episode_number.dart';
import 'package:anilord/core/sources/support/json_x.dart';
import 'package:anilord/core/sources/support/search_match.dart';
import 'package:anilord/core/sources/support/source_http.dart';
import 'package:anilord/core/sources/support/title_normalization.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

typedef _PlaylistVariant = ({String quality, String url, int bandwidth});

/// One show row paired with its converted summary and sort fields.
class _ShowEntry {
  const _ShowEntry({
    required this.summary,
    required this.views,
    required this.createdAt,
  });

  final AnimeSummary summary;
  final int views;
  final DateTime? createdAt;
}

/// One detail response from `/api/v2/shows/{kind}/{id}`.
class _ShowPayload {
  const _ShowPayload({
    required this.kind,
    required this.show,
    required this.episodes,
    required this.related,
  });

  final String kind;
  final Map<String, dynamic> show;
  final List<Map<String, dynamic>> episodes;
  final List<Map<String, dynamic>> related;
}

/// The public cartoon catalogue behind the unified contract.
///
/// It joins the two public sections of the site (the main series list and the
/// SpaceToon list) into one catalogue. The site encrypts its list endpoints
/// and serves HLS streams; every call is isolated so a failure in one section
/// never hides the other.
class CartoonySource implements AnimeSource, NoLatestFeedSource {
  CartoonySource(
    this._dio, {
    List<String> bases = defaultBases,
    Map<String, String> headers = const <String, String>{},
  }) : _bases = bases.isEmpty ? List<String>.of(defaultBases) : List<String>.of(bases),
       _headers = Map<String, String>.unmodifiable(<String, String>{
         'X-Cartoony-Client': 'web-frontend-v1',
         'User-Agent': _desktopUserAgent,
         ...headers,
       }),
       _lastBase = bases.isEmpty ? defaultBases.first : bases.first;

  static const String _id = 'cartoony';

  /// The two public sections of the site.
  static const String _tg = 'tg';
  static const String _sp = 'sp';
  static const List<String> _kinds = <String>[_tg, _sp];

  /// Hosts used when the remote configuration does not name any.
  static const List<String> defaultBases = <String>['https://cartoony.net'];

  static const String _desktopUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

  static const int _pageSize = 30;
  static const int _featuredPageSize = 24;
  static const int _detailCacheLimit = 40;

  final Dio _dio;

  /// Host order: the configured base first, then its mirrors. The host that
  /// answered last moves to the front for every following request.
  final List<String> _bases;
  final Map<String, String> _headers;

  /// Host that answered the last request; its referer is required by the
  /// stream host before it serves playlists or segments.
  String _lastBase;

  final Map<String, List<Map<String, dynamic>>> _shows =
      <String, List<Map<String, dynamic>>>{};
  final Map<String, Future<List<Map<String, dynamic>>>> _pending =
      <String, Future<List<Map<String, dynamic>>>>{};
  List<_ShowEntry>? _entries;

  bool _diskChecked = false;
  Future<void>? _diskPending;
  bool _refreshStarted = false;

  final Map<String, Future<_ShowPayload>> _detailPending =
      <String, Future<_ShowPayload>>{};
  final Map<String, _ShowPayload> _details = <String, _ShowPayload>{};

  @override
  String get id => _id;

  /// Placeholder fragments served by this catalogue instead of episode art.
  static const List<String> _episodePlaceholders = <String>[
    'thumbnails/default',
    'thumbnails/blank',
    'thumbnails/no-thumb',
    'thumbnails/nothumb',
  ];

  @override
  FilterCapabilities get filterCapabilities => const FilterCapabilities.none();

  @override
  bool isRealCover(String? url) {
    final String clean = url?.trim() ?? '';
    if (clean.isEmpty) return false;
    final String lower = clean.toLowerCase();
    for (final String pattern in _episodePlaceholders) {
      if (lower.contains(pattern)) return false;
    }
    return !CoverPlaceholderDetector.instance.isKnownBad(clean, sourceId: id);
  }

  String _encodeKey(String kind, int showId) => '$kind:$showId';

  ({String kind, int id})? _parseKey(String key) {
    final int index = key.indexOf(':');
    if (index <= 0) return null;
    final String kind = key.substring(0, index);
    if (kind != _tg && kind != _sp) return null;
    final int? id = int.tryParse(key.substring(index + 1));
    if (id == null || id <= 0) return null;
    return (kind: kind, id: id);
  }

  /// The newest-episodes screen stays with the anime catalogue only. This
  /// source still appears in the hero, search, details and recommendations.
  @override
  Future<PagedResult<LatestEpisode>> getLatestEpisodes(int page) async =>
      const PagedResult<LatestEpisode>.empty();

  @override
  Future<PagedResult<AnimeSummary>> getFeatured(int page) async {
    final List<_ShowEntry> entries = await _catalogue();
    final List<_ShowEntry> sorted = List<_ShowEntry>.of(entries)
      ..sort((a, b) {
        final int byViews = b.views.compareTo(a.views);
        if (byViews != 0) return byViews;
        final int byRating = (b.summary.rating ?? 0).compareTo(
          a.summary.rating ?? 0,
        );
        if (byRating != 0) return byRating;
        return a.summary.title.compareTo(b.summary.title);
      });
    return _page(sorted, page, _featuredPageSize);
  }

  @override
  Future<PagedResult<AnimeSummary>> search(
    String query,
    AnimeFilters filters,
    int page,
  ) async {
    final List<_ShowEntry> entries = await _catalogue();
    final String trimmed = query.trim();
    final List<_ShowEntry> matched = <_ShowEntry>[
      for (final _ShowEntry entry in entries)
        if ((trimmed.isEmpty || matchesSearch(_searchText(entry), trimmed)) &&
            filters.matches(entry.summary, filterCapabilities))
          entry,
    ];
    if (trimmed.isNotEmpty) {
      final Map<String, int> ranks = <String, int>{
        for (final _ShowEntry entry in matched)
          entry.summary.ref.opaque: _relevance(entry, trimmed),
      };
      final Map<String, int> order = <String, int>{
        for (int i = 0; i < matched.length; i++)
          matched[i].summary.ref.opaque: i,
      };
      matched.sort((a, b) {
        final int byRank = ranks[b.summary.ref.opaque]!.compareTo(
          ranks[a.summary.ref.opaque]!,
        );
        if (byRank != 0) return byRank;
        final int byViews = b.views.compareTo(a.views);
        if (byViews != 0) return byViews;
        return order[a.summary.ref.opaque]!.compareTo(
          order[b.summary.ref.opaque]!,
        );
      });
    } else {
      matched.sort((a, b) => _compareSort(a, b, filters.sort));
    }
    return _page(matched, page, _pageSize);
  }

  String _searchText(_ShowEntry entry) {
    final AnimeSummary summary = entry.summary;
    return <String>[
      summary.title,
      summary.alternativeTitle ?? '',
      ...summary.genres,
    ].join(' ');
  }

  int _relevance(_ShowEntry entry, String query) {
    final AnimeSummary summary = entry.summary;
    int rank = searchRank(summary.title, query);
    final String? alternative = summary.alternativeTitle;
    if (alternative != null && alternative.isNotEmpty) {
      final int other = searchRank(alternative, query);
      if (other > rank) rank = other;
    }
    return rank;
  }

  int _compareSort(_ShowEntry a, _ShowEntry b, AnimeSort sort) {
    switch (sort) {
      case AnimeSort.newest:
        final DateTime? left = a.createdAt;
        final DateTime? right = b.createdAt;
        if (left != null && right != null) {
          final int byDate = right.compareTo(left);
          if (byDate != 0) return byDate;
        } else if (left != null) {
          return -1;
        } else if (right != null) {
          return 1;
        }
        return a.summary.title.compareTo(b.summary.title);
      case AnimeSort.topRated:
        final int byRating = (b.summary.rating ?? 0).compareTo(
          a.summary.rating ?? 0,
        );
        if (byRating != 0) return byRating;
        return b.views.compareTo(a.views);
      case AnimeSort.alphabetical:
        return a.summary.title.compareTo(b.summary.title);
    }
  }

  PagedResult<AnimeSummary> _page(
    List<_ShowEntry> entries,
    int page,
    int pageSize,
  ) {
    final int start = page * pageSize;
    if (start >= entries.length) {
      return const PagedResult<AnimeSummary>.empty();
    }
    final int end = (start + pageSize).clamp(0, entries.length);
    return PagedResult<AnimeSummary>(
      items: <AnimeSummary>[
        for (final _ShowEntry entry in entries.sublist(start, end))
          entry.summary,
      ],
      hasNextPage: end < entries.length,
    );
  }

  @override
  Future<AnimeDetails> getDetails(AnimeRef ref) async {
    final ({String kind, int id})? parsed = _parseKey(ref.key);
    if (parsed == null) throw const NotFoundFailure();
    final _ShowPayload payload = await _detail(parsed.kind, parsed.id);
    final Map<String, dynamic> show = payload.show;
    final String kind = parsed.kind;
    final AnimeSummary summary = _mapShow(kind, show);
    final Map<String, String> tech = kind == _tg
        ? _parseTechnical(show.str('description_technical'))
        : const <String, String>{};
    final String? synopsis = cleanHtml(
      show.str('description') ?? show.str('pref'),
    );
    final String? studio = _field(
      tech['انتاج شركة'] ?? tech['إنتاج شركة'] ?? show.str('studio'),
    );
    final Duration? duration = _durationOf(kind, show, tech);
    final List<AnimeSummary> related = <AnimeSummary>[];
    final Set<String> seen = <String>{summary.ref.opaque};
    for (final Map<String, dynamic> row in payload.related) {
      final AnimeSummary? item = _mapRelated(row);
      if (item == null || !seen.add(item.ref.opaque)) continue;
      related.add(item);
      if (related.length >= 12) break;
    }
    return AnimeDetails(
      summary: summary,
      synopsis: synopsis,
      studio: studio,
      season: seasonLabelFromTitle(summary.title),
      episodeDuration: duration,
      totalEpisodes: summary.totalEpisodes ??
          (payload.episodes.isEmpty ? null : payload.episodes.length),
      related: related,
    );
  }

  @override
  Future<List<Episode>> getEpisodes(AnimeRef ref) async {
    final ({String kind, int id})? parsed = _parseKey(ref.key);
    if (parsed == null) return const <Episode>[];
    final _ShowPayload payload = await _detail(parsed.kind, parsed.id);
    final String kind = parsed.kind;
    final AnimeSummary summary = _mapShow(kind, payload.show);
    final List<({Episode episode, int seasonRank, int order})> rows =
        <({Episode episode, int seasonRank, int order})>[];
    for (int index = 0; index < payload.episodes.length; index++) {
      final Map<String, dynamic> map = payload.episodes[index];
      final String? rawTitle = kind == _sp
          ? (map.str('pref') ?? map.str('title') ?? map.str('name'))
          : (map.str('title') ?? map.str('name'));
      final String? episodeKey = kind == _sp
          ? (map.str('slug') ??
                map.str('episode_slug') ??
                map.str('id') ??
                map.integer('id')?.toString())
          : (map.str('id') ?? map.integer('id')?.toString());
      if (episodeKey == null) continue;
      final String? seasonLabel = kind == _sp ? map.str('season') : null;
      final String? title = seasonLabel != null && rawTitle != null
          ? '$seasonLabel · $rawTitle'
          : rawTitle;
      final int number = resolveEpisodeNumber(
        declared: kind == _sp
            ? (map.integer('number') ?? map.integer('order_id'))
            : (map.integer('order_id') ?? map.integer('number')),
        title: rawTitle,
        key: episodeKey,
        fallbackIndex: index + 1,
      );
      final String thumbnail = kind == _sp
          ? (_mediaUrl(map.str('cover_full_path'), 'thumbnails') ??
                summary.coverUrl)
          : (_mediaUrl(
                  map.str('thumbnail') ??
                      map.str('thumb') ??
                      map.str('cover'),
                  'thumbnails',
                ) ??
                summary.coverUrl);
      final int? seconds = map.integer('duration');
      final DateTime? releasedAt = _parseDate(
        map['created_at'] ?? map['publish_date'] ?? map['date'],
      );
      rows.add((
        episode: Episode(
          ref: EpisodeRef(
            sourceId: _id,
            animeKey: ref.key,
            animePath: ref.path,
            key: episodeKey,
          ),
          number: number,
          title: title,
          thumbnailUrl: thumbnail,
          duration: seconds != null && seconds > 0
              ? Duration(seconds: seconds)
              : null,
          releasedAt: releasedAt,
          introStartSeconds:
              map.integer('intro_start') ?? map.integer('opening_start'),
          introEndSeconds:
              map.integer('intro_end') ?? map.integer('opening_end'),
        ),
        seasonRank: _seasonRank(map['season'], index),
        order: map.integer('order_id') ?? number,
      ));
    }
    rows.sort((a, b) {
      final int bySeason = a.seasonRank.compareTo(b.seasonRank);
      if (bySeason != 0) return bySeason;
      final int byNumber = a.episode.number.compareTo(b.episode.number);
      if (byNumber != 0) return byNumber;
      final int byOrder = a.order.compareTo(b.order);
      if (byOrder != 0) return byOrder;
      return a.episode.ref.key.compareTo(b.episode.ref.key);
    });
    return <Episode>[for (final row in rows) row.episode];
  }

  @override
  Future<List<VideoServer>> getServers(EpisodeRef ref) async {
    final ({String kind, int id})? parsed = _parseKey(ref.animeKey);
    if (parsed == null) throw const NoServersFailure();
    final String kind = parsed.kind;
    final String link;
    if (kind == _tg) {
      final Object? payload = await _request(
        '/api/episode?episodeId=${Uri.encodeQueryComponent(ref.key)}'
        '&showId=${parsed.id}',
      );
      if (payload is! Map) throw const NoServersFailure();
      final String? stream = payload.cast<String, dynamic>().str('streamUrl');
      if (stream == null || !stream.startsWith('http')) {
        throw const NoServersFailure();
      }
      link = _withCacheBypass(stream);
    } else {
      final Object? payload = await _request(
        '/api/sp/episode/link',
        body: <String, dynamic>{'episodeId': ref.key},
      );
      if (payload is! Map) throw const NoServersFailure();
      final Map<String, dynamic> map = payload.cast<String, dynamic>();
      if (map['success'] == false) throw const NoServersFailure();
      final String? stream = map.str('link') ?? map.str('streamUrl');
      if (stream == null || !stream.startsWith('http')) {
        throw const NoServersFailure();
      }
      link = stream;
    }

    final Map<String, String> headers = _streamHeaders();
    final String quality = _declaredQuality(kind, parsed.id);
    final List<_PlaylistVariant> variants = await _playlistVariants(
      link,
      headers: headers,
      fallbackQuality: quality,
    ).timeout(
      // The server list has a short deadline of its own; a slow ladder read
      // falls back to the announced link instead of hiding every server.
      const Duration(seconds: 3),
      onTimeout: () => const <_PlaylistVariant>[],
    );
    if (variants.isNotEmpty) {
      final List<_PlaylistVariant> sorted = List<_PlaylistVariant>.of(variants)
        ..sort((a, b) {
          final int byQuality = VideoStream.rankOf(
            b.quality,
          ).compareTo(VideoStream.rankOf(a.quality));
          return byQuality != 0
              ? byQuality
              : b.bandwidth.compareTo(a.bandwidth);
        });
      return <VideoServer>[
        for (final _PlaylistVariant variant in sorted)
          VideoServer(
            streams: <VideoStream>[
              VideoStream(
                url: variant.url,
                quality: variant.quality,
                format: VideoFormat.hls,
                headers: headers,
                bandwidthBps: variant.bandwidth,
              ),
            ],
          ),
      ];
    }
    return <VideoServer>[
      VideoServer(
        streams: <VideoStream>[
          VideoStream(
            url: link,
            quality: quality,
            format: VideoFormat.fromUrl(link),
            headers: headers,
          ),
        ],
      ),
    ];
  }

  /// Headers the stream host accepts. They mirror a browser playing the
  /// work from the site: the same origin, a phone user agent and the fetch
  /// hints, so the stream host does not treat the request as a bot.
  Map<String, String> _streamHeaders() {
    final String base = _lastBase.isNotEmpty ? _lastBase : _bases.first;
    return <String, String>{
      ..._headers,
      'User-Agent': kSourceUserAgent,
      'Accept': '*/*',
      'Accept-Language': 'ar',
      'Referer': '$base/',
      'Origin': base,
      'Sec-Fetch-Dest': 'video',
      'Sec-Fetch-Mode': 'cors',
      'Sec-Fetch-Site': 'cross-site',
    };
  }

  static String _withCacheBypass(String url) {
    if (RegExp(r'[?&]cache=bypass(&|$)').hasMatch(url)) return url;
    return '$url${url.contains('?') ? '&' : '?'}cache=bypass';
  }

  /// Reads the quality ladder published by the stream host.
  Future<List<_PlaylistVariant>> _playlistVariants(
    String playlistUrl, {
    required Map<String, String> headers,
    required String fallbackQuality,
  }) async {
    try {
      final Response<String> response = await _dio.get<String>(
        playlistUrl,
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: true,
          maxRedirects: 5,
          receiveTimeout: const Duration(seconds: 3),
          sendTimeout: const Duration(seconds: 3),
          headers: headers,
          validateStatus: (int? status) => status != null && status < 500,
        ),
      );
      final String? text = response.data;
      if (response.statusCode != 200 ||
          text == null ||
          !text.contains('#EXTM3U') ||
          !text.contains('#EXT-X-STREAM-INF')) {
        return const <_PlaylistVariant>[];
      }
      final Uri? base = Uri.tryParse(playlistUrl);
      if (base == null) return const <_PlaylistVariant>[];
      final List<_PlaylistVariant> variants = <_PlaylistVariant>[];
      final Set<String> seen = <String>{};
      String? pending;
      for (final String rawLine in text.split('\n')) {
        final String line = rawLine.trim();
        if (line.isEmpty) continue;
        if (line.startsWith('#EXT-X-STREAM-INF')) {
          pending = line;
        } else if (!line.startsWith('#') && pending != null) {
          final String tag = pending;
          pending = null;
          final String url = base.resolve(line).toString();
          final int bandwidth = _bandwidthOf(tag);
          final String quality = _qualityLabel(
            tag,
            fallback: _qualityForPath(url) ?? fallbackQuality,
          );
          if (!seen.add('$quality|$url')) continue;
          variants.add((quality: quality, url: url, bandwidth: bandwidth));
        }
      }
      return variants;
    } on Object catch (error) {
      _log('ladder', error);
      return const <_PlaylistVariant>[];
    }
  }

  static int _bandwidthOf(String tag) {
    final String? raw = RegExp(
      r'BANDWIDTH=(\d+)',
    ).firstMatch(tag)?.group(1);
    return int.tryParse(raw ?? '') ?? 0;
  }

  static String? _qualityForPath(String url) {
    final String lower = Uri.tryParse(url)?.path.toLowerCase() ?? '';
    final RegExpMatch? match = RegExp(r'(\d{3,4})p').firstMatch(lower);
    if (match == null) return null;
    final int height = int.tryParse(match.group(1)!) ?? 0;
    return height >= 144 ? '${height}p' : null;
  }

  String _qualityLabel(String tag, {String? fallback}) {
    final String? resolution = RegExp(
      r'RESOLUTION=\d+x(\d+)',
      caseSensitive: false,
    ).firstMatch(tag)?.group(1);
    final int height = int.tryParse(resolution ?? '') ?? 0;
    if (height > 0) return '${height}p';
    final String? name = RegExp(
      r'NAME="([^"]+)"',
    ).firstMatch(tag)?.group(1)?.trim();
    if (name != null && name.isNotEmpty) {
      final String normalized = normalizedQualityLabel(name);
      if (normalized.isNotEmpty) return normalized;
    }
    final int bandwidth = _bandwidthOf(tag);
    if (bandwidth > 0) return '${(bandwidth / 1000).round()} kbps';
    final String? real = fallback?.trim();
    if (real != null && real.isNotEmpty && real != '—') return real;
    return 'auto';
  }

  String _declaredQuality(String kind, int showId) {
    String? quality;
    final List<Map<String, dynamic>>? rows = _shows[kind];
    if (rows != null) {
      for (final Map<String, dynamic> row in rows) {
        if (row.integer('id') != showId) continue;
        quality = row.str('quality');
        if (quality == null && kind == _tg) {
          quality = _parseTechnical(row.str('description_technical'))['الجودة'];
        }
        break;
      }
    }
    if (quality == null) {
      final _ShowPayload? detail = _details['$kind:$showId'];
      if (detail != null) {
        quality = detail.show.str('quality');
        if (quality == null && kind == _tg) {
          quality = _parseTechnical(
            detail.show.str('description_technical'),
          )['الجودة'];
        }
      }
    }
    final String clean = quality?.trim() ?? '';
    if (clean.isEmpty || clean == '—') return 'auto';
    return clean;
  }

  Future<List<_ShowEntry>> _catalogue() async {
    final List<_ShowEntry>? cached = _entries;
    if (cached != null) return cached;
    await _ensureDiskLoaded();
    final bool hadAny = _shows.isNotEmpty;
    final List<String> missing = <String>[
      for (final String kind in _kinds)
        if (_shows[kind] == null) kind,
    ];
    if (missing.isNotEmpty) {
      final List<Object?> errors = await Future.wait<Object?>(
        missing.map(_tryKind),
      ).timeout(
        Duration(seconds: hadAny ? 2 : 4),
        onTimeout: () => const <Object?>[],
      );
      if (_shows.isEmpty) {
        final Object? first = errors.whereType<Object>().firstOrNull;
        if (first != null) throw first;
        throw const NetworkFailure();
      }
    }
    final List<_ShowEntry> entries = <_ShowEntry>[];
    for (final String kind in _kinds) {
      final List<Map<String, dynamic>>? rows = _shows[kind];
      if (rows == null) continue;
      for (final Map<String, dynamic> row in rows) {
        try {
          entries.add(_entryOf(kind, row));
        } on Object {
          // One malformed row never hides the rest of the catalogue.
        }
      }
    }
    if (entries.isEmpty && missing.isNotEmpty) {
      throw const NetworkFailure();
    }
    final List<_ShowEntry> result = List<_ShowEntry>.unmodifiable(entries);
    if (_shows[_tg] != null && _shows[_sp] != null) {
      _entries = result;
    }
    return result;
  }

  Future<Object?> _tryKind(String kind) async {
    try {
      await _kindShows(kind);
      return null;
    } on Object catch (error) {
      return error;
    }
  }

  Future<List<Map<String, dynamic>>> _kindShows(String kind) {
    final List<Map<String, dynamic>>? cached = _shows[kind];
    if (cached != null) return Future<List<Map<String, dynamic>>>.value(cached);
    final Future<List<Map<String, dynamic>>>? pending = _pending[kind];
    if (pending != null) return pending;
    final Future<List<Map<String, dynamic>>> future = _loadKind(kind);
    _pending[kind] = future;
    return future
        .then((List<Map<String, dynamic>> rows) {
          _shows[kind] = rows;
          _entries = null;
          if (_shows.isNotEmpty) unawaited(_writeCache());
          return rows;
        })
        .whenComplete(() => _pending.remove(kind));
  }

  Future<List<Map<String, dynamic>>> _loadKind(String kind) async {
    final Object? raw = await _request(
      kind == _tg ? '/api/tvshows' : '/api/sp/tvshows',
    );
    final List<Map<String, dynamic>> rows = _asList(raw)
        .where((Map<String, dynamic> row) => _titleOf(kind, row).isNotEmpty)
        .toList(growable: false);
    if (rows.isEmpty) throw const NotFoundFailure();
    return rows;
  }

  _ShowEntry _entryOf(String kind, Map<String, dynamic> row) {
    return _ShowEntry(
      summary: _mapShow(kind, row),
      views: row.integer('views') ?? 0,
      createdAt: _parseDate(row['created_at'] ?? row['updated_at']),
    );
  }

  AnimeSummary _mapShow(String kind, Map<String, dynamic> show) {
    final int? showId = show.integer('id');
    if (showId == null) throw const NotFoundFailure();
    final String key = _encodeKey(kind, showId);
    final String title = _titleOf(kind, show);
    final Map<String, String> tech = kind == _tg
        ? _parseTechnical(show.str('description_technical'))
        : const <String, String>{};
    final bool isMovie = kind == _sp
        ? _isMovieFlag(show['is_movie'])
        : (show.str('category')?.contains('فيلم') ?? false);
    final AnimeType sourceType = isMovie
        ? AnimeType.movie
        : (kind == _sp ||
              (show.str('category')?.contains('مسلسل') ?? false))
        ? AnimeType.tv
        : AnimeType.unknown;
    final String? category = show.str('category');
    final bool dubbed = (category?.contains('مدبلج') ?? false) ||
        tech.entries.any(
          (MapEntry<String, String> entry) =>
              entry.key.contains('الدوبلاج') ||
              entry.key.contains('الدبلجة'),
        ) ||
        isDubbedTitle(title);
    final AnimeStatus status = kind == _sp
        ? (show.integer('is_completed') == 1
              ? AnimeStatus.completed
              : AnimeStatus.ongoing)
        : AnimeStatus.fromRaw(show.str('status'));
    final String? cover = _mediaUrl(
      kind == _sp
          ? (show.str('cover_full_path') ?? show.str('poster_cover'))
          : (show.str('poster_cover') ?? show.str('cover_full_path')),
      'posters',
    );
    final String? banner = _mediaUrl(
      kind == _sp
          ? (show.str('trailer_cover_full_path') ??
                show.str('poster_banner_large') ??
                show.str('poster_banner'))
          : (show.str('poster_banner_large') ?? show.str('poster_banner')),
      'posters',
    );
    final List<String> genres = kind == _tg
        ? _splitValues(tech['نوع المسلسل'] ?? tech['نوع الفيلم'])
        : _spGenres(show);
    final int? episodes = _totalEpisodes(kind, show, tech);
    return AnimeSummary(
      ref: AnimeRef(sourceId: id, key: key, path: key),
      title: title,
      alternativeTitle:
          show.str('english_title') ??
          show.str('title_en') ??
          show.str('english_name'),
      coverUrl: cover ?? '',
      bannerUrl: banner ?? cover,
      genres: genres,
      rating: _normalizeRating(show.dbl('rating')),
      status: status,
      type: detectAnimeType(sourceType: sourceType, title: title),
      year: _yearOf(kind, show, tech),
      totalEpisodes: episodes,
      dubbed: dubbed,
    );
  }

  String _titleOf(String kind, Map<String, dynamic> row) {
    final String? raw = kind == _sp
        ? (row.str('name') ?? row.str('title'))
        : (row.str('title') ?? row.str('name'));
    return raw ?? '';
  }

  List<String> _spGenres(Map<String, dynamic> show) {
    final Set<String> values = <String>{};
    for (final Object? raw in <Object?>[
      show['tags'],
      show['planets'],
      show['planet_name'],
    ]) {
      values.addAll(_splitAny(raw));
    }
    return values.toList(growable: false);
  }

  /// Splits a comma-separated text or a list of labels into clean values.
  static List<String> _splitAny(Object? raw) {
    if (raw is String) return _splitValues(raw);
    if (raw is List) {
      final Set<String> values = <String>{};
      for (final Object? item in raw) {
        if (item == null) continue;
        values.addAll(_splitValues(item.toString()));
      }
      return values.toList(growable: false);
    }
    return const <String>[];
  }

  /// Season order for sorting: numeric seasons first, then Arabic ordinals
  /// ("الجزء الأول" …), then source order for unknown labels.
  static int _seasonRank(Object? raw, int fallbackIndex) {
    if (raw == null) return 0;
    final int? number = _asInt(raw);
    if (number != null) return number;
    final String text = raw
        .toString()
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا');
    const List<String> ordinals = <String>[
      'الثاني عشر',
      'الحادي عشر',
      'العاشر',
      'التاسع',
      'الثامن',
      'السابع',
      'السادس',
      'الخامس',
      'الرابع',
      'الثالث',
      'الثاني',
      'الاول',
    ];
    for (int index = 0; index < ordinals.length; index++) {
      if (text.contains(ordinals[index])) return ordinals.length - index;
    }
    return 1000 + fallbackIndex;
  }

  static List<String> _splitValues(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const <String>[];
    final Set<String> values = <String>{};
    for (final String part in raw.split(RegExp(r'[,،/|\t]+'))) {
      final String? value = _field(part);
      if (value != null) values.add(value);
    }
    return values.toList(growable: false);
  }

  /// A text field from the source with the placeholders removed: empty,
  /// `undefined`, `null`, `0`, and the source's own «غير معروف» / «unknown».
  static String? _field(String? raw) {
    final String? value = cleanSourceText(raw);
    if (value == null) return null;
    final String folded = value.toLowerCase();
    if (folded == 'غير معروف' || folded == 'unknown' || folded == 'بدون') {
      return null;
    }
    return value;
  }

  static Map<String, String> _parseTechnical(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const <String, String>{};
    final Map<String, String> values = <String, String>{};
    for (final String line in raw.split(RegExp(r'[\r\n]+'))) {
      final String text = line.trim();
      if (text.isEmpty) continue;
      final int colon = text.indexOf(':');
      if (colon <= 0) continue;
      final String key = text.substring(0, colon).trim();
      final String value = text.substring(colon + 1).trim();
      if (key.isNotEmpty && value.isNotEmpty) values[key] = value;
    }
    return values;
  }

  static int? _totalEpisodes(
    String kind,
    Map<String, dynamic> show,
    Map<String, String> tech,
  ) {
    int? value;
    if (kind == _sp) {
      value = show.integer('ep_count');
    } else {
      value =
          show.integer('episodes_count_real') ??
          _firstInt(show.str('episodes_count')) ??
          _firstInt(tech['عدد الحلقات']);
    }
    if (value == null || value <= 0) return null;
    return value;
  }

  static int? _yearOf(
    String kind,
    Map<String, dynamic> show,
    Map<String, String> tech,
  ) {
    final String? raw =
        show.str('release_year') ?? (kind == _tg ? tech['سنة الإنتاج والعرض'] : null);
    final RegExpMatch? match = RegExp(
      r'(?:19|20)\d{2}',
    ).firstMatch(normalizeDigits(raw ?? ''));
    if (match != null) {
      final int? year = int.tryParse(match.group(0)!);
      if (year != null && year >= 1900 && year <= 2100) return year;
    }
    final RegExpMatch? titleMatch = RegExp(
      r'(?:19|20)\d{2}',
    ).firstMatch(normalizeDigits(show.str('name') ?? show.str('title') ?? ''));
    if (titleMatch != null) {
      final int? year = int.tryParse(titleMatch.group(0)!);
      if (year != null && year >= 1900 && year <= 2100) return year;
    }
    return null;
  }

  static Duration? _durationOf(
    String kind,
    Map<String, dynamic> show,
    Map<String, String> tech,
  ) {
    if (kind == _sp) {
      final int? seconds = show.integer('ep_duration');
      if (seconds != null && seconds > 0) return Duration(seconds: seconds);
      return null;
    }
    final String? raw = tech['مدة الحلقة'] ?? tech['مدة الفيلم'];
    final int? minutes = _firstInt(raw);
    if (minutes == null || minutes <= 0) return null;
    return Duration(minutes: minutes);
  }

  static int? _firstInt(String? raw) {
    if (raw == null) return null;
    final RegExpMatch? match = RegExp(r'\d+').firstMatch(normalizeDigits(raw));
    if (match == null) return null;
    return int.tryParse(match.group(0)!);
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static bool _isMovieFlag(Object? raw) {
    if (raw is bool) return raw;
    if (raw is num) return raw.toInt() == 1;
    if (raw is String) {
      final String value = raw.trim().toLowerCase();
      return value == '1' || value == 'true';
    }
    return false;
  }

  static double? _normalizeRating(double? rating) {
    if (rating == null || rating <= 0) return null;
    double value = rating;
    if (rating > 10) {
      value = rating / 10;
    } else if (rating <= 5) {
      value = rating * 2;
    }
    return (value.clamp(0, 10) * 2).round() / 2;
  }

  static DateTime? _parseDate(Object? value) {
    if (value == null) return null;
    if (value is num) {
      final int number = value.toInt();
      if (number <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(
        number > 100000000000 ? number : number * 1000,
      );
    }
    if (value is String) {
      final String text = value.trim();
      if (text.isEmpty) return null;
      final int? number = int.tryParse(text);
      if (number != null && number > 100000000) return _parseDate(number);
      return DateTime.tryParse(text);
    }
    if (value is Map) {
      final Map<String, dynamic> map = value.cast<String, dynamic>();
      for (final String key in <String>['seconds', '_seconds', 'date']) {
        final DateTime? parsed = _parseDate(map[key]);
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  AnimeSummary? _mapRelated(Map<String, dynamic> rel) {
    final int? showId = rel.integer('id');
    if (showId == null) return null;
    final String kind = rel.str('s') ?? _tg;
    if (kind != _tg && kind != _sp) return null;
    final String title = _titleOf(kind, rel);
    if (title.isEmpty) return null;
    final String key = _encodeKey(kind, showId);
    final String? category = rel.str('category');
    final bool isMovie = kind == _sp
        ? _isMovieFlag(rel['is_movie'])
        : (category?.contains('فيلم') ?? false);
    final AnimeType sourceType = isMovie
        ? AnimeType.movie
        : (kind == _sp ||
              (category?.contains('مسلسل') ?? false))
        ? AnimeType.tv
        : AnimeType.unknown;
    final String? cover = _mediaUrl(
      rel.str('img') ??
          rel.str('cover_full_path') ??
          rel.str('poster_cover'),
      'posters',
    );
    final int? year = _yearOf(kind, rel, const <String, String>{});
    final int? episodes =
        rel.integer('episodes_count_real') ??
        _firstInt(rel.str('eps')) ??
        rel.integer('ep_count');
    return AnimeSummary(
      ref: AnimeRef(sourceId: id, key: key, path: key),
      title: title,
      coverUrl: cover ?? '',
      bannerUrl: cover,
      genres: kind == _sp ? _spGenres(rel) : const <String>[],
      status: AnimeStatus.unknown,
      type: detectAnimeType(sourceType: sourceType, title: title),
      year: year,
      totalEpisodes: episodes != null && episodes > 0 ? episodes : null,
      dubbed: (category?.contains('مدبلج') ?? false) || isDubbedTitle(title),
    );
  }

  String? _mediaUrl(String? name, String folder) {
    if (name == null) return null;
    final String value = name.trim();
    if (value.isEmpty) return null;
    final String base = _lastBase.isNotEmpty ? _lastBase : _bases.first;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    if (value.startsWith('/')) return '$base$value';
    if (value.startsWith('assets/')) return '$base/$value';
    return '$base/assets/img/$folder/$value';
  }

  Future<_ShowPayload> _detail(String kind, int showId) {
    final String key = '$kind:$showId';
    final _ShowPayload? cached = _details[key];
    if (cached != null) return Future<_ShowPayload>.value(cached);
    final Future<_ShowPayload>? pending = _detailPending[key];
    if (pending != null) return pending;
    final Future<_ShowPayload> future = _loadDetail(kind, showId);
    _detailPending[key] = future;
    return future
        .then((_ShowPayload payload) {
          _details[key] = payload;
          while (_details.length > _detailCacheLimit) {
            _details.remove(_details.keys.first);
          }
          return payload;
        })
        .whenComplete(() => _detailPending.remove(key));
  }

  Future<_ShowPayload> _loadDetail(String kind, int showId) async {
    final Object? raw = await _request('/api/v2/shows/$kind/$showId');
    if (raw is! Map) throw const NotFoundFailure();
    final Map<String, dynamic> map = raw.cast<String, dynamic>();
    final Map<String, dynamic>? show = map.obj('show');
    if (show == null) throw const NotFoundFailure();
    final List<Map<String, dynamic>> episodes = <Map<String, dynamic>>[
      for (final Object? item in map.list('episodes'))
        if (item is Map) item.cast<String, dynamic>(),
    ];
    final List<Map<String, dynamic>> related = <Map<String, dynamic>>[
      for (final Object? item in map.list('related'))
        if (item is Map) item.cast<String, dynamic>(),
    ];
    return _ShowPayload(
      kind: kind,
      show: show,
      episodes: episodes,
      related: related,
    );
  }

  Future<void> _ensureDiskLoaded() {
    if (_diskChecked) return Future<void>.value();
    return _diskPending ??= _loadDisk().whenComplete(() {
      _diskChecked = true;
      _diskPending = null;
    });
  }

  Future<File?> _cacheFile() async {
    try {
      final Directory directory = await getApplicationSupportDirectory();
      return File('${directory.path}/cartoony_catalogue.json');
    } on Object {
      return null;
    }
  }

  Future<void> _loadDisk() async {
    try {
      final File? file = await _cacheFile();
      if (file == null || !await file.exists()) return;
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return;
      final Map<String, dynamic> map = decoded.cast<String, dynamic>();
      final DateTime? fetchedAt = _parseDate(map['fetchedAt']);
      bool loaded = false;
      for (final String kind in _kinds) {
        final List<Map<String, dynamic>> rows = _asList(map[kind]);
        if (rows.isNotEmpty) {
          _shows[kind] = rows;
          loaded = true;
        }
      }
      if (!loaded) return;
      _entries = null;
      final bool stale =
          fetchedAt == null ||
          DateTime.now().difference(fetchedAt) > const Duration(hours: 24);
      if (stale) unawaited(_refreshStale());
    } on Object {
      // A missing or corrupt cache only costs a request.
    }
  }

  Future<void> _refreshStale() async {
    if (_refreshStarted) return;
    _refreshStarted = true;
    try {
      for (final String kind in _kinds) {
        if (_pending.containsKey(kind)) continue;
        final List<Map<String, dynamic>> rows = await _loadKind(kind);
        _shows[kind] = rows;
        _entries = null;
      }
      if (_shows.isNotEmpty) await _writeCache();
    } on Object {
      // The cached copy stays in use.
    } finally {
      _refreshStarted = false;
    }
  }

  Future<void> _writeCache() async {
    try {
      final File? file = await _cacheFile();
      if (file == null) return;
      final Map<String, Object?> data = <String, Object?>{
        'fetchedAt': DateTime.now().toIso8601String(),
        for (final String kind in _kinds)
          if (_shows[kind] != null) kind: _shows[kind],
      };
      await file.writeAsString(jsonEncode(data), flush: true);
    } on Object {
      // A cache that cannot be written only costs a request next time.
    }
  }

  Future<Object?> _request(String path, {Map<String, dynamic>? body}) async {
    Object? failure;
    for (final String base in _bases) {
      try {
        final Response<String> response = await _dio.request<String>(
          '$base$path',
          data: body,
          options: Options(
            method: body == null ? 'GET' : 'POST',
            responseType: ResponseType.plain,
            contentType: body == null ? null : Headers.jsonContentType,
            headers: <String, String>{
              ..._headers,
              'Referer': '$base/',
              'Origin': base,
              'Accept': 'application/json, text/plain, */*',
            },
          ),
        );
        final String? text = response.data;
        final int status = response.statusCode ?? 0;
        if (status == 200 && text != null && text.isNotEmpty) {
          _rememberBase(base);
          return CartoonyEnvelope.decode(text);
        }
        final DioException error = DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
        );
        failure = error;
        if (status == 429 || status == 403 || status == 404) break;
      } on DioException catch (error) {
        if (error.type == DioExceptionType.cancel) rethrow;
        failure = error;
        final int status = error.response?.statusCode ?? 0;
        if (status == 429 || status == 403 || status == 404) break;
      } on FormatException catch (error) {
        // A malformed envelope is a parse error, not a reason to hammer
        // another host with the same request.
        failure = error;
        break;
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

  void _log(String step, Object error) {
    if (!kDebugMode) return;
    debugPrint('[cartoony:$step] ${error.runtimeType}');
  }
}

/// Reads a list of rows from either a bare array or the envelope objects the
/// catalogue uses (`data`, `items`, `episodes`, `tvshows`, `shows`).
List<Map<String, dynamic>> _asList(Object? raw, {int depth = 0}) {
  if (raw is List) {
    return <Map<String, dynamic>>[
      for (final Object? item in raw)
        if (item is Map) item.cast<String, dynamic>(),
    ];
  }
  if (raw is Map && depth < 3) {
    final Map<String, dynamic> map = raw.cast<String, dynamic>();
    for (final String key in <String>[
      'data',
      'items',
      'episodes',
      'tvshows',
      'shows',
      'result',
      'results',
    ]) {
      final Object? nested = map[key];
      if (nested != null) {
        final List<Map<String, dynamic>> rows = _asList(
          nested,
          depth: depth + 1,
        );
        if (rows.isNotEmpty) return rows;
      }
    }
  }
  return const <Map<String, dynamic>>[];
}
