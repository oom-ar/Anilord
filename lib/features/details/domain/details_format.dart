import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';

/// A year as a plain number: never grouped with a thousands separator, so
/// 2026 reads `2026` and never `2,026`.
String formatYearPlain(int? year, AppNumbers numbers) =>
    year == null ? '' : numbers.text('$year');

/// The season with its year, e.g. «خريف 2026» / «Fall 2026».
///
/// English season names from the catalogue (FALL, Winter, Spring, Summer) are
/// written in the app language. A season that is already a label such as
/// «الجزء الثاني» is kept as written. The year is appended only when the
/// label does not already carry it.
String formatSeasonYear(
  String? season,
  int? year, {
  required bool arabic,
}) {
  final String raw = (season ?? '').trim();
  final String plainYear = year == null ? '' : '$year';
  if (raw.isEmpty) return plainYear;
  final String folded = raw.toLowerCase();
  String? named;
  if (folded.contains('winter') || raw.contains('شتاء')) {
    named = arabic ? 'شتاء' : 'Winter';
  } else if (folded.contains('spring') || raw.contains('ربيع')) {
    named = arabic ? 'ربيع' : 'Spring';
  } else if (folded.contains('summer') || raw.contains('صيف')) {
    named = arabic ? 'صيف' : 'Summer';
  } else if (folded.contains('fall') ||
      folded.contains('autumn') ||
      raw.contains('خريف')) {
    named = arabic ? 'خريف' : 'Fall';
  }
  if (named != null) {
    // A source may write «Fall 2026» or «2026 Fall»: keep the year once.
    final RegExpMatch? inSeason = RegExp(r'(19|20)\d{2}').firstMatch(raw);
    final String seasonYear = inSeason?.group(0) ?? plainYear;
    return seasonYear.isEmpty ? named : '$named $seasonYear';
  }
  if (plainYear.isEmpty || raw.contains(plainYear)) return raw;
  return '$raw $plainYear';
}

/// A long length as hours and minutes: «2 س 35 د» / «2 h 35 m».
String formatHoursMinutes(
  Duration duration,
  AppLocalizations l10n,
  AppNumbers numbers,
) {
  if (duration <= Duration.zero) return '';
  final int totalMinutes = duration.inMinutes;
  final int hours = totalMinutes ~/ 60;
  final int minutes = totalMinutes % 60;
  if (hours <= 0) return numbers.text(l10n.durationMinutes(totalMinutes));
  if (minutes == 0) return numbers.text(l10n.durationHoursOnly(hours));
  return numbers.text(l10n.durationHours(hours, minutes));
}

/// A duration for an episode card: hours and minutes for films, plain minutes
/// for a normal episode.
String formatEpisodeDuration(
  Duration? duration,
  AppLocalizations l10n,
  AppNumbers numbers, {
  required bool isMovie,
}) {
  if (duration == null || duration <= Duration.zero) return '';
  if (isMovie || duration.inMinutes >= 60) {
    return formatHoursMinutes(duration, l10n, numbers);
  }
  return numbers.text(l10n.durationMinutes(duration.inMinutes));
}

/// Steps the title size down as the title grows, so a long title stays whole
/// on a phone width instead of being cut after a few words.
double titleFontSize(double base, String title) {
  final int length = title.trim().length;
  if (length <= 24) return base;
  if (length <= 44) return base * 0.88;
  if (length <= 70) return base * 0.79;
  if (length <= 110) return base * 0.72;
  return base * 0.66;
}
