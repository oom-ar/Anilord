/// The game catalog: tasks, badges and shop items.
///
/// Pure Dart on purpose. The same definitions drive the UI, the rules catalog
/// uploader (`tools/export_game_catalog.dart`) and the unit tests.
library;

// ------------------------------------------------------------------ periods

/// The public week runs from Saturday 00:00 UTC to the next Saturday 00:00 UTC
/// (same as the leaderboard). Every other period is UTC too.
DateTime startOfWeekUtc(DateTime now) {
  final DateTime utc = now.toUtc();
  final int delta = (utc.weekday - DateTime.saturday + 7) % 7;
  return DateTime.utc(utc.year, utc.month, utc.day - delta);
}

String _two(int value) => value.toString().padLeft(2, '0');

String dayKeyOf(DateTime day) {
  final DateTime utc = day.toUtc();
  return '${utc.year.toString().padLeft(4, '0')}-${_two(utc.month)}-${_two(utc.day)}';
}

String weekKeyOf(DateTime day) => dayKeyOf(startOfWeekUtc(day));

String monthKeyOf(DateTime day) {
  final DateTime utc = day.toUtc();
  return '${utc.year.toString().padLeft(4, '0')}-${_two(utc.month)}';
}

String yearKeyOf(DateTime day) => day.toUtc().year.toString().padLeft(4, '0');

DateTime startOfDayUtc(DateTime now) {
  final DateTime utc = now.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day);
}

DateTime endOfDayUtc(DateTime now) => startOfDayUtc(now).add(const Duration(days: 1));
DateTime endOfWeekUtc(DateTime now) =>
    startOfWeekUtc(now).add(const Duration(days: 7));
DateTime endOfMonthUtc(DateTime now) {
  final DateTime utc = now.toUtc();
  return DateTime.utc(utc.year, utc.month + 1, 1);
}

DateTime endOfYearUtc(DateTime now) => DateTime.utc(now.toUtc().year + 1, 1, 1);

// -------------------------------------------------------------------- tasks

enum TaskSection { daily, weekly, monthly, yearly, once }

extension TaskSectionX on TaskSection {
  String get key => name;
  int get order => index;
}

enum TaskMetric {
  loginDays,
  episodes,
  animeEpisodes,
  dubbedEpisodes,
  cartoonEpisodes,
  nightEpisodes,
  minutes,
  movies,
  libraryAdds,
  genres,
  votes,
  comments,
  seasons,
  completedWorks,
  totalEpisodes,
  totalMinutes,
  totalMovies,
  totalLibrary,
  totalComments,
  totalVotes,
  totalSeasons,
  totalCompleted,
  weeklyCompletions,
  hasAvatar,
  hasCover,
  hasBio,
  hasFrame,
  bestRank,
  purchases,
  badges,
  secret,
  dailyBonus,
}

enum TaskDifficulty { easy, medium, hard }

enum GameIcon {
  login,
  play,
  movie,
  library,
  clock,
  moon,
  genres,
  vote,
  comment,
  season,
  check,
  account,
  avatar,
  cover,
  bio,
  frame,
  rank,
  shop,
  badge,
  secret,
  gift,
  fire,
  star,
  television,
}

enum TaskAction { home, library, explore, leaderboard, profile, shop, badges, account }

class TaskDef {
  const TaskDef({
    required this.id,
    required this.section,
    required this.metric,
    required this.target,
    required this.reward,
    required this.difficulty,
    required this.icon,
    required this.titleAr,
    required this.titleEn,
    required this.descAr,
    required this.descEn,
    this.action = TaskAction.home,
  });

  final String id;
  final TaskSection section;
  final TaskMetric metric;
  final int target;
  final int reward;
  final TaskDifficulty difficulty;
  final GameIcon icon;
  final String titleAr;
  final String titleEn;
  final String descAr;
  final String descEn;
  final TaskAction action;
}

String _titleAr(TaskMetric metric, int n) => switch (metric) {
  TaskMetric.loginDays => n == 1 ? 'سجّل الدخول اليوم' : 'سجّل الدخول $n أيام',
  TaskMetric.episodes => 'شاهد $n ${n <= 2 ? 'حلقة' : 'حلقات'}',
  TaskMetric.animeEpisodes => 'شاهد $n حلقات أنمي',
  TaskMetric.dubbedEpisodes => 'شاهد $n حلقات مدبلجة',
  TaskMetric.cartoonEpisodes => 'شاهد $n حلقات كرتون',
  TaskMetric.nightEpisodes => 'شاهد $n ${n == 1 ? 'حلقة' : 'حلقات'} ليلاً',
  TaskMetric.minutes => 'شاهد $n دقيقة',
  TaskMetric.movies => 'شاهد $n ${n == 1 ? 'فيلم' : 'أفلام'}',
  TaskMetric.libraryAdds => 'أضف $n ${n == 1 ? 'عملاً' : 'أعمال'} للمكتبة',
  TaskMetric.genres => 'استكشف $n ${n <= 2 ? 'تصنيف' : 'تصنيفات'}',
  TaskMetric.votes => 'صوّت في $n ${n == 1 ? 'تصويت' : 'تصويتات'}',
  TaskMetric.comments => 'اكتب $n ${n == 1 ? 'تعليقاً' : 'تعليقات'}',
  TaskMetric.seasons => 'أنهِ $n ${n == 1 ? 'موسماً' : 'مواسم'}',
  TaskMetric.completedWorks => 'أكمل $n ${n <= 2 ? 'عملاً' : 'أعمال'}',
  TaskMetric.totalEpisodes => 'شاهد $n حلقة إجمالاً',
  TaskMetric.totalMinutes => 'شاهد $n دقيقة إجمالاً',
  TaskMetric.totalMovies => 'شاهد $n فيلماً إجمالاً',
  TaskMetric.totalLibrary => 'اجمع $n عملاً في مكتبتك',
  TaskMetric.totalComments => 'اكتب $n تعليقاً إجمالاً',
  TaskMetric.totalVotes => 'شارك في $n تصويتاً',
  TaskMetric.totalSeasons => 'أنهِ $n موسماً',
  TaskMetric.totalCompleted => 'أكمل $n ${n <= 2 ? 'عملاً' : 'أعمال'}',
  TaskMetric.weeklyCompletions => 'استلم $n مهمة أسبوعية',
  TaskMetric.hasAvatar => 'أضف صورة شخصية',
  TaskMetric.hasCover => 'أضف غلافاً لصفحتك',
  TaskMetric.hasBio => 'اكتب نبذة عنك',
  TaskMetric.hasFrame => 'جهّز إطاراً لصورتك',
  TaskMetric.bestRank => 'ادخل أفضل 10 في المتصدرين',
  TaskMetric.purchases => 'اشترِ أول عنصر من المتجر',
  TaskMetric.badges => 'استلم أول شارة لك',
  TaskMetric.secret => 'مهمة سرية',
  TaskMetric.dailyBonus => 'مكافأة إكمال مهام اليوم',
};

String _titleEn(TaskMetric metric, int n) => switch (metric) {
  TaskMetric.loginDays => n == 1 ? 'Sign in today' : 'Sign in on $n days',
  TaskMetric.episodes => 'Watch $n ${n == 1 ? 'episode' : 'episodes'}',
  TaskMetric.animeEpisodes => 'Watch $n anime episodes',
  TaskMetric.dubbedEpisodes => 'Watch $n dubbed episodes',
  TaskMetric.cartoonEpisodes => 'Watch $n cartoon episodes',
  TaskMetric.nightEpisodes => 'Watch $n ${n == 1 ? 'episode' : 'episodes'} at night',
  TaskMetric.minutes => 'Watch $n minutes',
  TaskMetric.movies => 'Watch $n ${n == 1 ? 'movie' : 'movies'}',
  TaskMetric.libraryAdds => 'Add $n ${n == 1 ? 'title' : 'titles'} to your library',
  TaskMetric.genres => 'Explore $n ${n == 1 ? 'genre' : 'genres'}',
  TaskMetric.votes => 'Vote in $n ${n == 1 ? 'poll' : 'polls'}',
  TaskMetric.comments => 'Write $n ${n == 1 ? 'comment' : 'comments'}',
  TaskMetric.seasons => 'Finish $n ${n == 1 ? 'season' : 'seasons'}',
  TaskMetric.completedWorks => 'Complete $n ${n == 1 ? 'title' : 'titles'}',
  TaskMetric.totalEpisodes => 'Watch $n episodes in total',
  TaskMetric.totalMinutes => 'Watch $n minutes in total',
  TaskMetric.totalMovies => 'Watch $n movies in total',
  TaskMetric.totalLibrary => 'Collect $n titles in your library',
  TaskMetric.totalComments => 'Write $n comments in total',
  TaskMetric.totalVotes => 'Join $n polls',
  TaskMetric.totalSeasons => 'Finish $n seasons',
  TaskMetric.totalCompleted => 'Complete $n ${n == 1 ? 'title' : 'titles'}',
  TaskMetric.weeklyCompletions => 'Claim $n weekly tasks',
  TaskMetric.hasAvatar => 'Add a profile photo',
  TaskMetric.hasCover => 'Add a cover to your page',
  TaskMetric.hasBio => 'Write a short bio',
  TaskMetric.hasFrame => 'Equip a photo frame',
  TaskMetric.bestRank => 'Reach the top 10 on the leaderboard',
  TaskMetric.purchases => 'Buy your first shop item',
  TaskMetric.badges => 'Claim your first badge',
  TaskMetric.secret => 'Secret task',
  TaskMetric.dailyBonus => 'All daily tasks bonus',
};

String _descAr(TaskSection section, TaskMetric metric, int n) {
  final String period = switch (section) {
    TaskSection.daily => 'خلال اليوم (بتوقيت UTC)',
    TaskSection.weekly => 'خلال الأسبوع الحالي (يبدأ السبت)',
    TaskSection.monthly => 'خلال الشهر الحالي',
    TaskSection.yearly => 'خلال السنة الحالية',
    TaskSection.once => 'مرة واحدة فقط',
  };
  if (metric == TaskMetric.secret) {
    return 'أنجز 100 حلقة ثم استلم المكافأة السرية.';
  }
  if (metric == TaskMetric.bestRank) {
    return 'اظهر ضمن أفضل 10 في متصدري الأسبوع لتحصل عليها.';
  }
  if (metric == TaskMetric.dailyBonus) {
    return 'استلم جميع مهام اليوم لتحصل على مكافأة إضافية.';
  }
  return '${_titleAr(metric, n)} — $period.';
}

String _descEn(TaskSection section, TaskMetric metric, int n) {
  final String period = switch (section) {
    TaskSection.daily => 'During today (UTC)',
    TaskSection.weekly => 'During this week (starts Saturday)',
    TaskSection.monthly => 'During this month',
    TaskSection.yearly => 'During this year',
    TaskSection.once => 'One time only',
  };
  if (metric == TaskMetric.secret) {
    return 'Finish 100 episodes, then claim the secret reward.';
  }
  if (metric == TaskMetric.bestRank) {
    return 'Reach the top 10 of this week\'s leaderboard.';
  }
  if (metric == TaskMetric.dailyBonus) {
    return 'Claim every daily task to get a bonus reward.';
  }
  return '${_titleEn(metric, n)} — $period.';
}

TaskAction _actionFor(TaskMetric metric) => switch (metric) {
  TaskMetric.libraryAdds || TaskMetric.totalLibrary => TaskAction.library,
  TaskMetric.genres || TaskMetric.episodes || TaskMetric.animeEpisodes => TaskAction.explore,
  TaskMetric.bestRank => TaskAction.leaderboard,
  TaskMetric.hasAvatar || TaskMetric.hasCover || TaskMetric.hasBio => TaskAction.profile,
  TaskMetric.hasFrame => TaskAction.shop,
  TaskMetric.purchases => TaskAction.shop,
  TaskMetric.badges => TaskAction.badges,
  _ => TaskAction.home,
};

GameIcon _iconFor(TaskMetric metric) => switch (metric) {
  TaskMetric.loginDays => GameIcon.login,
  TaskMetric.episodes || TaskMetric.totalEpisodes => GameIcon.play,
  TaskMetric.animeEpisodes => GameIcon.play,
  TaskMetric.dubbedEpisodes || TaskMetric.cartoonEpisodes => GameIcon.television,
  TaskMetric.nightEpisodes => GameIcon.moon,
  TaskMetric.minutes || TaskMetric.totalMinutes => GameIcon.clock,
  TaskMetric.movies || TaskMetric.totalMovies => GameIcon.movie,
  TaskMetric.libraryAdds || TaskMetric.totalLibrary => GameIcon.library,
  TaskMetric.genres => GameIcon.genres,
  TaskMetric.votes || TaskMetric.totalVotes => GameIcon.vote,
  TaskMetric.comments || TaskMetric.totalComments => GameIcon.comment,
  TaskMetric.seasons || TaskMetric.totalSeasons => GameIcon.season,
  TaskMetric.completedWorks || TaskMetric.totalCompleted => GameIcon.check,
  TaskMetric.weeklyCompletions => GameIcon.fire,
  TaskMetric.hasAvatar => GameIcon.avatar,
  TaskMetric.hasCover => GameIcon.cover,
  TaskMetric.hasBio => GameIcon.bio,
  TaskMetric.hasFrame => GameIcon.frame,
  TaskMetric.bestRank => GameIcon.rank,
  TaskMetric.purchases => GameIcon.shop,
  TaskMetric.badges => GameIcon.badge,
  TaskMetric.secret => GameIcon.secret,
  TaskMetric.dailyBonus => GameIcon.gift,
};

TaskDifficulty _difficultyFor(TaskSection section, int target) {
  if (section == TaskSection.once) return TaskDifficulty.easy;
  return TaskDifficulty.values[(target <= 3 ? 0 : (target <= 15 ? 1 : 2))];
}

List<TaskDef> _buildTasks() {
  final List<TaskDef> tasks = <TaskDef>[];
  void add(
    TaskSection section,
    TaskMetric metric,
    int target,
    int reward, {
    String? id,
    String? titleAr,
    String? titleEn,
    String? descAr,
    String? descEn,
    TaskAction? action,
  }) {
    final String taskId = id ?? '${section.key}${metric.name}${target == 1 ? '' : target}';
    tasks.add(
      TaskDef(
        id: taskId,
        section: section,
        metric: metric,
        target: target,
        reward: reward,
        difficulty: _difficultyFor(section, target),
        icon: _iconFor(metric),
        titleAr: titleAr ?? _titleAr(metric, target),
        titleEn: titleEn ?? _titleEn(metric, target),
        descAr: descAr ?? _descAr(section, metric, target),
        descEn: descEn ?? _descEn(section, metric, target),
        action: action ?? _actionFor(metric),
      ),
    );
  }

  // Daily: 29 tasks, rewards 5–30.
  add(TaskSection.daily, TaskMetric.loginDays, 1, 5);
  add(TaskSection.daily, TaskMetric.episodes, 1, 5);
  add(TaskSection.daily, TaskMetric.episodes, 2, 8);
  add(TaskSection.daily, TaskMetric.episodes, 3, 10);
  add(TaskSection.daily, TaskMetric.animeEpisodes, 2, 10);
  add(TaskSection.daily, TaskMetric.animeEpisodes, 4, 15);
  add(TaskSection.daily, TaskMetric.episodes, 5, 15);
  add(TaskSection.daily, TaskMetric.episodes, 8, 20);
  add(TaskSection.daily, TaskMetric.episodes, 10, 25);
  add(TaskSection.daily, TaskMetric.dubbedEpisodes, 2, 12);
  add(TaskSection.daily, TaskMetric.cartoonEpisodes, 2, 12);
  add(TaskSection.daily, TaskMetric.nightEpisodes, 1, 10);
  add(TaskSection.daily, TaskMetric.nightEpisodes, 3, 18);
  add(TaskSection.daily, TaskMetric.minutes, 10, 6);
  add(TaskSection.daily, TaskMetric.minutes, 20, 10);
  add(TaskSection.daily, TaskMetric.minutes, 30, 14);
  add(TaskSection.daily, TaskMetric.minutes, 60, 22);
  add(TaskSection.daily, TaskMetric.minutes, 90, 28);
  add(TaskSection.daily, TaskMetric.movies, 1, 15);
  add(TaskSection.daily, TaskMetric.movies, 2, 28);
  add(TaskSection.daily, TaskMetric.libraryAdds, 1, 6);
  add(TaskSection.daily, TaskMetric.libraryAdds, 2, 12);
  add(TaskSection.daily, TaskMetric.libraryAdds, 4, 20);
  add(TaskSection.daily, TaskMetric.genres, 1, 8);
  add(TaskSection.daily, TaskMetric.genres, 2, 16);
  add(TaskSection.daily, TaskMetric.genres, 3, 24);
  add(TaskSection.daily, TaskMetric.votes, 1, 8);
  add(TaskSection.daily, TaskMetric.comments, 1, 10);
  add(TaskSection.daily, TaskMetric.comments, 2, 18);

  // Weekly: 32 tasks, rewards 50–200.
  add(TaskSection.weekly, TaskMetric.loginDays, 5, 100);
  add(TaskSection.weekly, TaskMetric.loginDays, 7, 150);
  add(TaskSection.weekly, TaskMetric.episodes, 10, 60);
  add(TaskSection.weekly, TaskMetric.episodes, 20, 90);
  add(TaskSection.weekly, TaskMetric.episodes, 35, 130);
  add(TaskSection.weekly, TaskMetric.episodes, 50, 170);
  add(TaskSection.weekly, TaskMetric.episodes, 80, 200);
  add(TaskSection.weekly, TaskMetric.animeEpisodes, 15, 70);
  add(TaskSection.weekly, TaskMetric.animeEpisodes, 30, 120);
  add(TaskSection.weekly, TaskMetric.dubbedEpisodes, 5, 70);
  add(TaskSection.weekly, TaskMetric.dubbedEpisodes, 15, 120);
  add(TaskSection.weekly, TaskMetric.cartoonEpisodes, 5, 70);
  add(TaskSection.weekly, TaskMetric.cartoonEpisodes, 15, 120);
  add(TaskSection.weekly, TaskMetric.minutes, 120, 70);
  add(TaskSection.weekly, TaskMetric.minutes, 300, 130);
  add(TaskSection.weekly, TaskMetric.minutes, 600, 190);
  add(TaskSection.weekly, TaskMetric.movies, 3, 80);
  add(TaskSection.weekly, TaskMetric.movies, 7, 160);
  add(TaskSection.weekly, TaskMetric.libraryAdds, 3, 60);
  add(TaskSection.weekly, TaskMetric.libraryAdds, 6, 100);
  add(TaskSection.weekly, TaskMetric.genres, 3, 60);
  add(TaskSection.weekly, TaskMetric.genres, 5, 100);
  add(TaskSection.weekly, TaskMetric.genres, 8, 160);
  add(TaskSection.weekly, TaskMetric.nightEpisodes, 5, 80);
  add(TaskSection.weekly, TaskMetric.nightEpisodes, 12, 140);
  add(TaskSection.weekly, TaskMetric.votes, 3, 60);
  add(TaskSection.weekly, TaskMetric.votes, 8, 120);
  add(TaskSection.weekly, TaskMetric.comments, 3, 70);
  add(TaskSection.weekly, TaskMetric.comments, 8, 140);
  add(TaskSection.weekly, TaskMetric.seasons, 1, 150);
  add(TaskSection.weekly, TaskMetric.seasons, 3, 200);
  add(TaskSection.weekly, TaskMetric.completedWorks, 2, 110);

  // Monthly: 22 tasks, rewards 200–600.
  add(TaskSection.monthly, TaskMetric.completedWorks, 5, 250);
  add(TaskSection.monthly, TaskMetric.completedWorks, 10, 400);
  add(TaskSection.monthly, TaskMetric.completedWorks, 20, 600);
  add(TaskSection.monthly, TaskMetric.minutes, 600, 220);
  add(TaskSection.monthly, TaskMetric.minutes, 1500, 350);
  add(TaskSection.monthly, TaskMetric.minutes, 3000, 600);
  add(TaskSection.monthly, TaskMetric.loginDays, 15, 220);
  add(TaskSection.monthly, TaskMetric.loginDays, 20, 300);
  add(TaskSection.monthly, TaskMetric.loginDays, 25, 420);
  add(TaskSection.monthly, TaskMetric.episodes, 100, 250);
  add(TaskSection.monthly, TaskMetric.episodes, 200, 400);
  add(TaskSection.monthly, TaskMetric.episodes, 300, 600);
  add(TaskSection.monthly, TaskMetric.movies, 10, 280);
  add(TaskSection.monthly, TaskMetric.movies, 20, 480);
  add(TaskSection.monthly, TaskMetric.libraryAdds, 5, 200);
  add(TaskSection.monthly, TaskMetric.libraryAdds, 10, 320);
  add(TaskSection.monthly, TaskMetric.genres, 8, 220);
  add(TaskSection.monthly, TaskMetric.genres, 12, 380);
  add(TaskSection.monthly, TaskMetric.nightEpisodes, 20, 350);
  add(TaskSection.monthly, TaskMetric.votes, 10, 260);
  add(TaskSection.monthly, TaskMetric.comments, 10, 260);
  add(TaskSection.monthly, TaskMetric.seasons, 5, 500);

  // Yearly: 16 tasks, rewards 500–3000.
  add(TaskSection.yearly, TaskMetric.totalEpisodes, 500, 800);
  add(TaskSection.yearly, TaskMetric.totalEpisodes, 1000, 1500);
  add(TaskSection.yearly, TaskMetric.totalCompleted, 50, 700);
  add(TaskSection.yearly, TaskMetric.totalCompleted, 100, 1400);
  add(TaskSection.yearly, TaskMetric.loginDays, 100, 800);
  add(TaskSection.yearly, TaskMetric.loginDays, 200, 1600);
  add(TaskSection.yearly, TaskMetric.loginDays, 300, 3000);
  add(TaskSection.yearly, TaskMetric.totalMinutes, 6000, 900);
  add(TaskSection.yearly, TaskMetric.totalMinutes, 12000, 1800);
  add(TaskSection.yearly, TaskMetric.totalMinutes, 20000, 2800);
  add(TaskSection.yearly, TaskMetric.totalMovies, 100, 1200);
  add(TaskSection.yearly, TaskMetric.totalMovies, 200, 2200);
  add(TaskSection.yearly, TaskMetric.genres, 15, 700);
  add(TaskSection.yearly, TaskMetric.totalSeasons, 25, 1000);
  add(TaskSection.yearly, TaskMetric.totalComments, 200, 900);
  add(TaskSection.yearly, TaskMetric.totalVotes, 200, 900);

  // One time: 24 tasks, rewards 20–500.
  add(
    TaskSection.once,
    TaskMetric.loginDays,
    1,
    50,
    id: 'onceAccount',
    titleAr: 'أنشئ حسابك',
    titleEn: 'Create your account',
    descAr: 'سجّل الدخول بحساب حقيقي مرة واحدة.',
    descEn: 'Sign in with a real account once.',
    action: TaskAction.account,
  );
  add(TaskSection.once, TaskMetric.hasAvatar, 1, 40);
  add(TaskSection.once, TaskMetric.hasCover, 1, 60);
  add(TaskSection.once, TaskMetric.hasBio, 1, 50);
  add(TaskSection.once, TaskMetric.hasFrame, 1, 100);
  add(TaskSection.once, TaskMetric.bestRank, 10, 500);
  add(TaskSection.once, TaskMetric.totalLibrary, 5, 60);
  add(TaskSection.once, TaskMetric.totalLibrary, 10, 120);
  add(TaskSection.once, TaskMetric.totalLibrary, 25, 250);
  add(TaskSection.once, TaskMetric.totalEpisodes, 1, 20);
  add(TaskSection.once, TaskMetric.totalMovies, 1, 30);
  add(TaskSection.once, TaskMetric.totalComments, 1, 40);
  add(TaskSection.once, TaskMetric.totalVotes, 1, 35);
  add(TaskSection.once, TaskMetric.purchases, 1, 80);
  add(TaskSection.once, TaskMetric.badges, 1, 100);
  add(TaskSection.once, TaskMetric.totalSeasons, 1, 120);
  add(TaskSection.once, TaskMetric.totalCompleted, 1, 100);
  add(TaskSection.once, TaskMetric.totalEpisodes, 10, 80);
  add(TaskSection.once, TaskMetric.totalEpisodes, 50, 180);
  add(TaskSection.once, TaskMetric.totalComments, 10, 100);
  add(TaskSection.once, TaskMetric.totalVotes, 10, 90);
  add(TaskSection.once, TaskMetric.totalMinutes, 600, 100);
  add(TaskSection.once, TaskMetric.totalCompleted, 10, 250);
  add(
    TaskSection.once,
    TaskMetric.secret,
    100,
    300,
    id: 'secretTask',
    action: TaskAction.explore,
  );

  return List<TaskDef>.unmodifiable(tasks);
}

final List<TaskDef> kTasks = _buildTasks();

final Map<String, TaskDef> kTasksById = <String, TaskDef>{
  for (final TaskDef task in kTasks) task.id: task,
};

/// The daily all-tasks bonus, claimed once per UTC day after every daily task.
const int kDailyBonusReward = 40;
const int kDailyBonusTarget = 0;

String taskIconKey(TaskDef task) => task.icon.name;

// ------------------------------------------------------------------- badges

class GameBadgeDef {
  const GameBadgeDef({
    required this.id,
    required this.shape,
    required this.lightArgb,
    required this.darkArgb,
    required this.target,
    required this.metric,
    required this.titleAr,
    required this.titleEn,
    required this.descAr,
    required this.descEn,
  });

  final String id;

  /// Medal silhouette: 0..9 — each one is a different shape.
  final int shape;
  final int lightArgb;
  final int darkArgb;
  final int target;
  final TaskMetric metric;
  final String titleAr;
  final String titleEn;
  final String descAr;
  final String descEn;
}

/// Ten badges: claim manually from the badge closet. Shapes never copy the
/// admin verification seal, and colours never use the admin blue or gold.
const List<GameBadgeDef> kGameBadges = <GameBadgeDef>[
  GameBadgeDef(
    id: 'explorer',
    shape: 0,
    lightArgb: 0xFF0E8F6A,
    darkArgb: 0xFF58E0B4,
    target: 15,
    metric: TaskMetric.genres,
    titleAr: 'المستكشف',
    titleEn: 'Explorer',
    descAr: 'استكشف 15 تصنيفاً مختلفاً.',
    descEn: 'Explore 15 different genres.',
  ),
  GameBadgeDef(
    id: 'century',
    shape: 1,
    lightArgb: 0xFF7A3FD1,
    darkArgb: 0xFFC7A6FF,
    target: 100,
    metric: TaskMetric.totalEpisodes,
    titleAr: 'المئوي',
    titleEn: 'Centurion',
    descAr: 'شاهد 100 حلقة.',
    descEn: 'Watch 100 episodes.',
  ),
  GameBadgeDef(
    id: 'legend',
    shape: 2,
    lightArgb: 0xFFB3243B,
    darkArgb: 0xFFFF7E92,
    target: 1000,
    metric: TaskMetric.totalEpisodes,
    titleAr: 'الأسطورة',
    titleEn: 'Legend',
    descAr: 'شاهد 1000 حلقة.',
    descEn: 'Watch 1000 episodes.',
  ),
  GameBadgeDef(
    id: 'committed',
    shape: 3,
    lightArgb: 0xFFB85A12,
    darkArgb: 0xFFFFAE6E,
    target: 30,
    metric: TaskMetric.loginDays,
    titleAr: 'الملتزم',
    titleEn: 'Committed',
    descAr: 'سجّل الدخول 30 يوماً متتالياً.',
    descEn: 'Sign in 30 days in a row.',
  ),
  GameBadgeDef(
    id: 'nightOwl',
    shape: 4,
    lightArgb: 0xFF5D6B7A,
    darkArgb: 0xFFAFC0D1,
    target: 50,
    metric: TaskMetric.nightEpisodes,
    titleAr: 'سهران الليل',
    titleEn: 'Night Owl',
    descAr: 'شاهد 50 حلقة ليلاً.',
    descEn: 'Watch 50 episodes at night.',
  ),
  GameBadgeDef(
    id: 'seasonRing',
    shape: 5,
    lightArgb: 0xFFC0377E,
    darkArgb: 0xFFFF9CCB,
    target: 25,
    metric: TaskMetric.totalSeasons,
    titleAr: 'خاتم المواسم',
    titleEn: 'Season Ring',
    descAr: 'أنهِ 25 موسماً.',
    descEn: 'Finish 25 seasons.',
  ),
  GameBadgeDef(
    id: 'filmLover',
    shape: 6,
    lightArgb: 0xFF7A4E2A,
    darkArgb: 0xFFD8A87A,
    target: 40,
    metric: TaskMetric.totalMovies,
    titleAr: 'عاشق الأفلام',
    titleEn: 'Film Lover',
    descAr: 'شاهد 40 فيلماً.',
    descEn: 'Watch 40 movies.',
  ),
  GameBadgeDef(
    id: 'collector',
    shape: 7,
    lightArgb: 0xFF5F8A0E,
    darkArgb: 0xFFC9E86A,
    target: 100,
    metric: TaskMetric.totalLibrary,
    titleAr: 'الجامع',
    titleEn: 'Collector',
    descAr: 'أضف 100 عمل إلى مكتبتك.',
    descEn: 'Add 100 titles to your library.',
  ),
  GameBadgeDef(
    id: 'yearCompanion',
    shape: 8,
    lightArgb: 0xFF8A8F9B,
    darkArgb: 0xFFF2F3F7,
    target: 365,
    metric: TaskMetric.loginDays,
    titleAr: 'رفيق السنة',
    titleEn: 'Year Companion',
    descAr: 'سجّل الدخول 365 يوماً متفرقة.',
    descEn: 'Sign in on 365 days.',
  ),
  GameBadgeDef(
    id: 'warrior',
    shape: 9,
    lightArgb: 0xFF1F2229,
    darkArgb: 0xFF9AA0AC,
    target: 100,
    metric: TaskMetric.weeklyCompletions,
    titleAr: 'المحارب',
    titleEn: 'Warrior',
    descAr: 'استلم 100 مهمة أسبوعية.',
    descEn: 'Claim 100 weekly tasks.',
  ),
];

final Map<String, GameBadgeDef> kGameBadgesById = <String, GameBadgeDef>{
  for (final GameBadgeDef badge in kGameBadges) badge.id: badge,
};

// --------------------------------------------------------------------- shop

enum ShopKind {
  frame,
  title,
  cover,
  nameColor,
  profileBackground,
  entryEffect,
  leaderboardFrame,
  commentSticker,
  utility,
}

enum ShopRarity { normal, featured, legendary }

class ShopItemDef {
  const ShopItemDef({
    required this.id,
    required this.kind,
    required this.rarity,
    required this.price,
    required this.art,
    required this.colors,
    required this.titleAr,
    required this.titleEn,
    this.glyph = '',
  });

  final String id;
  final ShopKind kind;
  final ShopRarity rarity;
  final int price;

  /// Visual family index, interpreted by the presentation layer.
  final int art;
  final List<int> colors;
  final String titleAr;
  final String titleEn;

  /// Short code-drawn glyph label (stickers, titles) — never an image asset.
  final String glyph;
}

List<ShopItemDef> _buildShop() {
  final List<ShopItemDef> items = <ShopItemDef>[];

  // Palettes (never gold and never the admin blue).
  const List<List<Object>> palettes = <List<Object>>[
    <Object>['Emerald', 'زمردي', <int>[0xFF0E8F6A, 0xFF7BE3BF]],
    <Object>['Violet', 'بنفسجي', <int>[0xFF6D3BD1, 0xFFC3A4FF]],
    <Object>['Crimson', 'قرمزي', <int>[0xFFB3243B, 0xFFFF8EA0]],
    <Object>['Coral', 'مرجاني', <int>[0xFFD95B43, 0xFFFFB199]],
    <Object>['Steel', 'فولاذي', <int>[0xFF4C5C6C, 0xFFB6C7D8]],
    <Object>['Rose', 'وردي', <int>[0xFFC0377E, 0xFFFFA9D1]],
    <Object>['Brown', 'بني', <int>[0xFF7A4E2A, 0xFFD8A87A]],
    <Object>['Lime', 'ليموني', <int>[0xFF6B8E12, 0xFFD3E87A]],
  ];
  const List<List<String>> frameShapes = <List<String>>[
    <String>['Ring', 'حدقة'],
    <String>['Double', 'مزدوج'],
    <String>['Petal', 'أوراق'],
    <String>['Prism', 'بلّوري'],
    <String>['Aurora', 'شفق'],
    <String>['Flame', 'لهب'],
  ];
  for (int shape = 0; shape < frameShapes.length; shape++) {
    for (int p = 0; p < 5; p++) {
      final List<Object> palette = palettes[(p + shape) % palettes.length];
      final int tier = shape < 2 ? 0 : (shape < 4 ? 1 : 2);
      final ShopRarity rarity = ShopRarity.values[tier];
      final int price = <int>[300, 450, 900, 1400, 2800, 3600][shape] + p * 40;
      items.add(
        ShopItemDef(
          id: 'frame_${shape}_$p',
          kind: ShopKind.frame,
          rarity: rarity,
          price: price,
          art: shape,
          colors: palette[2] as List<int>,
          titleAr: 'إطار ${frameShapes[shape][1]} ${palette[1]}',
          titleEn: '${palette[0]} ${frameShapes[shape][0]} Frame',
        ),
      );
    }
  }

  // 30 titles: a title is shown next to the name on public pages and the
  // leaderboard; drawn as a text badge with the app's own typeface.
  const List<List<Object>> titles = <List<Object>>[
    <Object>['باحث الليل', 'Night Seeker', 1, 400],
    <Object>['عاشق التفاصيل', 'Detail Lover', 1, 450],
    <Object>['سيد الماراثون', 'Marathon Master', 1, 700],
    <Object>['جامع الحكايات', 'Tale Keeper', 1, 650],
    <Object>['مراقب النجوم', 'Star Watcher', 1, 800],
    <Object>['ناقد ذواق', 'Tasteful Critic', 1, 900],
    <Object>['رفيق الكرتون', 'Cartoon Buddy', 1, 500],
    <Object>['محب المدبلج', 'Dubbed Fan', 1, 500],
    <Object>['راوي الموسم', 'Season Narrator', 2, 1200],
    <Object>['حارس المكتبة', 'Library Guardian', 2, 1300],
    <Object>['صياد اللحظات', 'Moment Hunter', 2, 1100],
    <Object>['سندريلا الوقت', 'Time Keeper', 2, 1250],
    <Object>['ملك الشاشة', 'Screen Monarch', 2, 1600],
    <Object>['مستكشف العوالم', 'World Explorer', 2, 1500],
    <Object>['صانع الأثر', 'Trail Maker', 2, 1350],
    <Object>['نبض السهر', 'Night Pulse', 2, 1450],
    <Object>['موسوعي الأنمي', 'Anime Scholar', 2, 1700],
    <Object>['أسطورة الأسبوع', 'Weekly Legend', 3, 2600],
    <Object>['فارس التحليق', 'Flight Knight', 3, 2400],
    <Object>['خبير التصنيفات', 'Genre Expert', 3, 2300],
    <Object>['نجم المتصدرين', 'Leaderboard Star', 3, 3000],
    <Object>['حكيم المكتبة', 'Library Sage', 3, 2800],
    <Object>['سيد السهرات', 'Late Night Lord', 3, 2700],
    <Object>['جامع الشارات', 'Badge Collector', 3, 2900],
    <Object>['حاصد العملات', 'Coin Harvester', 2, 1800],
    <Object>['شبح السرعة', 'Speed Ghost', 2, 1550],
    <Object>['زهرة المساء', 'Evening Bloom', 1, 750],
    <Object>['كوكب هادئ', 'Quiet Planet', 1, 600],
    <Object>['قصاص الأثر', 'Story Weaver', 1, 850],
    <Object>['تاج الحكاية', 'Crown of Tales', 3, 3200],
  ];
  for (int i = 0; i < titles.length; i++) {
    final int tier = ((titles[i][2] as int) - 1).clamp(0, 2);
    items.add(
      ShopItemDef(
        id: 'title_$i',
        kind: ShopKind.title,
        rarity: ShopRarity.values[tier],
        price: titles[i][3] as int,
        art: i % 4,
        colors: (palettes[i % palettes.length][2] as List<int>),
        titleAr: titles[i][0] as String,
        titleEn: titles[i][1] as String,
        glyph: (titles[i][0] as String).substring(0, 1),
      ),
    );
  }

  // 25 covers: 5 styles × 5 palettes.
  const List<List<String>> coverStyles = <List<String>>[
    <String>['Waves', 'أمواج'],
    <String>['Dawn', 'فجر'],
    <String>['Peaks', 'قمم'],
    <String>['Stars', 'نجوم'],
    <String>['Petals', 'بتلات'],
  ];
  for (int style = 0; style < coverStyles.length; style++) {
    for (int p = 0; p < 5; p++) {
      final List<Object> palette = palettes[(p + style + 1) % palettes.length];
      final ShopRarity rarity = p < 3
          ? ShopRarity.normal
          : (p == 3 ? ShopRarity.featured : ShopRarity.legendary);
      items.add(
        ShopItemDef(
          id: 'cover_${style}_$p',
          kind: ShopKind.cover,
          rarity: rarity,
          price: p < 3
              ? 350 + style * 30 + p * 40
              : (p == 3 ? 950 + style * 60 : 2200 + style * 150),
          art: style,
          colors: palette[2] as List<int>,
          titleAr: 'غلاف ${coverStyles[style][1]} ${palette[1]}',
          titleEn: '${palette[0]} ${coverStyles[style][0]} Cover',
        ),
      );
    }
  }

  // 12 name colours (no gold).
  const List<List<Object>> nameColors = <List<Object>>[
    <Object>['أبيض', 'White', <int>[0xFFF5F5F5, 0xFFF5F5F5], 300],
    <Object>['رمادي', 'Gray', <int>[0xFF8A8F9B, 0xFF8A8F9B], 250],
    <Object>['أخضر', 'Green', <int>[0xFF2E9E6B, 0xFF6EDD94], 500],
    <Object>['نعناعي', 'Mint', <int>[0xFF3DB8A0, 0xFF7FE8D4], 550],
    <Object>['بنفسجي', 'Violet', <int>[0xFF7A3FD1, 0xFFC7A6FF], 650],
    <Object>['وردي', 'Pink', <int>[0xFFC0377E, 0xFFFF9CCB], 650],
    <Object>['قرمزي', 'Crimson', <int>[0xFFB3243B, 0xFFFF7E92], 700],
    <Object>['برتقالي', 'Orange', <int>[0xFFB85A12, 0xFFFFAE6E], 600],
    <Object>['تركوازي', 'Teal', <int>[0xFF128A9A, 0xFF6FE0EE], 600],
    <Object>['ليموني', 'Lime', <int>[0xFF5F8A0E, 0xFFC9E86A], 550],
    <Object>['بني', 'Brown', <int>[0xFF7A4E2A, 0xFFD8A87A], 450],
    <Object>['أوبسيديان', 'Obsidian', <int>[0xFF3A3F4A, 0xFFB8C0CD], 800],
  ];
  for (int i = 0; i < nameColors.length; i++) {
    items.add(
      ShopItemDef(
        id: 'color_$i',
        kind: ShopKind.nameColor,
        rarity: (nameColors[i][3] as int) >= 650
            ? ShopRarity.featured
            : ShopRarity.normal,
        price: nameColors[i][3] as int,
        art: i,
        colors: <int>[(nameColors[i][2] as List<int>)[0], (nameColors[i][2] as List<int>)[1]],
        titleAr: 'لون الاسم ${nameColors[i][0]}',
        titleEn: '${nameColors[i][1]} Name',
      ),
    );
  }

  // 10 profile backgrounds.
  const List<List<Object>> backgrounds = <List<Object>>[
    <Object>['غابة', 'Forest', 0, 0, 500],
    <Object>['غروب', 'Sunset', 1, 1, 900],
    <Object>['محيط', 'Ocean', 2, 2, 650],
    <Object>['جبال', 'Mountains', 3, 4, 700],
    <Object>['سديم', 'Nebula', 4, 5, 1500],
    <Object>['زهور', 'Blossom', 5, 6, 1100],
    <Object>['صحراء', 'Desert', 6, 3, 800],
    <Object>['ثلج', 'Frost', 7, 2, 1000],
    <Object>['أورورا', 'Aurora', 8, 0, 2000],
    <Object>['ليل', 'Midnight', 9, 5, 2600],
  ];
  for (int i = 0; i < backgrounds.length; i++) {
    final List<Object> bg = backgrounds[i];
    items.add(
      ShopItemDef(
        id: 'bg_$i',
        kind: ShopKind.profileBackground,
        rarity: (bg[4] as int) >= 1500
            ? ShopRarity.legendary
            : ((bg[4] as int) >= 900 ? ShopRarity.featured : ShopRarity.normal),
        price: bg[4] as int,
        art: bg[2] as int,
        colors: palettes[bg[3] as int][2] as List<int>,
        titleAr: 'خلفية ${bg[0]}',
        titleEn: '${bg[1]} Background',
      ),
    );
  }

  // 8 entry effects.
  const List<List<Object>> entries = <List<Object>>[
    <Object>['لمعة', 'Sparkle', 0, 0, 400],
    <Object>['توهج', 'Glow', 1, 1, 700],
    <Object>['نجوم', 'Stars', 2, 2, 900],
    <Object>['موجة', 'Ripple', 3, 3, 650],
    <Object>['شرر', 'Embers', 4, 4, 1200],
    <Object>['ورق', 'Leaves', 5, 5, 950],
    <Object>['سديم', 'Nebula', 6, 6, 1800],
    <Object>['قوس', 'Prism', 7, 7, 2200],
  ];
  for (int i = 0; i < entries.length; i++) {
    final List<Object> e = entries[i];
    items.add(
      ShopItemDef(
        id: 'entry_$i',
        kind: ShopKind.entryEffect,
        rarity: (e[4] as int) >= 1800
            ? ShopRarity.legendary
            : ((e[4] as int) >= 900 ? ShopRarity.featured : ShopRarity.normal),
        price: e[4] as int,
        art: e[2] as int,
        colors: palettes[e[3] as int][2] as List<int>,
        titleAr: 'تأثير دخول ${e[0]}',
        titleEn: '${e[1]} Entry Effect',
      ),
    );
  }

  // 10 leaderboard card frames: 5 shapes × 2 palettes.
  for (int shape = 0; shape < 5; shape++) {
    for (int p = 0; p < 2; p++) {
      final List<Object> palette = palettes[(shape * 2 + p) % palettes.length];
      items.add(
        ShopItemDef(
          id: 'board_${shape}_$p',
          kind: ShopKind.leaderboardFrame,
          rarity: shape < 2
              ? ShopRarity.normal
              : (shape < 4 ? ShopRarity.featured : ShopRarity.legendary),
          price: <int>[300, 550, 950, 1300, 2600][shape] + p * 100,
          art: shape,
          colors: palette[2] as List<int>,
          titleAr: 'إطار المتصدرين ${palette[1]} ${p + 1}',
          titleEn: '${palette[0]} Leaderboard Frame ${p + 1}',
        ),
      );
    }
  }

  // 20 comment stickers: 5 shapes × 4 palettes.
  const List<List<String>> stickerShapes = <List<String>>[
    <String>['Chip', 'رقاقة'],
    <String>['Bubble', 'فقاعة'],
    <String>['Pill', 'كبسولة'],
    <String>['Tag', 'بطاقة'],
    <String>['Star', 'نجمة'],
  ];
  for (int shape = 0; shape < stickerShapes.length; shape++) {
    for (int p = 0; p < 4; p++) {
      final List<Object> palette = palettes[(shape + p) % palettes.length];
      items.add(
        ShopItemDef(
          id: 'sticker_${shape}_$p',
          kind: ShopKind.commentSticker,
          rarity: p < 2
              ? ShopRarity.normal
              : (p == 2 ? ShopRarity.featured : ShopRarity.legendary),
          price: p < 2 ? 250 + shape * 20 : (p == 2 ? 700 + shape * 40 : 1900 + shape * 80),
          art: shape,
          colors: palette[2] as List<int>,
          titleAr: 'ملصق تعليق ${stickerShapes[shape][1]} ${palette[1]}',
          titleEn: '${palette[0]} ${stickerShapes[shape][0]} Sticker',
          glyph: <String>['GG', 'Nice', 'WOW', 'XD', 'Love'][p],
        ),
      );
    }
  }

  // Utilities: streak shield and a daily task swap.
  items.add(
    const ShopItemDef(
      id: 'util_streakShield',
      kind: ShopKind.utility,
      rarity: ShopRarity.featured,
      price: 800,
      art: 0,
      colors: <int>[0xFF0E8F6A, 0xFF7BE3BF],
      titleAr: 'درع السلسلة',
      titleEn: 'Streak Shield',
    ),
  );
  items.add(
    const ShopItemDef(
      id: 'util_dailySwap',
      kind: ShopKind.utility,
      rarity: ShopRarity.normal,
      price: 400,
      art: 1,
      colors: <int>[0xFF6D3BD1, 0xFFC3A4FF],
      titleAr: 'تبديل مهمة يومية',
      titleEn: 'Daily Task Swap',
    ),
  );

  return List<ShopItemDef>.unmodifiable(items);
}

final List<ShopItemDef> kShopItems = _buildShop();

final Map<String, ShopItemDef> kShopItemsById = <String, ShopItemDef>{
  for (final ShopItemDef item in kShopItems) item.id: item,
};

/// Stable weekly offers: three items from the featured/legendary pool picked
/// by the week key, each at 20% off.
List<ShopItemDef> weeklyOffers(DateTime now) {
  final String week = weekKeyOf(now);
  int seed = 0;
  for (final int unit in week.codeUnits) {
    seed = (seed * 31 + unit) & 0x7fffffff;
  }
  final List<ShopItemDef> pool = kShopItems
      .where(
        (ShopItemDef item) =>
            item.rarity != ShopRarity.normal && isShopItemSellable(item),
      )
      .toList(growable: false);
  final List<ShopItemDef> picked = <ShopItemDef>[];
  final Set<String> used = <String>{};
  const int step = 7;
  for (int i = 0; i < 3; i++) {
    int index = (seed + i * step) % pool.length;
    int guard = 0;
    while (used.contains(pool[index].id) && guard < pool.length) {
      index = (index + 1) % pool.length;
      guard++;
    }
    used.add(pool[index].id);
    picked.add(pool[index]);
    seed = (seed * 13 + 17) & 0x7fffffff;
  }
  return picked;
}

int offerPrice(ShopItemDef item) => (item.price * 80) ~/ 100;

/// JSON-ready catalog for `gameCatalog/tasks`, `gameCatalog/shop`, and
/// `gameCatalog/config`, uploaded by `tools/export_game_catalog.dart`.
Map<String, Object?> exportTasksCatalog() => <String, Object?>{
  'rewards': <String, int>{for (final TaskDef t in kTasks) t.id: t.reward},
  'periods': <String, String>{
    for (final TaskDef t in kTasks) t.id: t.section.key,
    'dailyBonus': 'daily',
  },
  'dailyBonusReward': kDailyBonusReward,
};

/// Whether an item can be sold: utilities have no working effect yet, so they
/// are hidden from the shop instead of taking coins for nothing. Owned
/// utilities stay in the inventory and their documents stay readable.
bool isShopItemSellable(ShopItemDef item) => item.kind != ShopKind.utility;

Map<String, Object?> exportShopCatalog(DateTime now) {
  final List<ShopItemDef> sellable = kShopItems
      .where(isShopItemSellable)
      .toList(growable: false);
  return <String, Object?>{
    'prices': <String, int>{for (final ShopItemDef i in sellable) i.id: i.price},
    'kinds': <String, String>{
      for (final ShopItemDef i in sellable) i.id: i.kind.name,
    },
    'offers': <String, int>{
      for (final ShopItemDef i in weeklyOffers(now)) i.id: offerPrice(i),
    },
    'offersUntil': endOfWeekUtc(now).toIso8601String(),
  };
}
