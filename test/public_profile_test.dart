import 'package:anilord/features/public_profile/data/public_profile_service.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
import 'package:anilord/features/public_profile/domain/week_key.dart';
import 'package:anilord/features/watch_stats/domain/watch_stats_models.dart';
import 'package:flutter_test/flutter_test.dart';

DailyWatchStats _day(int year, int month, int day, int hour, int seconds) {
  final List<int> hours = List<int>.filled(24, 0);
  hours[hour] = seconds;
  return DailyWatchStats(
    date: DateTime(year, month, day),
    watchedSeconds: seconds,
    episodes: 1,
    hourSeconds: hours,
  );
}

PublicProfile _profile(
  String uid, {
  String? username,
  bool visible = true,
  bool hidden = false,
  String weekKey = '2026-12-26',
  int weeklySeconds = 0,
  int weeklyEpisodes = 0,
  int totalSeconds = 0,
  int totalEpisodes = 0,
}) {
  return PublicProfile(
    uid: uid,
    username: username ?? uid,
    displayName: uid,
    avatar: '',
    bio: '',
    joinedAt: DateTime.utc(2026, 1, 1),
    topGenres: const <String>['Action'],
    totalSeconds: totalSeconds,
    totalEpisodes: totalEpisodes,
    weeklySeconds: weeklySeconds,
    weeklyEpisodes: weeklyEpisodes,
    prevWeekSeconds: 0,
    prevWeekEpisodes: 0,
    weekKey: weekKey,
    prevWeekKey: '2026-12-19',
    visible: visible,
    hidden: hidden,
    showLibrary: false,
    librarySections: const <String>['watching'],
  );
}

void main() {
  group('week clock starts Saturday 00:00 UTC', () {
    test('Thursday belongs to the Saturday before it', () {
      final DateTime now = DateTime.utc(2026, 12, 31, 15, 30);
      expect(startOfWeekUtc(now), DateTime.utc(2026, 12, 26));
      expect(currentWeekKey(now), '2026-12-26');
      expect(previousWeekKey(now), '2026-12-19');
      expect(nextWeekStartUtc(now), DateTime.utc(2027, 1, 2));
    });

    test('Saturday midnight and Sunday are in the new week', () {
      expect(currentWeekKey(DateTime.utc(2026, 12, 26)), '2026-12-26');
      expect(currentWeekKey(DateTime.utc(2026, 12, 27, 0, 1)), '2026-12-26');
    });

    test('Friday night is still the old week', () {
      final DateTime friday = DateTime.utc(2026, 12, 25, 23, 59, 59);
      expect(currentWeekKey(friday), '2026-12-19');
      expect(currentWeekKey(friday.add(const Duration(seconds: 1))), '2026-12-26');
    });

    test('the countdown reaches the next Saturday 00:00 UTC', () {
      final DateTime now = DateTime.utc(2026, 12, 31, 23, 0);
      expect(untilNextWeek(now), const Duration(hours: 25));
    });
  });

  group('public statistics and week rollover', () {
    test('splits current week, previous week and all time', () {
      // Noon local keeps these dates inside their UTC week in any time zone.
      final List<DailyWatchStats> daily = <DailyWatchStats>[
        _day(2026, 12, 22, 12, 400), // previous week
        _day(2026, 12, 30, 12, 900), // current week
      ];
      final DateTime now = DateTime.utc(2026, 12, 31, 12);
      const WatchStatsTotals totals = WatchStatsTotals(
        totalWatchedSeconds: 1300,
        uniqueEpisodes: 2,
        genreSeconds: <String, int>{
          'Action': 900,
          'Comedy': 300,
          'Drama': 100,
          'Ecchi': 500,
        },
      );
      final PublicProfileStats stats = computePublicProfileStats(
        daily: daily,
        totals: totals,
        now: now,
      );
      expect(stats.totalSeconds, 1300);
      expect(stats.totalEpisodes, 2);
      expect(stats.weeklySeconds, 900);
      expect(stats.weeklyEpisodes, 1);
      expect(stats.prevWeekSeconds, 400);
      expect(stats.prevWeekEpisodes, 1);
      expect(stats.topGenres, <String>['Action', 'Comedy', 'Drama']);
    });

    test('moving to the next Saturday rolls the week into previous', () {
      final List<DailyWatchStats> daily = <DailyWatchStats>[
        _day(2026, 12, 30, 12, 900),
        _day(2027, 1, 4, 12, 120),
      ];
      final DateTime before = DateTime.utc(2026, 12, 31, 12);
      final DateTime after = DateTime.utc(2027, 1, 5, 12);
      const WatchStatsTotals totals = WatchStatsTotals(
        totalWatchedSeconds: 1020,
        uniqueEpisodes: 2,
      );
      final PublicProfileStats first = computePublicProfileStats(
        daily: daily,
        totals: totals,
        now: before,
      );
      final PublicProfileStats next = computePublicProfileStats(
        daily: daily,
        totals: totals,
        now: after,
      );
      expect(first.weeklySeconds, 900);
      expect(next.weeklySeconds, 120);
      expect(next.prevWeekSeconds, 900);
      expect(next.prevWeekEpisodes, 1);
      expect(currentWeekKey(before), '2026-12-26');
      expect(currentWeekKey(after), '2027-01-02');
    });

    test('top genres drop adult words and keep three', () {
      expect(
        topPublicGenres(const <String, int>{
          'Hentai': 1000,
          'Action': 10,
          'Sports': 50,
          'Comedy': 40,
          'Drama': 30,
        }),
        <String>['Sports', 'Comedy', 'Drama'],
      );
    });
  });

  group('leaderboard ranking', () {
    test('equal hours are settled by the episode count', () {
      final List<PublicProfile> ranked = rankPublicProfiles(
        <PublicProfile>[
          _profile('a', username: 'aaa', weeklySeconds: 600, weeklyEpisodes: 1),
          _profile('b', username: 'bbb', weeklySeconds: 600, weeklyEpisodes: 3),
          _profile('c', username: 'ccc', weeklySeconds: 900, weeklyEpisodes: 1),
        ],
        metric: LeaderboardMetric.hours,
        period: LeaderboardPeriod.weekly,
        weekKey: '2026-12-26',
      );
      expect(ranked.map((PublicProfile p) => p.uid).toList(), <String>[
        'c',
        'b',
        'a',
      ]);
    });

    test('equal episodes are settled by the hour count', () {
      final List<PublicProfile> ranked = rankPublicProfiles(
        <PublicProfile>[
          _profile('a', username: 'aaa', weeklyEpisodes: 2, weeklySeconds: 100),
          _profile('b', username: 'bbb', weeklyEpisodes: 2, weeklySeconds: 700),
        ],
        metric: LeaderboardMetric.episodes,
        period: LeaderboardPeriod.weekly,
        weekKey: '2026-12-26',
      );
      expect(ranked.first.uid, 'b');
    });

    test('excludes invisible, hidden and stale-week profiles', () {
      final List<PublicProfile> ranked = rankPublicProfiles(
        <PublicProfile>[
          _profile('ok', username: 'ok', weeklySeconds: 500),
          _profile('invisible', visible: false, weeklySeconds: 900),
          _profile('hidden', hidden: true, weeklySeconds: 900),
          _profile('old', weekKey: '2026-12-19', weeklySeconds: 900),
        ],
        metric: LeaderboardMetric.hours,
        period: LeaderboardPeriod.weekly,
        weekKey: '2026-12-26',
      );
      expect(ranked.map((PublicProfile p) => p.uid).toList(), <String>['ok']);

      final List<PublicProfile> allTime = rankPublicProfiles(
        <PublicProfile>[
          _profile('ok', totalSeconds: 500),
          _profile('old', weekKey: '2026-12-19', totalSeconds: 900),
          _profile('hidden', hidden: true, totalSeconds: 2000),
        ],
        metric: LeaderboardMetric.hours,
        period: LeaderboardPeriod.allTime,
        weekKey: '2026-12-26',
      );
      expect(allTime.map((PublicProfile p) => p.uid).toList(), <String>[
        'old',
        'ok',
      ]);
    });

    test('keeps only the top ten', () {
      final List<PublicProfile> profiles = <PublicProfile>[
        for (int i = 0; i < 15; i++)
          _profile('u$i', totalSeconds: i * 10, totalEpisodes: i),
      ];
      final List<PublicProfile> ranked = rankPublicProfiles(
        profiles,
        metric: LeaderboardMetric.hours,
        period: LeaderboardPeriod.allTime,
        weekKey: '2026-12-26',
      );
      expect(ranked.length, 10);
      expect(ranked.first.uid, 'u14');
    });

    test('movement compares with the last saved ranks', () {
      final List<PublicProfile> ranked = <PublicProfile>[
        _profile('a', totalSeconds: 300),
        _profile('b', totalSeconds: 200),
        _profile('c', totalSeconds: 100),
      ];
      final List<LeaderboardEntry> entries = buildLeaderboardEntries(
        ranked,
        const <String, int>{'a': 2, 'b': 2, 'c': 1},
      );
      expect(entries[0].movement, RankMovement.up);
      expect(entries[1].movement, RankMovement.same);
      expect(entries[2].movement, RankMovement.down);
    });

    test('weekly winner comparison uses hours then episodes', () {
      expect(
        compareWeeklyRecords(
          secondsA: 500,
          episodesA: 1,
          secondsB: 500,
          episodesB: 3,
        ),
        lessThan(0),
      );
      expect(
        compareWeeklyRecords(
          secondsA: 700,
          episodesA: 1,
          secondsB: 500,
          episodesB: 3,
        ),
        greaterThan(0),
      );
    });
  });

  group('serialization', () {
    test('profile and leaderboard entry round trip', () {
      final PublicProfile profile = _profile(
        'alice',
        username: 'alice1',
        weeklySeconds: 600,
        weeklyEpisodes: 2,
        totalSeconds: 1000,
        totalEpisodes: 4,
      );
      final PublicProfile? decoded = PublicProfile.fromMap(
        'alice',
        profile.toJson(),
      );
      expect(decoded, isNotNull);
      expect(decoded!.username, 'alice1');
      expect(decoded.weeklySeconds, 600);
      expect(decoded.visible, isTrue);

      final LeaderboardEntry entry = LeaderboardEntry(
        profile: profile,
        rank: 1,
        movement: RankMovement.down,
        previousRank: 2,
      );
      final LeaderboardEntry? back = LeaderboardEntry.fromJson(entry.toJson());
      expect(back, isNotNull);
      expect(back!.rank, 1);
      expect(back.movement, RankMovement.down);
      expect(back.profile.uid, 'alice');
    });
  });

  group('public page rank', () {
    test('rank counts more hours first, then more episodes on a tie', () {
      // Alice: 10 hours, 20 episodes. Bob has 12 hours; Carol has 10 hours
      // and 25 episodes; Dave has the same 10 hours and 20 episodes.
      final PublicProfile alice = _profile('alice', totalSeconds: 36000, totalEpisodes: 20);
      final PublicProfile bob = _profile('bob', totalSeconds: 43200, totalEpisodes: 10);
      final PublicProfile carol = _profile('carol', totalSeconds: 36000, totalEpisodes: 25);
      final PublicProfile dave = _profile('dave', totalSeconds: 36000, totalEpisodes: 20);
      final List<PublicProfile> ranked = rankPublicProfiles(
        <PublicProfile>[alice, bob, carol, dave],
        period: LeaderboardPeriod.allTime,
        metric: LeaderboardMetric.hours,
        weekKey: '2026-12-26',
      );
      expect(ranked.map((PublicProfile p) => p.uid).toList(), <String>[
        'bob',
        'carol',
        'alice',
        'dave',
      ]);
      // One account with more hours, one tied but with more episodes.
      expect(
        profileRankFromCounts(greaterSeconds: 1, tiedMoreEpisodes: 1),
        3,
      );
      // A new account with zero hours and zero episodes sits after everyone
      // with any activity.
      expect(
        profileRankFromCounts(greaterSeconds: 4, tiedMoreEpisodes: 2),
        7,
      );
    });
  });
}
