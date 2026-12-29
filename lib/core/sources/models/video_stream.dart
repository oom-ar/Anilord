import 'package:anilord/core/sources/models/enums.dart';
import 'package:flutter/foundation.dart';

/// A subtitle track published beside a stream.
@immutable
class VideoSubtitle {
  const VideoSubtitle({required this.url, required this.language});

  final String url;

  /// Language label as published, e.g. `العربية`.
  final String language;

  Map<String, Object?> toJson() => <String, Object?>{
    'url': url,
    'language': language,
  };

  static VideoSubtitle fromJson(Map<String, Object?> json) => VideoSubtitle(
    url: json['url'] as String? ?? '',
    language: json['language'] as String? ?? '',
  );

  @override
  bool operator ==(Object other) =>
      other is VideoSubtitle && other.url == url && other.language == language;

  @override
  int get hashCode => Object.hash(url, language);
}

/// One playable rendition of an episode.
@immutable
class VideoStream {
  const VideoStream({
    required this.url,
    required this.quality,
    required this.format,
    this.headers = const <String, String>{},
    this.subtitles = const <VideoSubtitle>[],
    this.unresolved = false,
    this.bandwidthBps = 0,
  });

  final String url;

  /// Quality label, e.g. `1080p` or `auto`.
  final String quality;
  final VideoFormat format;

  /// Headers the media host requires (referer, origin, user agent).
  final Map<String, String> headers;
  final List<VideoSubtitle> subtitles;

  /// Bitrate in bits per second published by the master playlist for this
  /// rendition, `0` when the source did not publish one.
  final int bandwidthBps;

  /// True when [url] is the link the source declared (a mirror page or an
  /// intermediate link) and it must be extracted and verified before playing
  /// or downloading. Declared entries are listed in full without probing.
  final bool unresolved;

  /// Number of pixels the quality label advertises, `0` when it names none.
  int get qualityRank => rankOf(quality);

  /// Reads a height out of any label a source may use — `480`, `480p`, `HD`,
  /// `FHD`, `4K`, Arabic labels, or text containing one of them — so settings
  /// and streams can be compared without knowing each source's wording.
  static int rankOf(String label) {
    final String text = label.toLowerCase().replaceAll('ي', 'ى');
    final int? explicit = int.tryParse(
      RegExp(r'\d+').firstMatch(text)?.group(0) ?? '',
    );
    if (text.contains('8k')) return 4320;
    if (text.contains('4k') ||
        text.contains('uhd') ||
        text.contains('2160')) {
      return 2160;
    }
    if (text.contains('1440') || text.contains('2k')) return 1440;
    if (text.contains('fhd') ||
        text.contains('full hd') ||
        text.contains('فل اتش دي') ||
        text.contains('فل اتش') ||
        text.contains('كامل')) {
      return 1080;
    }
    if (text.contains('720') ||
        text.contains('hd') ||
        text.contains('اتش دي') ||
        text.contains('عالية') ||
        text.contains('عالىة') ||
        text.contains('عالي') ||
        text.contains('عالى')) {
      // `720p`, `HD`, `HD 720` and Arabic «عالية» all mean 720 when no
      // larger number was written beside them.
      if (explicit != null && explicit >= 360) return explicit;
      return 720;
    }
    if (text.contains('480') ||
        text.contains('sd') ||
        text.contains('متوسطة') ||
        text.contains('متوسط')) {
      if (explicit != null && explicit >= 360) return explicit;
      return 480;
    }
    if (text.contains('360') ||
        text.contains('منخفضة') ||
        text.contains('منخفض')) {
      if (explicit != null && explicit >= 360) return explicit;
      return 360;
    }
    if (explicit != null) return explicit;
    return 0;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'url': url,
    'quality': quality,
    'format': format.name,
    'headers': headers,
    'subtitles': [for (final subtitle in subtitles) subtitle.toJson()],
    'unresolved': unresolved,
    'bandwidthBps': bandwidthBps,
  };

  static VideoStream fromJson(Map<String, Object?> json) => VideoStream(
    url: json['url'] as String? ?? '',
    quality: json['quality'] as String? ?? '',
    format: VideoFormat.values.firstWhere(
      (format) => format.name == json['format'],
      orElse: () => VideoFormat.other,
    ),
    headers: <String, String>{
      for (final entry in (json['headers'] as Map? ?? const {}).entries)
        entry.key.toString(): entry.value.toString(),
    },
    subtitles: <VideoSubtitle>[
      for (final item in (json['subtitles'] as List? ?? const <Object?>[]))
        if (item is Map) VideoSubtitle.fromJson(item.cast<String, Object?>()),
    ],
    unresolved: json['unresolved'] as bool? ?? false,
    bandwidthBps: (json['bandwidthBps'] as num?)?.toInt() ?? 0,
  );

  @override
  bool operator ==(Object other) =>
      other is VideoStream &&
      other.url == url &&
      other.quality == quality &&
      other.format == format &&
      other.unresolved == unresolved &&
      other.bandwidthBps == bandwidthBps &&
      mapEquals(other.headers, headers) &&
      listEquals(other.subtitles, subtitles);

  @override
  int get hashCode => Object.hash(
    url,
    quality,
    format,
    unresolved,
    bandwidthBps,
    Object.hashAllUnordered(headers.entries.map((e) => e.key + e.value)),
    Object.hashAll(subtitles),
  );
}

/// A mirror of one episode: every rendition that mirror publishes.
@immutable
class VideoServer {
  const VideoServer({required this.streams, this.complete = true});

  final List<VideoStream> streams;

  /// False when the source could not read its whole declared list. Such a
  /// list is never cached with the normal lifetime.
  final bool complete;

  bool get isEmpty => streams.isEmpty;

  /// The rendition the player should try first.
  VideoStream? get best {
    if (streams.isEmpty) return null;
    final sorted = [...streams]
      ..sort((a, b) => b.qualityRank.compareTo(a.qualityRank));
    return sorted.first;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'streams': [for (final stream in streams) stream.toJson()],
    'complete': complete,
  };

  static VideoServer fromJson(Map<String, Object?> json) => VideoServer(
    streams: <VideoStream>[
      for (final item in (json['streams'] as List? ?? const <Object?>[]))
        if (item is Map) VideoStream.fromJson(item.cast<String, Object?>()),
    ],
    complete: json['complete'] as bool? ?? true,
  );

  @override
  bool operator ==(Object other) =>
      other is VideoServer &&
      complete == other.complete &&
      listEquals(other.streams, streams);

  @override
  int get hashCode => Object.hash(complete, Object.hashAll(streams));
}

/// A quality label normalised to a height when it names one, so `FHD`,
/// `Full HD`, `1080` and `1080p` all become `1080p`. An unknown label is kept
/// as the source wrote it instead of dropping the entry.
String normalizedQualityLabel(String raw) {
  final String clean = raw.trim();
  if (clean.isEmpty) return '';
  final int rank = VideoStream.rankOf(clean);
  if (rank > 0) return '${rank}p';
  return clean;
}
