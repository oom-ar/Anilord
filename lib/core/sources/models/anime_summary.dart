import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/support/json_x.dart';
import 'package:flutter/foundation.dart';

int? _validYear(int? year) =>
    year != null && year >= 1900 && year <= 2100 ? year : null;

/// A title as shown in every list of the app.
@immutable
class AnimeSummary {
  const AnimeSummary({
    required this.ref,
    required this.title,
    required this.coverUrl,
    this.alternativeTitle,
    this.bannerUrl,
    this.genres = const <String>[],
    this.rating,
    this.status = AnimeStatus.unknown,
    this.type = AnimeType.unknown,
    this.year,
    this.totalEpisodes,
    this.dubbed = false,
  });

  final AnimeRef ref;
  final String title;
  final String? alternativeTitle;

  /// Poster for the title; empty when a source publishes no artwork.
  final String coverUrl;
  final String? bannerUrl;
  final List<String> genres;
  final double? rating;
  final AnimeStatus status;
  final AnimeType type;
  final int? year;

  /// Episode count when the source publishes one.
  final int? totalEpisodes;

  /// True when the source marks this entry as a dubbed version.
  final bool dubbed;

  AnimeSummary copyWith({
    AnimeRef? ref,
    String? title,
    String? alternativeTitle,
    String? coverUrl,
    String? bannerUrl,
    List<String>? genres,
    double? rating,
    AnimeStatus? status,
    AnimeType? type,
    int? year,
    int? totalEpisodes,
    bool? dubbed,
  }) {
    return AnimeSummary(
      ref: ref ?? this.ref,
      title: title ?? this.title,
      alternativeTitle: alternativeTitle ?? this.alternativeTitle,
      coverUrl: coverUrl ?? this.coverUrl,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      genres: genres ?? this.genres,
      rating: rating ?? this.rating,
      status: status ?? this.status,
      type: type ?? this.type,
      year: year ?? this.year,
      totalEpisodes: totalEpisodes ?? this.totalEpisodes,
      dubbed: dubbed ?? this.dubbed,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'ref': ref.toJson(),
    'title': title,
    'alternativeTitle': alternativeTitle,
    'coverUrl': coverUrl,
    'bannerUrl': bannerUrl,
    'genres': genres,
    'rating': rating,
    'status': status.toJson(),
    'type': type.toJson(),
    'year': year,
    'totalEpisodes': totalEpisodes,
    'dubbed': dubbed,
  };

  static AnimeSummary fromJson(Map<String, Object?> json) => AnimeSummary(
    ref: AnimeRef.fromJson(
      (json['ref'] as Map? ?? const <String, Object?>{})
          .cast<String, Object?>(),
    ),
    title: json['title'] as String? ?? '',
    alternativeTitle: cleanSourceText(json['alternativeTitle'] as String?),
    coverUrl: json['coverUrl'] as String? ?? '',
    bannerUrl: cleanSourceText(json['bannerUrl'] as String?),
    genres: <String>[
      for (final Object? genre
          in (json['genres'] as List? ?? const <Object?>[]))
        if (cleanSourceText(genre?.toString()) case final String value) value,
    ],
    rating: (json['rating'] as num?) != null &&
            (json['rating'] as num) > 0
        ? (json['rating'] as num).toDouble()
        : null,
    status: AnimeStatus.fromJson(json['status']),
    type: AnimeType.fromJson(json['type']),
    year: _validYear((json['year'] as num?)?.toInt()),
    totalEpisodes: (json['totalEpisodes'] as num?) != null &&
            (json['totalEpisodes'] as num) > 0
        ? (json['totalEpisodes'] as num).toInt()
        : null,
    dubbed: json['dubbed'] == true,
  );

  @override
  bool operator ==(Object other) =>
      other is AnimeSummary &&
      other.ref == ref &&
      other.title == title &&
      other.alternativeTitle == alternativeTitle &&
      other.coverUrl == coverUrl &&
      other.bannerUrl == bannerUrl &&
      listEquals(other.genres, genres) &&
      other.rating == rating &&
      other.status == status &&
      other.type == type &&
      other.year == year &&
      other.totalEpisodes == totalEpisodes &&
      other.dubbed == dubbed;

  @override
  int get hashCode => Object.hash(
    ref,
    title,
    alternativeTitle,
    coverUrl,
    bannerUrl,
    Object.hashAll(genres),
    rating,
    status,
    type,
    year,
    totalEpisodes,
    dubbed,
  );
}
