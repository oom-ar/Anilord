import 'dart:async';
import 'dart:math' as math;

import 'package:anilord/core/sources/anime_repository.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/sources/models/video_stream.dart';
import 'package:anilord/core/sources/stream_resolver.dart';
import 'package:anilord/features/downloads/data/hls_playlist.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// One rendition the source actually publishes, with what it will cost.
@immutable
class ProbedQuality {
  const ProbedQuality({
    required this.height,
    required this.label,
    this.bytes,
    this.approximate = false,
    this.entryTag,
  });

  /// The vertical resolution, `0` when the source names no height.
  final int height;
  final String label;

  /// Opaque identity of the declared server entry, when it is its own server.
  final String? entryTag;

  /// The expected size, null when the host publishes neither a length nor a
  /// bitrate.
  final int? bytes;

  /// True when the size comes from a bitrate and the length, so it is a close
  /// estimate rather than the exact file size.
  final bool approximate;
}

/// What the download popup shows before anything is queued.
@immutable
class DownloadEstimate {
  const DownloadEstimate({required this.qualities, this.duration});

  static const DownloadEstimate empty = DownloadEstimate(
    qualities: <ProbedQuality>[],
  );

  /// Every rendition, highest first, one entry per height.
  final List<ProbedQuality> qualities;

  /// The episode length, from the episode itself or the playlist.
  final Duration? duration;

  bool get isEmpty => qualities.isEmpty;

  List<int> get heights => <int>[
    for (final ProbedQuality quality in qualities)
      if (quality.height > 0) quality.height,
  ];

  /// Looks up one rendition by its display label, then by height.
  ProbedQuality? pickLabel(String? label, int height) {
    if (label != null && label.isNotEmpty) {
      for (final ProbedQuality quality in qualities) {
        if (quality.label == label) return quality;
      }
    }
    return pick(height);
  }

  /// The exact height, then the nearest lower one, then the nearest above.
  ProbedQuality? pick(int height) {
    if (qualities.isEmpty) return null;
    ProbedQuality? exact;
    ProbedQuality? lower;
    ProbedQuality? higher;
    for (final ProbedQuality quality in qualities) {
      if (quality.height == height) exact = quality;
      if (quality.height < height &&
          (lower == null || quality.height > lower.height)) {
        lower = quality;
      }
      if (quality.height > height &&
          (higher == null || quality.height < higher.height)) {
        higher = quality;
      }
    }
    return exact ?? lower ?? higher ?? qualities.first;
  }

  /// The size the footer adds up; null when nothing is known yet.
  int? get totalBytes {
    int? total;
    for (final ProbedQuality quality in qualities) {
      final int? bytes = quality.bytes;
      if (bytes == null) continue;
      total = (total ?? 0) + bytes;
    }
    return total;
  }
}

/// Reads the renditions of an episode and what each one costs, without
/// downloading anything: MP4 lengths come from the verified stream, HLS sizes
/// from the variant bitrate and the summed segment length.
class DownloadProbe {
  DownloadProbe({required AnimeRepository repository, Dio? dio})
    : _repository = repository, // ignore: prefer_initializing_formals
      _dio = dio ?? Dio();

  final AnimeRepository _repository;
  final Dio _dio;

  static const Duration _cacheTtl = Duration(minutes: 10);
  static const int _cacheLimit = 60;
  static const Duration _timeout = Duration(seconds: 12);

  final Map<String, _CachedEstimate> _cache = <String, _CachedEstimate>{};
  final Map<String, Future<DownloadEstimate>> _inflight =
      <String, Future<DownloadEstimate>>{};

  /// The declared list of a quality-as-server episode: every entry appears
  /// at once, with no probing, so the popup can paint the full set immediately.
  Future<DownloadEstimate> declared(Episode episode) async {
    if (!_repository.isQualityAsServer(episode.ref.sourceId)) {
      return DownloadEstimate.empty;
    }
    try {
      final List<VideoServer> servers = await _repository.servers(
        episode.ref,
      );
      if (servers.isEmpty) return DownloadEstimate.empty;
      final List<String> raw = <String>[
        for (final VideoServer server in servers)
          server.streams.isEmpty ? '' : server.streams.first.quality,
      ];
      final List<String> labels = _labelsFor(raw);
      return DownloadEstimate(
        qualities: <ProbedQuality>[
          for (int i = 0; i < servers.length; i++)
            ProbedQuality(
              height: servers[i].streams.isEmpty
                  ? 0
                  : servers[i].streams.first.qualityRank,
              label: labels[i],
              entryTag: servers[i].streams.isEmpty
                  ? null
                  : _entryTagOf(servers[i].streams.first),
            ),
        ],
        duration: episode.duration,
      );
    } on Object {
      return DownloadEstimate.empty;
    }
  }

  Future<DownloadEstimate> estimate(
    Episode episode, {
    bool refresh = false,
  }) async {
    final String key = episode.ref.opaque;
    if (!refresh) {
      final _CachedEstimate? cached = _cache[key];
      if (cached != null &&
          DateTime.now().difference(cached.storedAt) < _cacheTtl) {
        return cached.value;
      }
      final Future<DownloadEstimate>? pending = _inflight[key];
      if (pending != null) return pending;
    }
    final Future<DownloadEstimate> work = _build(episode);
    _inflight[key] = work;
    try {
      final DownloadEstimate value = await work;
      if (!value.isEmpty) _store(key, value);
      return value;
    } finally {
      _inflight.remove(key)?.ignore();
    }
  }

  void clear() {
    _cache.clear();
    _inflight.clear();
  }

  Future<DownloadEstimate> _build(Episode episode) async {
    if (_repository.isQualityAsServer(episode.ref.sourceId)) {
      return _buildDeclared(episode);
    }
    List<ResolvedServer> servers;
    try {
      servers = await _repository.resolvedServers(episode.ref);
    } on Object {
      return DownloadEstimate.empty;
    }

    final Map<int, ProbedQuality> byHeight = <int, ProbedQuality>{};
    final List<ResolvedStream> hls = <ResolvedStream>[];
    for (final ResolvedServer server in servers) {
      for (final ResolvedStream stream in server.streams) {
        final int height = stream.qualityRank;
        final bool isHls = stream.isHls || stream.format == VideoFormat.hls;
        if (height <= 0) {
          if (isHls && hls.length < 6) hls.add(stream);
          continue;
        }
        final ProbedQuality? existing = byHeight[height];
        final int? bytes = !isHls && stream.length > 0 ? stream.length : null;
        if (existing == null) {
          byHeight[height] = ProbedQuality(
            height: height,
            label: '${height}p',
            bytes: bytes,
          );
        } else if (bytes != null &&
            (existing.bytes == null || bytes > existing.bytes!)) {
          byHeight[height] = ProbedQuality(
            height: height,
            label: existing.label,
            bytes: bytes,
          );
        }
        if (isHls) hls.add(stream);
      }
    }

    Duration? duration = episode.duration;
    if (hls.isNotEmpty) {
      // At most three playlist reads at a time, so the popup stays responsive
      // while a whole season is being estimated.
      const int workers = 3;
      int next = 0;
      Future<void> worker() async {
        while (true) {
          final int index = next++;
          if (index >= hls.length) return;
          final ResolvedStream stream = hls[index];
          final _HlsFacts? facts = await _hlsFacts(stream);
          if (facts == null) continue;
          duration ??= facts.duration;
          final int height = facts.height > 0
              ? facts.height
              : stream.qualityRank;
          if (height <= 0) continue;
          final ProbedQuality? existing = byHeight[height];
          final int? bytes = facts.bytes;
          if (bytes == null) continue;
          if (existing == null) {
            byHeight[height] = ProbedQuality(
              height: height,
              label: '${height}p',
              bytes: bytes,
              approximate: true,
            );
          } else if (existing.bytes == null || bytes > existing.bytes!) {
            byHeight[height] = ProbedQuality(
              height: height,
              label: existing.label,
              bytes: bytes,
              approximate: existing.approximate && facts.approximate,
            );
          }
        }
      }

      await Future.wait(<Future<void>>[
        for (int index = 0; index < math.min(workers, hls.length); index++)
          worker(),
      ]);
    }

    final List<ProbedQuality> qualities = byHeight.values.toList(
      growable: false,
    )..sort((ProbedQuality a, ProbedQuality b) => b.height.compareTo(a.height));
    return DownloadEstimate(qualities: qualities, duration: duration);
  }

  Future<DownloadEstimate> _buildDeclared(Episode episode) async {
    final List<VideoServer> servers;
    try {
      servers = await _repository.servers(episode.ref);
    } on Object {
      return DownloadEstimate.empty;
    }
    if (servers.isEmpty) return DownloadEstimate.empty;
    final List<String> raw = <String>[
      for (final VideoServer server in servers)
        server.streams.isEmpty ? '' : server.streams.first.quality,
    ];
    final List<String> labels = _labelsFor(raw);
    final List<ProbedQuality?> qualities = List<ProbedQuality?>.filled(
      servers.length,
      null,
    );
    int next = 0;
    Duration? duration = episode.duration;
    const int workers = 3;
    Future<void> worker() async {
      while (true) {
        final int index = next++;
        if (index >= servers.length) return;
        final VideoServer server = servers[index];
        final VideoStream declared = server.streams.isEmpty
            ? const VideoStream(url: '', quality: '', format: VideoFormat.other)
            : server.streams.first;
        int height = declared.qualityRank;
        int? bytes;
        final String? tag = declared.url.isEmpty ? null : _entryTagOf(declared);
        try {
          if (declared.url.isNotEmpty) {
            final List<ResolvedStream> resolved =
                await _repository.resolveDeclared(episode.ref, declared);
            if (resolved.isNotEmpty) {
              final ResolvedStream stream = resolved.first;
              if (stream.qualityRank > 0) height = stream.qualityRank;
              final bool hls =
                  stream.isHls || stream.format == VideoFormat.hls;
              if (!hls && stream.length > 0) {
                bytes = stream.length;
              } else if (hls) {
                final _HlsFacts? facts = await _hlsFacts(stream);
                if (facts != null) {
                  duration ??= facts.duration;
                  bytes = facts.bytes;
                }
              }
            }
          }
        } on Object {
          // An entry that cannot be sized still stays in the list.
        }
        qualities[index] = ProbedQuality(
          height: height,
          label: labels[index],
          bytes: bytes,
          approximate: bytes != null,
          entryTag: tag,
        );
      }
    }

    await Future.wait(<Future<void>>[
      for (int i = 0; i < math.min(workers, servers.length); i++) worker(),
    ]);
    return DownloadEstimate(
      qualities: <ProbedQuality>[
        for (final ProbedQuality? quality in qualities) ?quality,
      ],
      duration: duration,
    );
  }

  static List<String> _labelsFor(List<String> raws) {
    final Map<String, int> counts = <String, int>{};
    return <String>[
      for (final String raw in raws)
        () {
          final String normalized = normalizedQualityLabel(raw);
          final String base = normalized.isEmpty ? 'auto' : normalized;
          final int count = (counts[base] ?? 0) + 1;
          counts[base] = count;
          return count == 1 ? base : '$base ($count)';
        }(),
    ];
  }

  static String _entryTagOf(VideoStream stream) {
    final Uri? uri = Uri.tryParse(stream.url);
    final String basis = uri == null || uri.host.isEmpty
        ? '${stream.url.split('?').first}|${stream.quality}'
        : '${uri.host}${uri.path}|${stream.quality}';
    int hash = 0x811c9dc5;
    for (final int unit in basis.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  Future<_HlsFacts?> _hlsFacts(ResolvedStream stream) async {
    try {
      final Uri source = Uri.parse(stream.url);
      String text = await _text(source, stream.headers);
      Uri base = source;
      int height = stream.qualityRank;
      int bandwidth = 0;
      if (text.contains('#EXT-X-STREAM-INF')) {
        final List<HlsVariant> variants = parseHlsVariants(text, source);
        final HlsVariant? variant = pickHlsVariant(
          variants,
          height > 0 ? height : 1080,
        );
        if (variant == null) return null;
        base = variant.uri;
        bandwidth = variant.bandwidth;
        if (variant.height > 0) height = variant.height;
        text = await _text(base, stream.headers);
      }
      final HlsMedia media = parseHlsMedia(text, base);
      if (!media.isSupported) return null;
      final Duration duration = media.duration;
      final int? bytes = bandwidth > 0 && duration > Duration.zero
          ? (bandwidth / 8 * duration.inSeconds).round()
          : null;
      return _HlsFacts(
        height: height,
        duration: duration,
        bytes: bytes,
        approximate: true,
      );
    } on Object {
      return null;
    }
  }

  Future<String> _text(Uri uri, Map<String, String> headers) async {
    final Response<String> response = await _dio.get<String>(
      uri.toString(),
      options: Options(
        responseType: ResponseType.plain,
        headers: headers,
        receiveTimeout: _timeout,
        sendTimeout: _timeout,
        validateStatus: (int? status) => status != null && status < 400,
      ),
    );
    final String? body = response.data;
    if (body == null || !body.contains('#EXTM3U')) {
      throw const FormatException('not a playlist');
    }
    return body;
  }

  void _store(String key, DownloadEstimate value) {
    final DateTime now = DateTime.now();
    _cache.removeWhere(
      (String entryKey, _CachedEstimate entry) =>
          now.difference(entry.storedAt) > _cacheTtl,
    );
    if (_cache.length >= _cacheLimit) _cache.remove(_cache.keys.first);
    _cache[key] = _CachedEstimate(value, now);
  }
}

@immutable
class _HlsFacts {
  const _HlsFacts({
    required this.height,
    required this.duration,
    required this.bytes,
    required this.approximate,
  });

  final int height;
  final Duration duration;
  final int? bytes;
  final bool approximate;
}

class _CachedEstimate {
  const _CachedEstimate(this.value, this.storedAt);

  final DownloadEstimate value;
  final DateTime storedAt;
}
