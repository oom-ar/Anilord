import 'dart:async';

import 'package:anilord/core/sources/failures/anime_failure.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/video_stream.dart';
import 'package:anilord/core/sources/support/source_http.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// A rendition that was verified to answer like media, not like a page.
///
/// [url] is the final address after every redirect, [headers] carry the
/// referer, origin, user agent and any cookie the host handed out, and
/// [length] / [supportsRanges] let the downloader split the transfer.
@immutable
class ResolvedStream {
  const ResolvedStream({
    required this.url,
    required this.quality,
    required this.format,
    required this.headers,
    this.subtitles = const <VideoSubtitle>[],
    this.contentType = '',
    this.length = 0,
    this.supportsRanges = false,
    this.etag = '',
    this.unresolved = false,
    this.bandwidthBps = 0,
  });

  final String url;
  final String quality;
  final VideoFormat format;
  final Map<String, String> headers;
  final List<VideoSubtitle> subtitles;
  final String contentType;
  final int length;
  final bool supportsRanges;

  /// The `ETag` the server publishes for this file, empty when it sends none.
  /// A resumed transfer compares it so two different files are never merged.
  final String etag;

  /// Bitrate in bits per second published by the master playlist for this
  /// rendition, `0` when unknown.
  final int bandwidthBps;

  /// True when the entry is a declared source link that was not extracted or
  /// probed yet; the player and the downloader resolve it on selection.
  final bool unresolved;

  int get qualityRank => VideoStream.rankOf(quality);

  bool get isHls =>
      format == VideoFormat.hls || url.toLowerCase().contains('.m3u8');

  VideoStream toVideoStream() => VideoStream(
    url: url,
    quality: quality,
    format: format,
    headers: headers,
    subtitles: subtitles,
    unresolved: unresolved,
  );

  ResolvedStream withHeaders(Map<String, String> updated) => ResolvedStream(
    url: url,
    quality: quality,
    format: format,
    headers: updated,
    subtitles: subtitles,
    contentType: contentType,
    length: length,
    supportsRanges: supportsRanges,
    etag: etag,
    unresolved: unresolved,
    bandwidthBps: bandwidthBps,
  );
}

/// One mirror whose renditions all passed the probe, ordered best first.
@immutable
class ResolvedServer {
  const ResolvedServer({required this.streams, this.probeMs = 0});

  final List<ResolvedStream> streams;

  /// How long this server took to answer the verification probe, in
  /// milliseconds. `0` when it came from an older cached pass.
  final int probeMs;

  bool get isEmpty => streams.isEmpty;

  ResolvedStream? get best {
    if (streams.isEmpty) return null;
    return streams.reduce(
      (ResolvedStream a, ResolvedStream b) =>
          b.qualityRank > a.qualityRank ? b : a,
    );
  }

  VideoServer toVideoServer() => VideoServer(
    streams: <VideoStream>[for (final s in streams) s.toVideoStream()],
  );
}

/// Called while probing continues: [partial] is what is verified so far and
/// [done] is true once every candidate has been probed.
typedef ResolvedServersUpdate =
    void Function(List<ResolvedServer> partial, bool done);

/// The one place streams are resolved, probed and cached.
///
/// Both the player and the downloader call [resolve], so a rendition that
/// plays is exactly the rendition that downloads. Every candidate is followed
/// to its final address and probed with a tiny ranged request; the ones that
/// do not answer as media are dropped instead of being handed to the player.
///
/// The answer completes as soon as the FIRST verified server is available, so
/// playback can start immediately while the rest keep probing in parallel.
/// [onUpdate] receives each new verified server as it arrives and once at the
/// end; the numbered server list in the player updates from it without
/// interrupting playback.
class StreamResolver {
  StreamResolver({
    required Future<List<VideoServer>> Function(EpisodeRef) load,
    int Function(EpisodeRef)? versionOf,
    Future<List<VideoStream>> Function(EpisodeRef, VideoStream)? expand,
    Dio? dio,
  }) : _load = load, // ignore: prefer_initializing_formals
       _versionOf = versionOf, // ignore: prefer_initializing_formals
       _expand = expand, // ignore: prefer_initializing_formals
       _dio = dio ?? SourceHttp.mediaClient();

  final Future<List<VideoServer>> Function(EpisodeRef) _load;
  final int Function(EpisodeRef)? _versionOf;
  final Future<List<VideoStream>> Function(EpisodeRef, VideoStream)? _expand;
  final Dio _dio;

  static const Duration _cacheTtl = Duration(minutes: 4);
  static const Duration _incompleteTtl = Duration(seconds: 15);
  static const Duration _quietRetryDelay = Duration(milliseconds: 300);
  static const Duration _defaultProbeTimeout = Duration(seconds: 3);
  static const int _cacheLimit = 24;

  final Map<String, _CachedServers> _cache = <String, _CachedServers>{};
  final Map<String, _ProbeRun> _runs = <String, _ProbeRun>{};

  /// Resolves and probes every server of [ref].
  ///
  /// [refresh] bypasses the short cache after a signed URL expired. Concurrent
  /// callers share one probe pass, and the answer is cached for a few minutes.
  /// [probeTimeout] lets the player use a shorter deadline on a good
  /// connection and a longer, bounded one on a weak link.
  String _keyOf(EpisodeRef ref) =>
      '${ref.opaque}|v${_versionOf?.call(ref) ?? 1}';

  /// Resolves and probes every server of [ref].
  ///
  /// With [verifyDeclared] each declared quality entry (quality-as-server
  /// catalogues) is expanded and probed in parallel, and only entries that
  /// answer as real media are published. Without it the declared list keeps
  /// its original contract, which the downloader depends on.
  Future<List<ResolvedServer>> resolve(
    EpisodeRef ref, {
    bool refresh = false,
    bool verifyDeclared = false,
    ResolvedServersUpdate? onUpdate,
    Duration? probeTimeout,
  }) {
    final String key = verifyDeclared
        ? '${_keyOf(ref)}|verified'
        : _keyOf(ref);
    if (!refresh) {
      final _CachedServers? cached = _cache[key];
      if (cached != null &&
          DateTime.now().difference(cached.storedAt) <
              (cached.complete ? _cacheTtl : _incompleteTtl)) {
        final _ProbeRun? running = _runs[key];
        if (running != null && onUpdate != null) {
          running.listeners.add(onUpdate);
        }
        if (onUpdate != null) onUpdate(cached.servers, cached.complete);
        return Future<List<ResolvedServer>>.value(cached.servers);
      }
      final _ProbeRun? pending = _runs[key];
      if (pending != null) {
        if (onUpdate != null) pending.listeners.add(onUpdate);
        return pending.first.future;
      }
    }
    if (refresh) _runs.remove(key);
    final _ProbeRun run = _ProbeRun();
    if (onUpdate != null) run.listeners.add(onUpdate);
    _runs[key] = run;
    unawaited(
      _build(
        ref,
        key,
        run,
        probeTimeout ?? _defaultProbeTimeout,
        verifyDeclared: verifyDeclared,
      ),
    );
    return run.first.future;
  }

  /// Drops every cached answer, used when the sources change.
  void clear() {
    _cache.clear();
    for (final _ProbeRun run in _runs.values) {
      if (!run.first.isCompleted) {
        run.first.complete(const <ResolvedServer>[]);
      }
    }
    _runs.clear();
  }

  Future<void> _build(
    EpisodeRef ref,
    String key,
    _ProbeRun run,
    Duration probeTimeout, {
    bool verifyDeclared = false,
  }) async {
    List<VideoServer> servers;
    try {
      servers = await _load(ref);
    } on Object catch (error) {
      _log('servers', error);
      _finishRun(key, run, const <ResolvedServer>[]);
      return;
    }

    final bool declared = servers.any(
      (VideoServer server) =>
          server.streams.any((VideoStream stream) => stream.unresolved),
    );
    if (declared && verifyDeclared) {
      await _buildVerifiedDeclared(ref, key, run, servers, probeTimeout);
      return;
    }

    // A declared-list source (each quality is its own entry) is published in
    // full and immediately: nothing is probed or dropped before display.
    if (declared) {
      final List<ResolvedServer> declared = <ResolvedServer>[
        for (final VideoServer server in servers)
          if (!server.isEmpty)
            ResolvedServer(
              streams: <ResolvedStream>[
                for (final VideoStream stream in server.streams)
                  ResolvedStream(
                    url: stream.url,
                    quality: stream.quality,
                    format: stream.format,
                    headers: stream.headers,
                    subtitles: stream.subtitles,
                    unresolved: stream.unresolved,
                    bandwidthBps: stream.bandwidthBps,
                  ),
              ],
            ),
      ];
      final bool complete = servers.every((VideoServer s) => s.complete);
      if (identical(_runs[key], run)) _runs.remove(key);
      _store(key, declared, complete: complete);
      _publish(run, declared, done: complete);
      if (!run.first.isCompleted) run.first.complete(declared);
      if (!complete) {
        unawaited(_quietRetry(ref, key, run, declared.length));
      }
      return;
    }

    final List<VideoServer> limited = servers
        .where((VideoServer server) => !server.isEmpty)
        .toList(growable: false);
    if (limited.isEmpty) {
      _finishRun(key, run, const <ResolvedServer>[]);
      return;
    }

    final List<ResolvedServer?> slots = List<ResolvedServer?>.filled(
      limited.length,
      null,
    );
    int remaining = limited.length;

    List<ResolvedServer> ready() => <ResolvedServer>[
      for (final ResolvedServer? server in slots)
        if (server != null && !server.isEmpty) server,
    ];

    void emit({required bool done}) {
      final List<ResolvedServer> now = ready();
      if (done) {
        _store(key, now, complete: true);
        _publish(run, now, done: true);
        if (!run.first.isCompleted) {
          run.first.complete(now);
        }
        return;
      }
      if (now.isEmpty) return;
      _store(key, now, complete: false);
      _publish(run, now, done: false);
      if (!run.first.isCompleted) {
        // Start playback on the FIRST verified server; the rest keep probing.
        run.first.complete(now);
      }
    }

    for (int index = 0; index < limited.length; index++) {
      final int slot = index;
      unawaited(
        _resolveServer(limited[index], probeTimeout)
            .then((ResolvedServer server) => slots[slot] = server)
            .catchError((Object error) {
              _log('server', error);
              return const ResolvedServer(streams: <ResolvedStream>[]);
            })
            .whenComplete(() {
              remaining--;
              if (remaining > 0) {
                emit(done: false);
                return;
              }
              emit(done: true);
              if (identical(_runs[key], run)) _runs.remove(key);
            }),
      );
    }
  }

  /// Verifies every declared quality entry and publishes each verified one as
  /// it passes. A dead entry is never published; the first working entry
  /// completes [run.first] so playback can start without waiting for the rest.
  /// The final list is ordered by quality, then by probe speed.
  Future<void> _buildVerifiedDeclared(
    EpisodeRef ref,
    String key,
    _ProbeRun run,
    List<VideoServer> servers,
    Duration probeTimeout,
  ) async {
    final List<VideoStream> entries = <VideoStream>[
      for (final VideoServer server in servers)
        for (final VideoStream stream in server.streams)
          if (stream.url.isNotEmpty) stream,
    ];
    if (entries.isEmpty) {
      _finishRun(key, run, const <ResolvedServer>[]);
      return;
    }

    final List<ResolvedStream?> verified =
        List<ResolvedStream?>.filled(entries.length, null);
    final List<int> timings = List<int>.filled(entries.length, 0);
    int remaining = entries.length;
    int cursor = 0;
    int lastPublished = 0;

    List<ResolvedServer> ready() {
      final List<({int order, ResolvedStream stream, int ms})> found =
          <({int order, ResolvedStream stream, int ms})>[
            for (int i = 0; i < entries.length; i++)
              if (verified[i] case final ResolvedStream stream)
                (order: i, stream: stream, ms: timings[i]),
          ];
      found.sort((a, b) {
        final int byQuality = b.stream.qualityRank.compareTo(
          a.stream.qualityRank,
        );
        if (byQuality != 0) return byQuality;
        final int bySpeed = a.ms.compareTo(b.ms);
        return bySpeed != 0 ? bySpeed : a.order.compareTo(b.order);
      });
      return <ResolvedServer>[
        for (final item in found)
          ResolvedServer(
            streams: <ResolvedStream>[item.stream],
            probeMs: item.ms,
          ),
      ];
    }

    void publish({required bool done}) {
      final List<ResolvedServer> now = ready();
      if (done) {
        _store(key, now, complete: true);
        _publish(run, now, done: true);
        if (!run.first.isCompleted) run.first.complete(now);
        return;
      }
      if (now.length == lastPublished) return;
      lastPublished = now.length;
      _store(key, now, complete: false);
      _publish(run, now, done: false);
      if (!run.first.isCompleted) run.first.complete(now);
    }

    Future<void> worker() async {
      while (true) {
        final int index = cursor++;
        if (index >= entries.length) return;
        final VideoStream declared = entries[index];
        final Stopwatch watch = Stopwatch()..start();
        List<ResolvedStream> resolved;
        try {
          resolved = await resolveStream(
            ref,
            declared,
            refresh: true,
            probeTimeout: probeTimeout,
          );
        } on Object catch (error) {
          _log('declared', error);
          resolved = const <ResolvedStream>[];
        }
        watch.stop();
        if (resolved.isNotEmpty) {
          final ResolvedStream best = resolved.first;
          final String label = declared.quality.trim();
          verified[index] = ResolvedStream(
            url: best.url,
            quality: label.isNotEmpty ? label : best.quality,
            format: best.format,
            headers: best.headers,
            subtitles: best.subtitles,
            contentType: best.contentType,
            length: best.length,
            supportsRanges: best.supportsRanges,
            etag: best.etag,
            bandwidthBps: best.bandwidthBps,
          );
          timings[index] = watch.elapsedMilliseconds;
        }
        remaining--;
        if (remaining > 0) {
          publish(done: false);
        } else {
          publish(done: true);
          if (identical(_runs[key], run)) _runs.remove(key);
        }
      }
    }

    const int workers = 4;
    await Future.wait(<Future<void>>[
      for (int i = 0; i < (entries.length < workers ? entries.length : workers); i++)
        worker(),
    ]);
  }

  /// One quiet retry for a declared list that came back incomplete. The
  /// partial list was already shown; if the retry reads more, the cache and
  /// the listeners receive the fuller answer.
  Future<void> _quietRetry(
    EpisodeRef ref,
    String key,
    _ProbeRun run,
    int previousCount,
  ) async {
    await Future<void>.delayed(_quietRetryDelay);
    List<VideoServer> servers;
    try {
      servers = await _load(ref);
    } on Object catch (error) {
      _log('retry', error);
      return;
    }
    final List<ResolvedServer> declared = <ResolvedServer>[
      for (final VideoServer server in servers)
        if (!server.isEmpty)
          ResolvedServer(
            streams: <ResolvedStream>[
              for (final VideoStream stream in server.streams)
                ResolvedStream(
                  url: stream.url,
                  quality: stream.quality,
                  format: stream.format,
                  headers: stream.headers,
                  subtitles: stream.subtitles,
                  unresolved: stream.unresolved,
                  bandwidthBps: stream.bandwidthBps,
                ),
            ],
          ),
    ];
    final bool complete = servers.every((VideoServer s) => s.complete);
    if (declared.isEmpty) return;
    if (!complete && declared.length <= previousCount) return;
    _store(key, declared, complete: complete);
    _publish(run, declared, done: true);
  }

  /// Expands and verifies one declared entry on demand. Returns the verified
  /// streams, best first, or an empty list when the entry cannot be resolved.
  Future<List<ResolvedStream>> resolveStream(
    EpisodeRef ref,
    VideoStream stream, {
    bool refresh = false,
    Duration? probeTimeout,
  }) async {
    final Duration timeout = probeTimeout ?? _defaultProbeTimeout;
    List<VideoStream> expanded;
    if (stream.unresolved) {
      try {
        expanded = await _expand?.call(ref, stream) ?? const <VideoStream>[];
      } on AnimeFailure catch (error) {
        _log('expand', error);
        // Keep the real failure (network, unavailable source, no links) so
        // callers do not turn it into a misleading expired-link error.
        rethrow;
      } on Object catch (error) {
        _log('expand', error);
        expanded = const <VideoStream>[];
      }
    } else {
      expanded = <VideoStream>[stream];
      if (refresh) {
        // Nothing extra to expand for a plain stream; verify it again.
      }
    }
    final List<ResolvedStream?> probed = await Future.wait(
      expanded.map((VideoStream item) => _probe(item, timeout)),
    );
    final List<ResolvedStream> verified = <ResolvedStream>[
      for (final ResolvedStream? item in probed) ?item,
    ]..sort(
      (ResolvedStream a, ResolvedStream b) =>
          b.qualityRank.compareTo(a.qualityRank),
    );
    return verified;
  }

  void _finishRun(String key, _ProbeRun run, List<ResolvedServer> servers) {
    if (identical(_runs[key], run)) _runs.remove(key);
    _publish(run, servers, done: true);
    if (!run.first.isCompleted) run.first.complete(servers);
  }

  void _publish(_ProbeRun run, List<ResolvedServer> servers, {required bool done}) {
    final List<ResolvedServersUpdate> listeners =
        List<ResolvedServersUpdate>.of(run.listeners);
    for (final ResolvedServersUpdate listener in listeners) {
      try {
        listener(List<ResolvedServer>.unmodifiable(servers), done);
      } on Object catch (error) {
        _log('listener', error);
      }
    }
  }

  Future<ResolvedServer> _resolveServer(
    VideoServer server,
    Duration probeTimeout,
  ) async {
    final List<VideoStream> ordered = <VideoStream>[...server.streams]
      ..sort(
        (VideoStream a, VideoStream b) =>
            b.qualityRank.compareTo(a.qualityRank),
      );

    final Stopwatch watch = Stopwatch()..start();
    final List<ResolvedStream?> probes = await Future.wait(
      ordered.map((VideoStream stream) => _probe(stream, probeTimeout)),
    );
    watch.stop();
    return ResolvedServer(
      streams: <ResolvedStream>[
        for (final ResolvedStream? stream in probes) ?stream,
      ],
      probeMs: watch.elapsedMilliseconds,
    );
  }

  /// Confirms [stream] is a final media address and captures its headers,
  /// length and range support. Returns null when the host answers with a page,
  /// an error, or nothing at all.
  Future<ResolvedStream?> _probe(
    VideoStream stream,
    Duration probeTimeout,
  ) async {
    // A playlist rarely answers HEAD, so it is asked with a one-byte range
    // only; a plain file is asked with HEAD first and the range second. Two
    // timeouts in a row are what made servers feel slow to appear.
    if (stream.url.isEmpty) return null;
    final Uri uri = Uri.tryParse(stream.url) ?? Uri();
    if (!uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }
    final Map<String, String> headers = <String, String>{
      ...stream.headers,
      if (!_hasHeader(stream.headers, 'User-Agent'))
        'User-Agent': kSourceUserAgent,
      if (!_hasHeader(stream.headers, 'Accept'))
        'Accept':
            'video/*,application/vnd.apple.mpegurl,application/x-mpegURL,'
            'application/dash+xml,application/octet-stream,*/*',
    };

    bool playlist = _looksLikePlaylist(stream.url);
    if (!playlist) {
      final Response<void>? head = await _head(
        stream.url,
        headers,
        probeTimeout,
      );
      if (head != null) {
        final String headType = _contentType(head);
        if (headType.contains('mpegurl') || headType == 'application/dash+xml') {
          // A playlist that does not carry an extension is still verified by
          // its body below.
          playlist = true;
        } else if (_isMedia(head, stream.url)) {
          return _describe(head, stream);
        }
      }
    }

    if (playlist) {
      // An HLS address is proof only when its body is a real playlist, not an
      // HTML error page served with a 200.
      return _probePlaylist(stream.url, headers, probeTimeout, stream);
    }

    final Response<void>? ranged = await _ranged(
      stream.url,
      headers,
      probeTimeout,
    );
    if (ranged != null) {
      final String rangedType = _contentType(ranged);
      if (rangedType.contains('mpegurl')) {
        return _probePlaylist(stream.url, headers, probeTimeout, stream);
      }
      if (_isMedia(ranged, stream.url)) {
        return _describe(ranged, stream);
      }
    }
    return null;
  }

  /// Fetches the first bytes of a playlist and accepts it only when it starts
  /// with the HLS signature (`#EXTM3U`).
  Future<ResolvedStream?> _probePlaylist(
    String url,
    Map<String, String> headers,
    Duration probeTimeout,
    VideoStream stream,
  ) async {
    // Some hosts reject a ranged request for a playlist, so the first try
    // asks for one byte and the second asks for the plain body.
    for (final bool ranged in <bool>[true, false]) {
      try {
        final Response<String> response = await _dio
            .get<String>(
              url,
              options: Options(
                headers: <String, String>{
                  ...headers,
                  if (ranged) 'Range': 'bytes=0-2047',
                },
                followRedirects: true,
                maxRedirects: 6,
                responseType: ResponseType.plain,
                receiveTimeout: probeTimeout,
                sendTimeout: probeTimeout,
                validateStatus: (int? status) =>
                    status != null && status < 600,
              ),
            )
            .timeout(probeTimeout + const Duration(milliseconds: 200));
        final int status = response.statusCode ?? 0;
        if (status != 200 && status != 206) continue;
        final String type = _contentTypeOf(response.headers);
        if (type.startsWith('text/html')) continue;
        final String body = (response.data ?? '').trimLeft();
        if (!body.startsWith('#EXTM3U')) continue;
        final String finalUrl = response.realUri.toString().isEmpty
            ? url
            : response.realUri.toString();
        final Map<String, String> merged = <String, String>{
          ...stream.headers,
        };
        final String? cookies = _cookiesOf(response.headers);
        if (cookies != null && cookies.isNotEmpty) {
          final String? existing = _headerValue(merged, 'Cookie');
          merged[_headerName(merged, 'Cookie') ?? 'Cookie'] =
              existing == null || existing.isEmpty
              ? cookies
              : '$existing; $cookies';
        }
        merged.putIfAbsent('User-Agent', () => kSourceUserAgent);
        return ResolvedStream(
          url: finalUrl,
          quality: stream.quality,
          format: VideoFormat.hls,
          headers: Map<String, String>.unmodifiable(merged),
          subtitles: <VideoSubtitle>[
            for (final VideoSubtitle subtitle in stream.subtitles)
              VideoSubtitle(url: subtitle.url, language: subtitle.language),
          ],
          contentType: type.isEmpty ? 'application/vnd.apple.mpegurl' : type,
          etag: response.headers.value('etag')?.trim() ?? '',
          bandwidthBps: stream.bandwidthBps,
        );
      } on Object catch (error) {
        _log('playlist', error);
      }
    }
    return null;
  }

  static bool _looksLikePlaylist(String url) {
    final String lower = url.toLowerCase();
    return lower.contains('.m3u8') || lower.contains('.mpd');
  }

  Future<Response<void>?> _head(
    String url,
    Map<String, String> headers,
    Duration probeTimeout,
  ) async {
    try {
      return await _dio
          .head<void>(
            url,
            options: Options(
              headers: headers,
              followRedirects: true,
              maxRedirects: 6,
              receiveTimeout: probeTimeout,
              sendTimeout: probeTimeout,
              validateStatus: (int? status) => status != null && status < 600,
            ),
          )
          .timeout(probeTimeout + const Duration(milliseconds: 200));
    } on Object catch (error) {
      _log('head', error);
      return null;
    }
  }

  /// Some hosts answer HEAD with 403/405; a one-byte ranged GET then proves
  /// the address without downloading the file.
  Future<Response<void>?> _ranged(
    String url,
    Map<String, String> headers,
    Duration probeTimeout,
  ) async {
    try {
      return await _dio
          .get<void>(
            url,
            options: Options(
              headers: <String, String>{...headers, 'Range': 'bytes=0-1'},
              followRedirects: true,
              maxRedirects: 6,
              responseType: ResponseType.stream,
              receiveTimeout: probeTimeout,
              sendTimeout: probeTimeout,
              validateStatus: (int? status) => status != null && status < 600,
            ),
          )
          .timeout(probeTimeout + const Duration(milliseconds: 200));
    } on Object catch (error) {
      _log('range', error);
      return null;
    }
  }

  bool _isMedia(Response<void> response, String url) {
    final int status = response.statusCode ?? 0;
    if (status != 200 && status != 206) return false;

    final String type = _contentType(response);
    if (type.startsWith('text/html') || type.startsWith('application/json')) {
      return false;
    }
    if (type.startsWith('video/') ||
        type.contains('mpegurl') ||
        type == 'application/dash+xml' ||
        type == 'application/octet-stream' ||
        type == 'binary/octet-stream' ||
        type == 'text/plain' ||
        type == 'application/mp4') {
      return true;
    }
    if (type.isEmpty) {
      final String lower =
          (response.realUri.toString().isEmpty
                  ? url
                  : response.realUri.toString())
              .toLowerCase();
      return lower.contains('.mp4') ||
          lower.contains('.m4v') ||
          lower.contains('.m3u8') ||
          lower.contains('.mpd') ||
          lower.contains('.ts') ||
          lower.contains('.mkv') ||
          lower.contains('.webm');
    }
    return false;
  }

  ResolvedStream _describe(Response<void> response, VideoStream stream) {
    final String finalUrl = response.realUri.toString().isEmpty
        ? stream.url
        : response.realUri.toString();
    final String type = _contentType(response);
    final int length =
        int.tryParse(
          response.headers.value(Headers.contentLengthHeader) ?? '',
        ) ??
        0;
    final String? ranges = response.headers.value('accept-ranges');
    final bool supportsRanges =
        (ranges?.toLowerCase().contains('bytes') ?? false) ||
        response.statusCode == 206;

    final Map<String, String> headers = <String, String>{...stream.headers};
    final String? cookies = _cookies(response);
    if (cookies != null && cookies.isNotEmpty) {
      final String? existing = _headerValue(headers, 'Cookie');
      headers[_headerName(headers, 'Cookie') ?? 'Cookie'] =
          existing == null || existing.isEmpty
          ? cookies
          : '$existing; $cookies';
    }
    headers.putIfAbsent('User-Agent', () => kSourceUserAgent);

    final VideoFormat format = _formatFor(finalUrl, type, stream.format);
    return ResolvedStream(
      url: finalUrl,
      quality: stream.quality,
      format: format,
      headers: Map<String, String>.unmodifiable(headers),
      subtitles: <VideoSubtitle>[
        for (final VideoSubtitle subtitle in stream.subtitles)
          VideoSubtitle(url: subtitle.url, language: subtitle.language),
      ],
      contentType: type,
      length: length,
      supportsRanges: supportsRanges,
      etag: response.headers.value('etag')?.trim() ?? '',
      bandwidthBps: stream.bandwidthBps,
    );
  }

  static VideoFormat _formatFor(
    String url,
    String contentType,
    VideoFormat fallback,
  ) {
    final String lower = url.toLowerCase();
    if (contentType.contains('mpegurl') || lower.contains('.m3u8')) {
      return VideoFormat.hls;
    }
    if (contentType == 'application/dash+xml' || lower.contains('.mpd')) {
      return VideoFormat.dash;
    }
    if (lower.contains('.mp4') || lower.contains('.m4v')) {
      return VideoFormat.mp4;
    }
    return fallback;
  }

  static String _contentType(Response<void> response) =>
      _contentTypeOf(response.headers);

  static String _contentTypeOf(Headers headers) {
    final String raw = headers.value(Headers.contentTypeHeader) ?? '';
    return raw.split(';').first.trim().toLowerCase();
  }

  static String? _cookies(Response<void> response) =>
      _cookiesOf(response.headers);

  static String? _cookiesOf(Headers headers) {
    final List<String>? raw = headers.map['set-cookie'];
    if (raw == null || raw.isEmpty) return null;
    final List<String> pairs = <String>[];
    for (final String line in raw) {
      final String pair = line.split(';').first.trim();
      if (pair.contains('=')) pairs.add(pair);
    }
    if (pairs.isEmpty) return null;
    return pairs.join('; ');
  }

  static bool _hasHeader(Map<String, String> headers, String name) =>
      _headerName(headers, name) != null;

  static String? _headerName(Map<String, String> headers, String name) {
    final String lower = name.toLowerCase();
    for (final String key in headers.keys) {
      if (key.toLowerCase() == lower) return key;
    }
    return null;
  }

  static String? _headerValue(Map<String, String> headers, String name) {
    final String? key = _headerName(headers, name);
    return key == null ? null : headers[key];
  }

  void _store(String key, List<ResolvedServer> servers, {required bool complete}) {
    final DateTime now = DateTime.now();
    _cache.removeWhere(
      (String entryKey, _CachedServers value) =>
          now.difference(value.storedAt) > _cacheTtl,
    );
    if (_cache.length >= _cacheLimit && !_cache.containsKey(key)) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = _CachedServers(servers, now, complete: complete);
  }

  static void _log(String step, Object error) {
    if (!kDebugMode) return;
    debugPrint('[resolver:$step] ${error.runtimeType}');
  }
}

class _CachedServers {
  const _CachedServers(this.servers, this.storedAt, {required this.complete});

  final List<ResolvedServer> servers;
  final DateTime storedAt;
  final bool complete;
}

class _ProbeRun {
  final Completer<List<ResolvedServer>> first =
      Completer<List<ResolvedServer>>();
  final Set<ResolvedServersUpdate> listeners = <ResolvedServersUpdate>{};
}
