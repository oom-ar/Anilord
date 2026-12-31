import 'package:anilord/features/game/domain/game_catalog.dart';

/// Live counters for one account, mirrored from `users/{uid}/gameStats/main`.
class GameStats {
  const GameStats({
    this.totalSeconds = 0,
    this.totalEpisodes = 0,
    this.totalMovies = 0,
    this.nightEpisodes = 0,
    this.totalSeasons = 0,
    this.totalCompleted = 0,
    this.libraryCount = 0,
    this.totalComments = 0,
    this.totalVotes = 0,
    this.purchases = 0,
    this.badges = 0,
    this.weeklyClaims = 0,
    this.bestRank = 0,
    this.genres = const <String>{},
    this.days = const <String, PeriodCounters>{},
    this.weeks = const <String, PeriodCounters>{},
    this.months = const <String, PeriodCounters>{},
    this.years = const <String, PeriodCounters>{},
  });

  final int totalSeconds;
  final int totalEpisodes;
  final int totalMovies;
  final int nightEpisodes;
  final int totalSeasons;
  final int totalCompleted;
  final int libraryCount;
  final int totalComments;
  final int totalVotes;
  final int purchases;
  final int badges;
  final int weeklyClaims;
  final int bestRank;
  final Set<String> genres;
  final Map<String, PeriodCounters> days;
  final Map<String, PeriodCounters> weeks;
  final Map<String, PeriodCounters> months;
  final Map<String, PeriodCounters> years;

  static GameStats fromMap(Map<String, dynamic>? raw) {
    if (raw == null) return const GameStats();
    int readInt(String key) => (raw[key] as num?)?.toInt() ?? 0;
    Map<String, PeriodCounters> readPeriods(String key) {
      final Object? value = raw[key];
      if (value is! Map) return <String, PeriodCounters>{};
      return <String, PeriodCounters>{
        for (final MapEntry<Object?, Object?> entry in value.entries)
          if (entry.key is String && entry.value is Map)
            entry.key! as String: PeriodCounters.fromMap(
              (entry.value! as Map).cast<String, dynamic>(),
            ),
      };
    }

    final Object? genresRaw = raw['genres'];
    return GameStats(
      totalSeconds: readInt('totalSeconds'),
      totalEpisodes: readInt('totalEpisodes'),
      totalMovies: readInt('totalMovies'),
      nightEpisodes: readInt('nightEpisodes'),
      totalSeasons: readInt('totalSeasons'),
      totalCompleted: readInt('totalCompleted'),
      libraryCount: readInt('libraryCount'),
      totalComments: readInt('totalComments'),
      totalVotes: readInt('totalVotes'),
      purchases: readInt('purchases'),
      badges: readInt('badges'),
      weeklyClaims: readInt('weeklyClaims'),
      bestRank: readInt('bestRank'),
      genres: <String>{
        if (genresRaw is Map)
          for (final Object? name in genresRaw.keys)
            if (name is String && name.isNotEmpty) name,
      },
      days: readPeriods('days'),
      weeks: readPeriods('weeks'),
      months: readPeriods('months'),
      years: readPeriods('years'),
    );
  }

  Map<String, dynamic> toMap([Object? updatedAt]) => <String, dynamic>{
    'totalSeconds': totalSeconds,
    'totalEpisodes': totalEpisodes,
    'totalMovies': totalMovies,
    'nightEpisodes': nightEpisodes,
    'totalSeasons': totalSeasons,
    'totalCompleted': totalCompleted,
    'libraryCount': libraryCount,
    'totalComments': totalComments,
    'totalVotes': totalVotes,
    'purchases': purchases,
    'badges': badges,
    'weeklyClaims': weeklyClaims,
    'bestRank': bestRank,
    'genres': <String, bool>{for (final String g in genres) g: true},
    'days': <String, dynamic>{
      for (final MapEntry<String, PeriodCounters> e in days.entries)
        e.key: e.value.toMap(),
    },
    'weeks': <String, dynamic>{
      for (final MapEntry<String, PeriodCounters> e in weeks.entries)
        e.key: e.value.toMap(),
    },
    'months': <String, dynamic>{
      for (final MapEntry<String, PeriodCounters> e in months.entries)
        e.key: e.value.toMap(),
    },
    'years': <String, dynamic>{
      for (final MapEntry<String, PeriodCounters> e in years.entries)
        e.key: e.value.toMap(),
    },
    'updatedAt': updatedAt ?? DateTime.now().toUtc().toIso8601String(),
  };
}

/// Counters inside one period bucket. All additive values are integers;
/// [genres] is the set of genre names seen in that period.
class PeriodCounters {
  const PeriodCounters({
    this.logins = 0,
    this.episodes = 0,
    this.animeEpisodes = 0,
    this.dubbedEpisodes = 0,
    this.cartoonEpisodes = 0,
    this.nightEpisodes = 0,
    this.seconds = 0,
    this.movies = 0,
    this.libraryAdds = 0,
    this.votes = 0,
    this.comments = 0,
    this.seasons = 0,
    this.completedWorks = 0,
    this.genres = const <String>{},
  });

  final int logins;
  final int episodes;
  final int animeEpisodes;
  final int dubbedEpisodes;
  final int cartoonEpisodes;
  final int nightEpisodes;
  final int seconds;
  final int movies;
  final int libraryAdds;
  final int votes;
  final int comments;
  final int seasons;
  final int completedWorks;
  final Set<String> genres;

  static PeriodCounters fromMap(Map<String, dynamic> raw) {
    int readInt(String key) => (raw[key] as num?)?.toInt() ?? 0;
    final Object? genresRaw = raw['g'];
    return PeriodCounters(
      logins: readInt('l'),
      episodes: readInt('ep'),
      animeEpisodes: readInt('an'),
      dubbedEpisodes: readInt('du'),
      cartoonEpisodes: readInt('ca'),
      nightEpisodes: readInt('ni'),
      seconds: readInt('sec'),
      movies: readInt('mv'),
      libraryAdds: readInt('li'),
      votes: readInt('vo'),
      comments: readInt('co'),
      seasons: readInt('se'),
      completedWorks: readInt('cw'),
      genres: <String>{
        if (genresRaw is Map)
          for (final Object? g in genresRaw.keys)
            if (g is String && g.isNotEmpty) g,
      },
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'l': logins,
    'ep': episodes,
    'an': animeEpisodes,
    'du': dubbedEpisodes,
    'ca': cartoonEpisodes,
    'ni': nightEpisodes,
    'sec': seconds,
    'mv': movies,
    'li': libraryAdds,
    'vo': votes,
    'co': comments,
    'se': seasons,
    'cw': completedWorks,
    'g': <String, bool>{for (final String g in genres) g: true},
  };
}

/// The claim id of a task in the period that contains [now].
/// The same string is derived by the rules: `taskId_periodKey`.
String periodKeyFor(TaskSection section, DateTime now) => switch (section) {
  TaskSection.daily => dayKeyOf(now),
  TaskSection.weekly => weekKeyOf(now),
  TaskSection.monthly => monthKeyOf(now),
  TaskSection.yearly => yearKeyOf(now),
  TaskSection.once => 'once',
};

String claimIdFor(TaskDef task, DateTime now) =>
    '${task.id}_${periodKeyFor(task.section, now)}';

String dailyBonusClaimId(DateTime now) => 'dailyBonus_${dayKeyOf(now)}';

/// When the current period ends (UTC), or null for one-time tasks.
DateTime? periodEndFor(TaskSection section, DateTime now) => switch (section) {
  TaskSection.daily => endOfDayUtc(now),
  TaskSection.weekly => endOfWeekUtc(now),
  TaskSection.monthly => endOfMonthUtc(now),
  TaskSection.yearly => endOfYearUtc(now),
  TaskSection.once => null,
};

/// Extra account facts the once tasks need. They are not counters.
class GameFlags {
  const GameFlags({
    this.hasAvatar = false,
    this.hasCover = false,
    this.hasBio = false,
    this.hasFrame = false,
  });

  final bool hasAvatar;
  final bool hasCover;
  final bool hasBio;
  final bool hasFrame;
}

int _periodValue(PeriodCounters c, TaskMetric metric) => switch (metric) {
  TaskMetric.loginDays => c.logins,
  TaskMetric.episodes => c.episodes,
  TaskMetric.animeEpisodes => c.animeEpisodes,
  TaskMetric.dubbedEpisodes => c.dubbedEpisodes,
  TaskMetric.cartoonEpisodes => c.cartoonEpisodes,
  TaskMetric.nightEpisodes => c.nightEpisodes,
  TaskMetric.minutes => c.seconds ~/ 60,
  TaskMetric.movies => c.movies,
  TaskMetric.libraryAdds => c.libraryAdds,
  TaskMetric.genres => c.genres.length,
  TaskMetric.votes => c.votes,
  TaskMetric.comments => c.comments,
  TaskMetric.seasons => c.seasons,
  TaskMetric.completedWorks => c.completedWorks,
  _ => 0,
};

PeriodCounters _bucket(GameStats stats, TaskSection section, DateTime now) {
  final Map<String, PeriodCounters> map = switch (section) {
    TaskSection.daily => stats.days,
    TaskSection.weekly => stats.weeks,
    TaskSection.monthly => stats.months,
    TaskSection.yearly => stats.years,
    TaskSection.once => stats.years,
  };
  final String key = periodKeyFor(section, now);
  return map[key] ?? const PeriodCounters();
}

/// How far [task] is toward its target with the current [stats].
int taskProgressValue({
  required TaskDef task,
  required GameStats stats,
  required DateTime now,
  GameFlags flags = const GameFlags(),
}) {
  if (task.metric == TaskMetric.dailyBonus) return 0;
  if (task.metric == TaskMetric.secret) {
    return stats.totalEpisodes >= task.target ? 1 : 0;
  }
  if (task.section == TaskSection.once) {
    return switch (task.metric) {
      TaskMetric.loginDays => stats.days.values.any((c) => c.logins > 0) ? 1 : 0,
      TaskMetric.hasAvatar => flags.hasAvatar ? 1 : 0,
      TaskMetric.hasCover => flags.hasCover ? 1 : 0,
      TaskMetric.hasBio => flags.hasBio ? 1 : 0,
      TaskMetric.hasFrame => flags.hasFrame ? 1 : 0,
      TaskMetric.bestRank =>
        stats.bestRank > 0 && stats.bestRank <= task.target
            ? 1
            : 0,
      TaskMetric.purchases => stats.purchases,
      TaskMetric.badges => stats.badges,
      TaskMetric.totalEpisodes => stats.totalEpisodes,
      TaskMetric.totalMinutes => stats.totalSeconds ~/ 60,
      TaskMetric.totalMovies => stats.totalMovies,
      TaskMetric.totalLibrary => stats.libraryCount,
      TaskMetric.totalComments => stats.totalComments,
      TaskMetric.totalVotes => stats.totalVotes,
      TaskMetric.totalSeasons => stats.totalSeasons,
      TaskMetric.totalCompleted => stats.totalCompleted,
      TaskMetric.genres => stats.genres.length,
      TaskMetric.weeklyCompletions => stats.weeklyClaims,
      _ => 0,
    };
  }
  final PeriodCounters bucket = _bucket(stats, task.section, now);
  if (task.section == TaskSection.yearly) {
    switch (task.metric) {
      case TaskMetric.totalEpisodes:
        return stats.totalEpisodes;
      case TaskMetric.totalMinutes:
        return stats.totalSeconds ~/ 60;
      case TaskMetric.totalMovies:
        return stats.totalMovies;
      case TaskMetric.totalLibrary:
        return stats.libraryCount;
      case TaskMetric.totalComments:
        return stats.totalComments;
      case TaskMetric.totalVotes:
        return stats.totalVotes;
      case TaskMetric.totalSeasons:
        return stats.totalSeasons;
      case TaskMetric.totalCompleted:
        return stats.totalCompleted;
      case TaskMetric.genres:
        return stats.genres.length;
      default:
        break;
    }
  }
  return _periodValue(bucket, task.metric);
}

int _clampProgress(int value, int target) =>
    target <= 0 ? 0 : (value < 0 ? 0 : (value > target ? target : value));

class TaskProgress {
  const TaskProgress({
    required this.task,
    required this.value,
    required this.claimed,
    required this.now,
  });

  final TaskDef task;
  final int value;
  final bool claimed;
  final DateTime now;

  int get target => task.target;
  int get clamped => _clampProgress(value, target);
  double get ratio => target <= 0 ? 0 : (clamped / target).clamp(0.0, 1.0);
  bool get complete => clamped >= target;
  bool get claimable => complete && !claimed;
  String get claimId => claimIdFor(task, now);
  Duration? get remaining {
    final DateTime? end = periodEndFor(task.section, now);
    if (end == null) return null;
    final Duration left = end.difference(now.toUtc());
    return left.isNegative ? Duration.zero : left;
  }
}

/// Consecutive UTC days with at least one sign-in, counting back from today.
/// If today has no sign-in yet, yesterday ends the streak.
int loginStreak(GameStats stats, DateTime now) {
  bool hasLogin(DateTime day) =>
      (stats.days[dayKeyOf(day)]?.logins ?? 0) > 0;
  DateTime cursor = startOfDayUtc(now);
  if (!hasLogin(cursor)) {
    cursor = cursor.subtract(const Duration(days: 1));
    if (!hasLogin(cursor)) return 0;
  }
  int streak = 0;
  while (hasLogin(cursor)) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
    if (streak > 4000) break;
  }
  return streak;
}

/// Progress for one game badge, 0..target.
int badgeProgressValue(
  GameBadgeDef badge,
  GameStats stats,
  DateTime now,
) {
  final int value = switch (badge.metric) {
    TaskMetric.genres => stats.genres.length,
    TaskMetric.totalEpisodes => stats.totalEpisodes,
    TaskMetric.totalMovies => stats.totalMovies,
    TaskMetric.totalLibrary => stats.libraryCount,
    TaskMetric.totalSeasons => stats.totalSeasons,
    TaskMetric.nightEpisodes => stats.nightEpisodes,
    TaskMetric.weeklyCompletions => stats.weeklyClaims,
    TaskMetric.loginDays =>
      badge.id == 'committed' ? loginStreak(stats, now) : stats.days.length,
    _ => 0,
  };
  return _clampProgress(value, badge.target);
}

List<TaskProgress> buildTaskProgress({
  required GameStats stats,
  required Set<String> claimedIds,
  required DateTime now,
  GameFlags flags = const GameFlags(),
}) {
  return <TaskProgress>[
    for (final TaskDef task in kTasks)
      TaskProgress(
        task: task,
        value: taskProgressValue(
          task: task,
          stats: stats,
          now: now,
          flags: flags,
        ),
        claimed: claimedIds.contains(claimIdFor(task, now)),
        now: now,
      ),
  ];
}

int dailyCompletedCount({
  required List<TaskProgress> progress,
  required DateTime now,
}) {
  return progress
      .where(
        (TaskProgress p) =>
            p.task.section == TaskSection.daily &&
            (p.claimed || p.claimable),
      )
      .length;
}

int readyTaskCount(List<TaskProgress> progress) =>
    progress.where((TaskProgress p) => p.claimable).length;

/// For a completed task, the reward comes from the local catalog. The rules
/// check the same value against the uploaded catalog document.
int rewardForClaim({
  required String taskId,
  required DateTime now,
}) {
  if (taskId == 'dailyBonus' || taskId == dailyBonusClaimId(now)) {
    return kDailyBonusReward;
  }
  return kTasksById[taskId]?.reward ?? 0;
}
