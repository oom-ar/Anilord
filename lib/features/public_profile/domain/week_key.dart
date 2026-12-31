/// The public week runs from Saturday 00:00 UTC to the next Saturday 00:00
/// UTC. Keys are the UTC date of that Saturday, for example `2026-12-26`.
DateTime startOfWeekUtc(DateTime now) {
  final DateTime utc = now.toUtc();
  final int delta = (utc.weekday - DateTime.saturday + 7) % 7;
  return DateTime.utc(utc.year, utc.month, utc.day - delta);
}

String weekKeyOf(DateTime day) {
  final DateTime utc = day.toUtc();
  final String year = utc.year.toString().padLeft(4, '0');
  final String month = utc.month.toString().padLeft(2, '0');
  final String date = utc.day.toString().padLeft(2, '0');
  return '$year-$month-$date';
}

String currentWeekKey(DateTime now) => weekKeyOf(startOfWeekUtc(now));

String previousWeekKey(DateTime now) =>
    weekKeyOf(startOfWeekUtc(now).subtract(const Duration(days: 7)));

DateTime nextWeekStartUtc(DateTime now) =>
    startOfWeekUtc(now).add(const Duration(days: 7));

Duration untilNextWeek(DateTime now) {
  final Duration remaining = nextWeekStartUtc(now).difference(now.toUtc());
  return remaining.isNegative ? Duration.zero : remaining;
}
