import 'dart:async';
import 'dart:io';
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
    this.speedBps = 0,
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

  /// Bytes per second from a small sample of the file, `0` when the sample
  /// could not be measured. Used only to mark the fastest choice.
  final int speedBps;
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

    final Map<String, ProbedQuality> byKey = <String, ProbedQuality>{};
    final Map<String, ResolvedStream> speedTargets =
        <String, ResolvedStream>{};
    final List<ResolvedStream> hls = <ResolvedStream>[];
    final List<({String key, ResolvedStream stream})> lengthTargets =
        <({String key, ResolvedStream stream})>[];
    for (final ResolvedServer server in servers) {
      for (final ResolvedStream stream in server.streams) {
        final int height = stream.qualityRank;
        final bool isHls = stream.isHls || stream.format == VideoFormat.hls;
        if (height <= 0) {
          if (isHls) {
            if (hls.length < 12) hls.add(stream);
          } else {
            final String label = _realLabel(stream.quality);
            final String key = 'q$label';
            if (!byKey.containsKey(key)) {
              final int? bytes = stream.length > 0 ? stream.length : null;
              byKey[key] = ProbedQuality(
                height: 0,
                label: label,
                bytes: bytes,
              );
              speedTargets[key] = stream;
              if (bytes == null) {
                lengthTargets.add((key: key, stream: stream));
              }
            }
          }
          continue;
        }
        final String key = 'h$height';
        final ProbedQuality? existing = byKey[key];
        final int? bytes = !isHls && stream.length > 0 ? stream.length : null;
        if (existing == null) {
          byKey[key] = ProbedQuality(
            height: height,
            label: '${height}p',
            bytes: bytes,
          );
          speedTargets[key] = stream;
          if (!isHls && bytes == null) {
            lengthTargets.add((key: key, stream: stream));
          }
        } else if (bytes != null &&
            (existing.bytes == null || bytes > existing.bytes!)) {
          byKey[key] = ProbedQuality(
            height: height,
            label: existing.label,
            bytes: bytes,
            approximate: existing.approximate,
            entryTag: existing.entryTag,
            speedBps: existing.speedBps,
          );
          speedTargets[key] = stream;
        }
        if (isHls) hls.add(stream);
      }
    }

    // Size fallback for a plain file whose HEAD did not publish a length:
    // one tiny ranged GET with the same headers the download uses.
    if (lengthTargets.isNotEmpty) {
      int cursor = 0;
      Future<void> lengthWorker() async {
        while (true) {
          final int index = cursor++;
          if (index >= lengthTargets.length) return;
          final ({String key, ResolvedStream stream}) target =
              lengthTargets[index];
          final int length = await _rangeLength(
            Uri.tryParse(target.stream.url),
            target.stream.headers,
          );
          if (length <= 0) continue;
          final ProbedQuality? existing = byKey[target.key];
          if (existing == null) continue;
          byKey[target.key] = ProbedQuality(
            height: existing.height,
            label: existing.label,
            bytes: length,
            approximate: existing.approximate,
            entryTag: existing.entryTag,
            speedBps: existing.speedBps,
          );
        }
      }

      await Future.wait(<Future<void>>[
        for (int i = 0; i < math.min(4, lengthTargets.length); i++)
          lengthWorker(),
      ]);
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
          final String label = height > 0
              ? '${height}p'
              : _realLabel(stream.quality);
          final String key = height > 0 ? 'h$height' : 'q$label';
          final int? bytes = facts.bytes;
          final ProbedQuality? existing = byKey[key];
          if (existing == null) {
            byKey[key] = ProbedQuality(
              height: height,
              label: label,
              bytes: bytes,
              approximate: bytes != null,
              speedBps: facts.speedBps,
            );
          } else if (bytes != null &&
              (existing.bytes == null || bytes > existing.bytes!)) {
            byKey[key] = ProbedQuality(
              height: height,
              label: existing.label,
              bytes: bytes,
              approximate: facts.approximate,
              entryTag: existing.entryTag,
              speedBps: facts.speedBps > existing.speedBps
                  ? facts.speedBps
                  : existing.speedBps,
            );
          } else if (facts.speedBps > existing.speedBps) {
            byKey[key] = ProbedQuality(
              height: existing.height,
              label: existing.label,
              bytes: existing.bytes,
              approximate: existing.approximate,
              entryTag: existing.entryTag,
              speedBps: facts.speedBps,
            );
          }
        }
      }

      await Future.wait(<Future<void>>[
        for (int index = 0; index < math.min(workers, hls.length); index++)
          worker(),
      ]);
    }

    // Sample a small piece of each remaining file to mark the fastest one.
    final List<String> toSample = <String>[
      for (final MapEntry<String, ResolvedStream> entry in speedTargets.entries)
        if ((byKey[entry.key]?.speedBps ?? 0) <= 0) entry.key,
    ];
    if (toSample.isNotEmpty) {
      const int speedWorkers = 4;
      int cursor = 0;
      Future<void> sampleWorker() async {
        while (true) {
          final int index = cursor++;
          if (index >= toSample.length) return;
          final String key = toSample[index];
          final ResolvedStream target = speedTargets[key]!;
          final int bps = await _sampleSpeed(
            Uri.tryParse(target.url),
            target.headers,
          );
          if (bps <= 0) continue;
          final ProbedQuality? existing = byKey[key];
          if (existing == null) continue;
          byKey[key] = ProbedQuality(
            height: existing.height,
            label: existing.label,
            bytes: existing.bytes,
            approximate: existing.approximate,
            entryTag: existing.entryTag,
            speedBps: bps,
          );
        }
      }

      await Future.wait(<Future<void>>[
        for (int i = 0; i < math.min(speedWorkers, toSample.length); i++)
          sampleWorker(),
      ]);
    }

    final List<ProbedQuality> qualities = byKey.values.toList(growable: false)
      ..sort((ProbedQuality a, ProbedQuality b) {
        final int byHeight = b.height.compareTo(a.height);
        return byHeight != 0 ? byHeight : a.label.compareTo(b.label);
      });
    return DownloadEstimate(qualities: qualities, duration: duration);
  }

  static String _realLabel(String raw) {
    final String clean = raw.trim();
    if (clean.isEmpty || clean == '—') return 'auto';
    return clean;
  }

  Future<DownloadEstimate> _buildDeclared(Episode episode) async {
    final List<VideoServer> servers;
    try {
      servers = await _repository.servers(episode.ref);
    } on Object {
      return DownloadEstimate.empty;
    }
    if (servers.isEmpty) return DownloadEstimate.empty;
    final List<_DeclaredQuality?> qualities = List<_DeclaredQuality?>.filled(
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
        if (declared.url.isEmpty) continue;
        try {
          // Only an entry that resolves to a real media link is offered, so
          // the popup never shows a quality that cannot be downloaded.
          final List<ResolvedStream> resolved = await _repository
              .resolveDeclared(episode.ref, declared);
          if (resolved.isEmpty) continue;
          final ResolvedStream stream = resolved.first;
          final int height = stream.qualityRank > 0
              ? stream.qualityRank
              : declared.qualityRank;
          int? bytes;
          int speedBps = 0;
          final bool hls = stream.isHls || stream.format == VideoFormat.hls;
          if (!hls && stream.length > 0) {
            bytes = stream.length;
          }
          if (hls) {
            final _HlsFacts? facts = await _hlsFacts(stream);
            if (facts != null) {
              duration ??= facts.duration;
              bytes = facts.bytes;
              speedBps = facts.speedBps;
            }
          } else {
            speedBps = await _sampleSpeed(
              Uri.tryParse(stream.url),
              stream.headers,
            );
          }
          qualities[index] = _DeclaredQuality(
            raw: declared.quality,
            height: height,
            bytes: bytes,
            entryTag: _entryTagOf(declared),
            speedBps: speedBps,
          );
        } on Object {
          // An entry that cannot be resolved is not offered.
        }
      }
    }

    await Future.wait(<Future<void>>[
      for (int i = 0; i < math.min(workers, servers.length); i++) worker(),
    ]);
    final List<_DeclaredQuality> working = <_DeclaredQuality>[
      for (final _DeclaredQuality? quality in qualities) ?quality,
    ];
    // One row per real quality: duplicate servers for the same quality are
    // merged and the best one (fastest, then with a known size) is kept. The
    // label states the quality the link really has, so a 720p stream that the
    // source declares as 1080p is offered as 720p with the 720p size.
    final Map<String, ProbedQuality> byLabel = <String, ProbedQuality>{};
    for (final _DeclaredQuality quality in working) {
      final String label = quality.height > 0
          ? '${quality.height}p'
          : _realLabel(quality.raw);
      final ProbedQuality candidate = ProbedQuality(
        height: quality.height,
        label: label,
        bytes: quality.bytes,
        approximate: quality.bytes != null,
        entryTag: quality.entryTag,
        speedBps: quality.speedBps,
      );
      final ProbedQuality? existing = byLabel[label];
      if (existing == null || _faster(candidate, existing)) {
        byLabel[label] = candidate;
      }
    }
    return DownloadEstimate(
      qualities: byLabel.values.toList(growable: false),
      duration: duration,
    );
  }

  /// True when [a] is the better server for the same quality: a measured
  /// speed wins over an unknown one, a faster one wins, and a known size wins
  /// over an unknown one.
  static bool _faster(ProbedQuality a, ProbedQuality b) {
    if ((a.speedBps > 0) != (b.speedBps > 0)) return a.speedBps > 0;
    if (a.speedBps != b.speedBps) return a.speedBps > b.speedBps;
    if ((a.bytes != null) != (b.bytes != null)) return a.bytes != null;
    return false;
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
      int bandwidth = stream.bandwidthBps;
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
      final Uri sample = media.segments.isNotEmpty
          ? media.segments.first
          : base;
      final int speedBps = await _sampleSpeed(sample, stream.headers);
      return _HlsFacts(
        height: height,
        duration: duration,
        bytes: bytes,
        approximate: true,
        speedBps: speedBps,
      );
    } on Object {
      return null;
    }
  }

  /// Reads the total length of a file from a tiny ranged request's
  /// `Content-Range` or `Content-Length`, using the download headers.
  Future<int> _rangeLength(Uri? uri, Map<String, String> headers) async {
    if (uri == null || !uri.hasScheme) return 0;
    try {
      final Response<void> response = await _dio.get<void>(
        uri.toString(),
        options: Options(
          responseType: ResponseType.stream,
          headers: <String, String>{
            ...headers,
            HttpHeaders.rangeHeader: 'bytes=0-0',
          },
          receiveTimeout: const Duration(seconds: 6),
          sendTimeout: const Duration(seconds: 6),
          validateStatus: (int? status) => status != null && status < 400,
        ),
      );
      final String? range = response.headers.value('content-range');
      if (range != null) {
        final RegExpMatch? total = RegExp(r'/(\d+)\s*$').firstMatch(range);
        final int? value = int.tryParse(total?.group(1) ?? '');
        if (value != null && value > 0) return value;
      }
      if (response.statusCode == 200) {
        final int value =
            int.tryParse(
              response.headers.value(Headers.contentLengthHeader) ?? '',
            ) ??
            0;
        if (value > 0) return value;
      }
      return 0;
    } on Object {
      return 0;
    }
  }

  /// Measures the throughput of a small ranged read with the same headers the
  /// download uses. A refusal, a timeout or a tiny read returns `0`, so the
  /// fastest mark is shown only when there is a real number behind it.
  Future<int> _sampleSpeed(Uri? uri, Map<String, String> headers) async {
    if (uri == null || !uri.hasScheme) return 0;
    const int sampleBytes = 64 * 1024;
    final Stopwatch clock = Stopwatch()..start();
    try {
      final Response<ResponseBody> response = await _dio.get<ResponseBody>(
        uri.toString(),
        options: Options(
          responseType: ResponseType.stream,
          headers: <String, String>{
            ...headers,
            HttpHeaders.rangeHeader: 'bytes=0-${sampleBytes - 1}',
          },
          receiveTimeout: const Duration(seconds: 3),
          sendTimeout: const Duration(seconds: 3),
          validateStatus: (int? status) => status != null && status < 400,
        ),
      );
      final int status = response.statusCode ?? 0;
      final Stream<List<int>>? stream = response.data?.stream;
      if (stream == null || (status != 200 && status != 206)) {
        if (stream != null) {
          try {
            await stream.listen((_) {}).cancel();
          } on Object {
            // Closing a rejected sample is best effort.
          }
        }
        return 0;
      }
      int bytes = 0;
      await for (final List<int> chunk in stream) {
        bytes += chunk.length;
        if (bytes >= sampleBytes) break;
      }
      clock.stop();
      final int micros = clock.elapsedMicroseconds;
      if (bytes < 8 * 1024 || micros <= 0 || micros > 2500000) return 0;
      return (bytes * 1000000 / micros).round();
    } on Object {
      return 0;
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
class _DeclaredQuality {
  const _DeclaredQuality({
    required this.raw,
    required this.height,
    required this.bytes,
    required this.entryTag,
    required this.speedBps,
  });

  final String raw;
  final int height;
  final int? bytes;
  final String entryTag;
  final int speedBps;
}

@immutable
class _HlsFacts {
  const _HlsFacts({
    required this.height,
    required this.duration,
    required this.bytes,
    required this.approximate,
    required this.speedBps,
  });

  final int height;
  final Duration duration;
  final int? bytes;
  final bool approximate;
  final int speedBps;
}

class _CachedEstimate {
  const _CachedEstimate(this.value, this.storedAt);

  final DownloadEstimate value;
  final DateTime storedAt;
}
