import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:anilord/features/game/domain/game_engine.dart';
import 'package:anilord/features/game/presentation/game_art.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('catalog', () {
    test('has at least the required task counts per section', () {
      int count(TaskSection s) =>
          kTasks.where((TaskDef t) => t.section == s).length;
      expect(count(TaskSection.daily), greaterThanOrEqualTo(25));
      expect(count(TaskSection.weekly), greaterThanOrEqualTo(30));
      expect(count(TaskSection.monthly), greaterThanOrEqualTo(20));
      expect(count(TaskSection.yearly), greaterThanOrEqualTo(15));
      expect(count(TaskSection.once), greaterThanOrEqualTo(20));
      expect(kTasks.length, greaterThanOrEqualTo(100));
    });

    test('task ids are unique and rewards stay inside their section range', () {
      expect(kTasksById.length, kTasks.length);
      for (final TaskDef t in kTasks) {
        switch (t.section) {
          case TaskSection.daily:
            expect(t.reward, inInclusiveRange(5, 30), reason: t.id);
          case TaskSection.weekly:
            expect(t.reward, inInclusiveRange(50, 200), reason: t.id);
          case TaskSection.monthly:
            expect(t.reward, inInclusiveRange(200, 600), reason: t.id);
          case TaskSection.yearly:
            expect(t.reward, inInclusiveRange(500, 3000), reason: t.id);
          case TaskSection.once:
            expect(t.reward, greaterThanOrEqualTo(20), reason: t.id);
        }
      }
    });

    test('has a secret task and a daily all-tasks bonus', () {
      expect(kTasksById['secretTask'], isNotNull);
      expect(kDailyBonusReward, 40);
      final int daily = kTasks
          .where((TaskDef t) => t.section == TaskSection.daily)
          .length;
      expect(daily, 29);
    });

    test('ten badges with unique ids and shapes, none blue or gold', () {
      expect(kGameBadges.length, 10);
      expect(kGameBadgesById.length, 10);
      expect(
        kGameBadges.map((GameBadgeDef b) => b.shape).toSet().length,
        10,
      );
      for (final GameBadgeDef b in kGameBadges) {
        expect(b.lightArgb, isNot(0xFFD4A017));
        expect(b.lightArgb, isNot(0xFF0A66C2));
      }
    });

    test('shop has the required item counts, unique ids and balanced prices',
        () {
      int count(ShopKind k) =>
          kShopItems.where((ShopItemDef i) => i.kind == k).length;
      expect(count(ShopKind.frame), 30);
      expect(count(ShopKind.title), 30);
      expect(count(ShopKind.cover), 25);
      expect(count(ShopKind.nameColor), 12);
      expect(count(ShopKind.profileBackground), 10);
      expect(count(ShopKind.entryEffect), 8);
      expect(count(ShopKind.leaderboardFrame), 10);
      expect(count(ShopKind.commentSticker), 20);
      expect(count(ShopKind.utility), 2);
      expect(kShopItemsById.length, kShopItems.length);
      for (final ShopItemDef item in kShopItems) {
        expect(item.price, inInclusiveRange(200, 5000), reason: item.id);
      }
    });

    test('weekly offers are stable for one week and discounted by 20%', () {
      final DateTime now = DateTime.utc(2026, 12, 31, 12);
      final List<ShopItemDef> a = weeklyOffers(now);
      final List<ShopItemDef> b = weeklyOffers(now.add(const Duration(days: 1)));
      expect(a.length, 3);
      expect(a.map((ShopItemDef i) => i.id), b.map((ShopItemDef i) => i.id));
      for (final ShopItemDef i in a) {
        expect(offerPrice(i), (i.price * 80) ~/ 100);
      }
    });

    test('exported catalog covers every task, item and badge', () {
      final Map<String, Object?> tasks = exportTasksCatalog();
      expect(
        (tasks['rewards']! as Map<String, int>).keys.toSet(),
        kTasks.map((TaskDef t) => t.id).toSet(),
      );
      final Map<String, Object?> shop =
          exportShopCatalog(DateTime.utc(2026, 12, 31));
      final Iterable<ShopItemDef> sellable = kShopItems.where(
        isShopItemSellable,
      );
      expect(
        (shop['prices']! as Map<String, int>).length,
        sellable.length,
      );
      expect(sellable.length, kShopItems.length - 2);
      expect(
        (shop['prices']! as Map<String, int>).keys,
        isNot(contains('util_streakShield')),
      );
      expect(
        (shop['prices']! as Map<String, int>).keys,
        isNot(contains('util_dailySwap')),
      );
      expect((shop['offers']! as Map<String, int>).length, 3);
      for (final String id in (shop['offers']! as Map<String, int>).keys) {
        expect(kShopItemsById[id]!.kind, isNot(ShopKind.utility));
      }
      // Bought utility items stay in the catalog and in the inventory.
      expect(kShopItemsById['util_streakShield']!.kind, ShopKind.utility);
      expect(kShopItemsById['util_dailySwap']!.kind, ShopKind.utility);
    });
  });

  group('periods', () {
    test('the week starts on Saturday 00:00 UTC', () {
      final DateTime thursday = DateTime.utc(2026, 12, 31, 22);
      expect(weekKeyOf(thursday), '2026-12-26');
      expect(endOfWeekUtc(thursday), DateTime.utc(2027, 1, 2));
      expect(dayKeyOf(thursday), '2026-12-31');
      expect(monthKeyOf(thursday), '2026-12');
      expect(yearKeyOf(thursday), '2026');
    });

    test('claim ids are unique per task and period', () {
      final DateTime now = DateTime.utc(2026, 12, 31, 10);
      final TaskDef task = kTasksById['dailyloginDays']!;
      expect(claimIdFor(task, now), 'dailyloginDays_2026-12-31');
      expect(dailyBonusClaimId(now), 'dailyBonus_2026-12-31');
    });
  });

  group('progress', () {
    final DateTime now = DateTime.utc(2026, 12, 31, 10);

    GameStats statsWith({
      Map<String, PeriodCounters>? days,
      Map<String, PeriodCounters>? weeks,
      int totalEpisodes = 0,
      int library = 0,
    }) => GameStats(
      totalEpisodes: totalEpisodes,
      libraryCount: library,
      days: days ?? const <String, PeriodCounters>{},
      weeks: weeks ?? const <String, PeriodCounters>{},
    );

    test('daily progress uses today\'s UTC bucket', () {
      final GameStats stats = statsWith(
        days: <String, PeriodCounters>{
          '2026-12-31': const PeriodCounters(
            logins: 1,
            episodes: 3,
            seconds: 1800,
            genres: <String>{'Action', 'Drama'},
          ),
        },
      );
      int value(String id) => taskProgressValue(
        task: kTasksById[id]!,
        stats: stats,
        now: now,
      );
      expect(value('dailyloginDays'), 1);
      expect(value('dailyepisodes'), greaterThanOrEqualTo(3));
      expect(taskProgressValue(
        task: kTasksById['dailyminutes30']!,
        stats: stats,
        now: now,
      ), 30);
      expect(value('dailygenres2'), 2);
    });

    test('ready, claimed and sorting helpers work', () {
      final GameStats stats = statsWith(
        days: <String, PeriodCounters>{
          '2026-12-31': const PeriodCounters(logins: 1, episodes: 5),
        },
      );
      final TaskDef task = kTasksById['dailyloginDays']!;
      final List<TaskProgress> list = buildTaskProgress(
        stats: stats,
        claimedIds: const <String>{},
        now: now,
      );
      final TaskProgress progress = list.firstWhere(
        (TaskProgress p) => p.task.id == task.id,
      );
      expect(progress.claimable, isTrue);
      expect(progress.ratio, 1);
      expect(readyTaskCount(list), greaterThan(0));
      final List<TaskProgress> after = buildTaskProgress(
        stats: stats,
        claimedIds: <String>{claimIdFor(task, now)},
        now: now,
      );
      expect(
        after.firstWhere((TaskProgress p) => p.task.id == task.id).claimed,
        isTrue,
      );
      expect(dailyCompletedCount(progress: after, now: now), greaterThan(0));
    });

    test('once tasks use account flags, totals and best rank', () {
      final GameStats stats = statsWith(library: 12, totalEpisodes: 120);
      expect(
        taskProgressValue(
          task: kTasksById['oncehasAvatar']!,
          stats: stats,
          now: now,
          flags: const GameFlags(hasAvatar: true),
        ),
        1,
      );
      expect(
        taskProgressValue(
          task: kTasksById['oncetotalLibrary10']!,
          stats: stats,
          now: now,
        ),
        12,
      );
      expect(
        taskProgressValue(
          task: kTasksById['oncebestRank10']!,
          stats: const GameStats(bestRank: 4),
          now: now,
        ),
        1,
      );
      expect(
        taskProgressValue(
          task: kTasksById['secretTask']!,
          stats: stats,
          now: now,
        ),
        1,
      );
    });

    test('login streak counts back from today in UTC', () {
      const GameStats stats = GameStats(
        days: <String, PeriodCounters>{
          '2026-12-29': PeriodCounters(logins: 1),
          '2026-12-30': PeriodCounters(logins: 1),
          '2026-12-31': PeriodCounters(logins: 1),
        },
      );
      expect(loginStreak(stats, now), 3);
      expect(
        loginStreak(stats, DateTime.utc(2027, 1, 1, 8)),
        3,
        reason: 'yesterday still ends the streak',
      );
      expect(loginStreak(stats, DateTime.utc(2027, 1, 2, 8)), 0);
    });

    test('badge progress uses the matching counter', () {
      final GameStats stats = statsWith(totalEpisodes: 120, library: 100);
      expect(
        badgeProgressValue(kGameBadgesById['century']!, stats, now),
        100,
      );
      expect(
        badgeProgressValue(kGameBadgesById['legend']!, stats, now),
        120,
      );
      expect(
        badgeProgressValue(kGameBadgesById['collector']!, stats, now),
        100,
      );
      const GameStats weekly = GameStats(weeklyClaims: 7);
      expect(
        badgeProgressValue(kGameBadgesById['warrior']!, weekly, now),
        7,
      );
    });

    test('claim id mapping keeps the id used by the rules', () {
      for (final TaskDef t in kTasks) {
        final String id = claimIdFor(t, now);
        expect(id, '${t.id}_${periodKeyFor(t.section, now)}');
      }
    });

    test('rewardForClaim resolves tasks and the daily bonus', () {
      expect(rewardForClaim(taskId: 'dailyBonus', now: now), 40);
      expect(
        rewardForClaim(taskId: 'dailyloginDays', now: now),
        kTasksById['dailyloginDays']!.reward,
      );
      expect(rewardForClaim(taskId: 'unknown', now: now), 0);
    });
  });

  group('period renewal line', () {
    test('daily shows hours left until UTC midnight', () {
      final DateTime at = DateTime.utc(2027, 1, 10, 20);
      expect(
        periodRenewalLabel(TaskSection.daily, at, true),
        'تتجدد خلال 4 ساعات',
      );
      expect(
        periodRenewalLabel(
          TaskSection.daily,
          DateTime.utc(2027, 1, 10, 23, 59, 30),
          true,
        ),
        'تتجدد خلال أقل من دقيقة',
      );
    });

    test('weekly shows days and hours until Saturday UTC midnight', () {
      final DateTime at = DateTime.utc(2027, 1, 7, 20);
      expect(
        periodRenewalLabel(TaskSection.weekly, at, true),
        'تنتهي خلال يوم و4 ساعات',
      );
      expect(
        periodRenewalLabel(TaskSection.weekly, at, false),
        'Ends in 1 day 4 hours',
      );
    });

    test('monthly and yearly end at their UTC boundary', () {
      final DateTime monthEnd = DateTime.utc(2027, 1, 31, 20);
      expect(
        periodRenewalLabel(TaskSection.monthly, monthEnd, true),
        'تنتهي خلال 4 ساعات',
      );
      final DateTime yearEnd = DateTime.utc(2027, 12, 31, 20);
      expect(
        periodRenewalLabel(TaskSection.yearly, yearEnd, true),
        'تنتهي خلال 4 ساعات',
      );
    });

    test('once tasks have no renewal line and Arabic dual forms are correct', () {
      expect(periodRenewalLabel(TaskSection.once, DateTime.utc(2027), true), isNull);
      expect(
        formatPeriodDuration(const Duration(hours: 2), true),
        'ساعتان',
      );
      expect(
        formatPeriodDuration(const Duration(hours: 1), true),
        'ساعة',
      );
    });
  });
}
