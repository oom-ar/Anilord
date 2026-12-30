import 'dart:ui' show Locale;

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/features/details/domain/details_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const AppNumbers western = AppNumbers(languageCode: 'ar');
  const AppNumbers eastern = AppNumbers(
    languageCode: 'ar',
    digits: AppDigits.arabicIndic,
  );
  final AppLocalizations ar = lookupAppLocalizations(const Locale('ar'));
  final AppLocalizations en = lookupAppLocalizations(const Locale('en'));

  test('a year has no thousands separator', () {
    expect(formatYearPlain(2026, western), '2026');
    expect(formatYearPlain(2026, eastern), '٢٠٢٦');
    expect(formatYearPlain(null, western), '');
  });

  test('a season reads with its year in the app language', () {
    expect(formatSeasonYear('FALL 2026', 2026, arabic: true), 'خريف 2026');
    expect(formatSeasonYear('Fall', 2026, arabic: true), 'خريف 2026');
    expect(formatSeasonYear('winter', 2026, arabic: true), 'شتاء 2026');
    expect(formatSeasonYear('Spring', 2026, arabic: true), 'ربيع 2026');
    expect(formatSeasonYear('Summer', 2026, arabic: true), 'صيف 2026');
    expect(formatSeasonYear('Fall', 2026, arabic: false), 'Fall 2026');
    expect(formatSeasonYear('2026 fall', 2026, arabic: true), 'خريف 2026');
    // A part label stays as written and gains the year once.
    expect(formatSeasonYear('الجزء الثاني', 2026, arabic: true), 'الجزء الثاني 2026');
    expect(formatSeasonYear(null, 2026, arabic: true), '2026');
  });

  test('a long length reads in hours and minutes', () {
    const Duration film = Duration(hours: 2, minutes: 35);
    expect(formatHoursMinutes(film, ar, western), '2 س 35 د');
    expect(formatHoursMinutes(film, en, western), '2 h 35 m');
    expect(
      formatHoursMinutes(const Duration(hours: 2), ar, western),
      '2 س',
    );
    expect(
      formatHoursMinutes(const Duration(minutes: 24), ar, western),
      '24 د',
    );
    expect(formatHoursMinutes(Duration.zero, ar, western), '');
    expect(
      formatEpisodeDuration(film, ar, western, isMovie: true),
      '2 س 35 د',
    );
    expect(
      formatEpisodeDuration(const Duration(minutes: 24), ar, western, isMovie: false),
      '24 د',
    );
    expect(formatEpisodeDuration(null, ar, western, isMovie: true), '');
  });

  test('the title size steps down as the title grows', () {
    expect(titleFontSize(24, 'ون بيس'), 24);
    expect(titleFontSize(24, 'a' * 30), lessThan(24));
    expect(titleFontSize(24, 'a' * 50), lessThan(titleFontSize(24, 'a' * 30)));
    expect(titleFontSize(24, 'a' * 90), lessThan(titleFontSize(24, 'a' * 50)));
    expect(titleFontSize(24, 'a' * 150), lessThan(titleFontSize(24, 'a' * 90)));
  });
}
