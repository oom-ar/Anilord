import 'dart:convert';

import 'package:anilord/core/settings/adult_content.dart';
import 'package:anilord/features/library/domain/library_section.dart';
import 'package:anilord/features/public_profile/domain/week_key.dart';
import 'package:anilord/features/watch_stats/domain/watch_stats_models.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Limits shared by the app and the security rules.
const int kPublicBioMaxLength = 150;
const int kPublicAvatarMaxBytes = 30 * 1024;
const int kPublicCoverMaxBytes = 200 * 1024;
const int kPublicAvatarMaxChars = 42000;
const int kPublicCoverMaxChars = 275000;
const int kPublicFavoritesMax = 40;
const int kPublicSchemaVersion = 1;
const Duration kPublicSyncInterval = Duration(minutes: 15);

DateTime? _parseDate(Object? value) {
  if (value is String) return DateTime.tryParse(value);
  if (value is DateTime) return value;
  if (value == null) return null;
  try {
    final dynamic v = value;
    final Object? r = v.toDate();
    if (r is DateTime) return r;
  } catch (_) {}
  if (value is Map) {
    final int? seconds = (value['seconds'] as num?)?.toInt();
    if (seconds != null) {
      return DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
    }
  }
  return null;
}

int _asInt(Object? value) => value is num ? value.toInt() : 0;

List<String> _stringList(Object? value) => <String>[
  if (value is List)
    for (final Object? item in value)
      if (item is String) item,
];

/// The user-editable part of the public profile.
@immutable
class PublicProfileSettings {
  const PublicProfileSettings({
    this.visible = true,
    this.bio = '',
    this.showLibrary = false,
    this.sections = const <LibrarySection>{
      LibrarySection.watching,
      LibrarySection.later,
      LibrarySection.completed,
      LibrarySection.soon,
    },
  });

  final bool visible;
  final String bio;
  final bool showLibrary;
  final Set<LibrarySection> sections;

  PublicProfileSettings copyWith({
    bool? visible,
    String? bio,
    bool? showLibrary,
    Set<LibrarySection>? sections,
  }) => PublicProfileSettings(
    visible: visible ?? this.visible,
    bio: bio ?? this.bio,
    showLibrary: showLibrary ?? this.showLibrary,
    sections: sections ?? this.sections,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'visible': visible,
    'bio': bio,
    'showLibrary': showLibrary,
    'sections': <String>[
      for (final LibrarySection section in LibrarySection.values)
        if (sections.contains(section)) section.name,
    ],
  };

  static PublicProfileSettings fromJson(Map<String, Object?> json) {
    final Set<LibrarySection> parsed = <LibrarySection>{
      for (final String name in _stringList(json['sections']))
        for (final LibrarySection section in LibrarySection.values)
          if (section.name == name) section,
    };
    final Object? rawVisible = json['visible'];
    return PublicProfileSettings(
      visible: rawVisible is bool ? rawVisible : true,
      bio: json['bio'] is String ? json['bio']as String : '',
      showLibrary: json['showLibrary'] == true,
      sections: parsed.isEmpty ? const <LibrarySection>{
        LibrarySection.watching,
        LibrarySection.later,
        LibrarySection.completed,
        LibrarySection.soon,
      } : parsed,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PublicProfileSettings &&
      other.visible == visible &&
      other.bio == bio &&
      other.showLibrary == showLibrary &&
      setEquals(other.sections, sections);

  @override
  int get hashCode =>
      Object.hash(visible, bio, showLibrary, Object.hashAllUnordered(sections));
}

/// One public profile document: stats, identity and the public switches.
@immutable
class PublicProfile {
  const PublicProfile({
    required this.uid,
    required this.username,
    required this.displayName,
    required this.avatar,
    required this.bio,
    required this.joinedAt,
    required this.topGenres,
    required this.totalSeconds,
    required this.totalEpisodes,
    required this.weeklySeconds,
    required this.weeklyEpisodes,
    required this.prevWeekSeconds,
    required this.prevWeekEpisodes,
    required this.weekKey,
    required this.prevWeekKey,
    required this.visible,
    required this.hidden,
    required this.showLibrary,
    required this.librarySections,
    this.updatedAt,
    this.isAdmin = false,
    this.badges = const <String>[],
    this.avatarFrame = '',
    this.title = '',
    this.nameColor = '',
    this.cover = '',
    this.profileBackground = '',
    this.entryEffect = '',
    this.leaderboardFrame = '',
    this.commentSticker = '',
    this.pinnedBadge = '',
  });

  final String uid;
  final String username;
  final String displayName;

  /// Compressed thumbnail data URL, or an empty string.
  final String avatar;
  final String bio;
  final DateTime? joinedAt;
  final List<String> topGenres;
  final int totalSeconds;
  final int totalEpisodes;
  final int weeklySeconds;
  final int weeklyEpisodes;
  final int prevWeekSeconds;
  final int prevWeekEpisodes;
  final String weekKey;
  final String prevWeekKey;
  final bool visible;
  final bool hidden;
  final bool showLibrary;
  final List<String> librarySections;
  final DateTime? updatedAt;

  /// Derived from the admins collection, never stored in the public document.
  final bool isAdmin;

  /// Badge ids granted by admins, stored in userBadges/{uid}.
  final List<String> badges;

  /// The equipped shop items mirrored from the owner's game profile, so the
  /// public page, leaderboard and comment authors can draw them without extra
  /// reads from every viewer.
  final String avatarFrame;
  final String title;
  final String nameColor;
  final String cover;
  final String profileBackground;
  final String entryEffect;
  final String leaderboardFrame;
  final String commentSticker;
  final String pinnedBadge;

  bool get isPublic => visible && !hidden;

  bool get hasCosmetics =>
      avatarFrame.isNotEmpty ||
      title.isNotEmpty ||
      nameColor.isNotEmpty ||
      cover.isNotEmpty ||
      profileBackground.isNotEmpty ||
      entryEffect.isNotEmpty ||
      leaderboardFrame.isNotEmpty ||
      commentSticker.isNotEmpty ||
      pinnedBadge.isNotEmpty;

  PublicProfile copyWith({
    bool? isAdmin,
    List<String>? badges,
    String? avatarFrame,
    String? title,
    String? nameColor,
    String? cover,
    String? profileBackground,
    String? entryEffect,
    String? leaderboardFrame,
    String? commentSticker,
    String? pinnedBadge,
  }) => PublicProfile(
    uid: uid,
    username: username,
    displayName: displayName,
    avatar: avatar,
    bio: bio,
    joinedAt: joinedAt,
    topGenres: topGenres,
    totalSeconds: totalSeconds,
    totalEpisodes: totalEpisodes,
    weeklySeconds: weeklySeconds,
    weeklyEpisodes: weeklyEpisodes,
    prevWeekSeconds: prevWeekSeconds,
    prevWeekEpisodes: prevWeekEpisodes,
    weekKey: weekKey,
    prevWeekKey: prevWeekKey,
    visible: visible,
    hidden: hidden,
    showLibrary: showLibrary,
    librarySections: librarySections,
    updatedAt: updatedAt,
    isAdmin: isAdmin ?? this.isAdmin,
    badges: badges ?? this.badges,
    avatarFrame: avatarFrame ?? this.avatarFrame,
    title: title ?? this.title,
    nameColor: nameColor ?? this.nameColor,
    cover: cover ?? this.cover,
    profileBackground: profileBackground ?? this.profileBackground,
    entryEffect: entryEffect ?? this.entryEffect,
    leaderboardFrame: leaderboardFrame ?? this.leaderboardFrame,
    commentSticker: commentSticker ?? this.commentSticker,
    pinnedBadge: pinnedBadge ?? this.pinnedBadge,
  );

  PublicProfileSettings get settings => PublicProfileSettings(
    visible: visible,
    bio: bio,
    showLibrary: showLibrary,
    sections: <LibrarySection>{
      for (final String name in librarySections)
        for (final LibrarySection section in LibrarySection.values)
          if (section.name == name) section,
    },
  );

  static PublicProfile? fromMap(String uid, Map<String, Object?> data) {
    final String username = data['username'] is String
        ? data['username']as String
        : '';
    if (username.isEmpty) return null;
    final LibrarySection fallback = LibrarySection.values.first;
    return PublicProfile(
      uid: data['uid'] is String ? data['uid']as String : uid,
      username: username,
      displayName: data['displayName'] is String
          ? data['displayName']as String
          : '',
      avatar: data['avatar'] is String ? data['avatar']as String : '',
      bio: data['bio'] is String ? data['bio']as String : '',
      joinedAt: _parseDate(data['joinedAt']),
      topGenres: _stringList(data['topGenres']),
      totalSeconds: _asInt(data['totalSeconds']),
      totalEpisodes: _asInt(data['totalEpisodes']),
      weeklySeconds: _asInt(data['weeklySeconds']),
      weeklyEpisodes: _asInt(data['weeklyEpisodes']),
      prevWeekSeconds: _asInt(data['prevWeekSeconds']),
      prevWeekEpisodes: _asInt(data['prevWeekEpisodes']),
      weekKey: data['weekKey'] is String ? data['weekKey']as String : '',
      prevWeekKey: data['prevWeekKey'] is String
          ? data['prevWeekKey']as String
          : '',
      visible: data['visible'] != false,
      hidden: data['hidden'] == true,
      showLibrary: data['showLibrary'] == true,
      librarySections: _stringList(data['librarySections']).isEmpty
          ? <String>[fallback.name]
          : _stringList(data['librarySections']),
      updatedAt: _parseDate(data['updatedAt']),
      isAdmin: data['isAdmin'] == true,
      badges: _stringList(data['badges']),
      avatarFrame: data['avatarFrame'] is String ? data['avatarFrame'] as String : '',
      title: data['title'] is String ? data['title'] as String : '',
      nameColor: data['nameColor'] is String ? data['nameColor'] as String : '',
      cover: data['cover'] is String ? data['cover'] as String : '',
      profileBackground: data['profileBackground'] is String
          ? data['profileBackground'] as String
          : '',
      entryEffect: data['entryEffect'] is String
          ? data['entryEffect'] as String
          : '',
      leaderboardFrame: data['leaderboardFrame'] is String
          ? data['leaderboardFrame'] as String
          : '',
      commentSticker: data['commentSticker'] is String
          ? data['commentSticker'] as String
          : '',
      pinnedBadge: data['pinnedBadge'] is String
          ? data['pinnedBadge'] as String
          : '',
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'uid': uid,
    'username': username,
    'displayName': displayName,
    'avatar': avatar,
    'bio': bio,
    'joinedAt': joinedAt?.toUtc().toIso8601String(),
    'topGenres': topGenres,
    'totalSeconds': totalSeconds,
    'totalEpisodes': totalEpisodes,
    'weeklySeconds': weeklySeconds,
    'weeklyEpisodes': weeklyEpisodes,
    'prevWeekSeconds': prevWeekSeconds,
    'prevWeekEpisodes': prevWeekEpisodes,
    'weekKey': weekKey,
    'prevWeekKey': prevWeekKey,
    'visible': visible,
    'hidden': hidden,
    'showLibrary': showLibrary,
    'librarySections': librarySections,
    'updatedAt': updatedAt?.toUtc().toIso8601String(),
    'isAdmin': isAdmin,
    'badges': badges,
    'avatarFrame': avatarFrame,
    'title': title,
    'nameColor': nameColor,
    'cover': cover,
    'profileBackground': profileBackground,
    'entryEffect': entryEffect,
    'leaderboardFrame': leaderboardFrame,
    'commentSticker': commentSticker,
    'pinnedBadge': pinnedBadge,
  };
}

/// One title shown in «المفضلة» on the public page.
@immutable
class PublicFavorite {
  const PublicFavorite({
    required this.title,
    required this.coverUrl,
    required this.section,
    required this.refOpaque,
    required this.addedAtMillis,
  });

  final String title;
  final String coverUrl;
  final LibrarySection section;
  final String refOpaque;
  final int addedAtMillis;

  String get docId =>
      sha256.convert(utf8.encode(refOpaque)).toString();

  Map<String, Object?> toJson() => <String, Object?>{
    'title': title,
    'coverUrl': coverUrl,
    'section': section.name,
    'ref': refOpaque,
    'addedAt': addedAtMillis,
  };

  static PublicFavorite? fromMap(Map<String, Object?> data) {
    final String ref = data['ref'] is String ? data['ref']as String : '';
    if (ref.isEmpty) return null;
    final LibrarySection section = LibrarySection.values.firstWhere(
      (LibrarySection value) => value.name == data['section'],
      orElse: () => LibrarySection.watching,
    );
    return PublicFavorite(
      title: data['title'] is String ? data['title']as String : '',
      coverUrl: data['coverUrl'] is String ? data['coverUrl']as String : '',
      section: section,
      refOpaque: ref,
      addedAtMillis: _asInt(data['addedAt']),
    );
  }
}

/// The numbers computed from the local watch statistics.
@immutable
class PublicProfileStats {
  const PublicProfileStats({
    required this.totalSeconds,
    required this.totalEpisodes,
    required this.weeklySeconds,
    required this.weeklyEpisodes,
    required this.prevWeekSeconds,
    required this.prevWeekEpisodes,
    required this.topGenres,
  });

  final int totalSeconds;
  final int totalEpisodes;
  final int weeklySeconds;
  final int weeklyEpisodes;
  final int prevWeekSeconds;
  final int prevWeekEpisodes;
  final List<String> topGenres;
}

/// Adds the watch time whose UTC instant falls inside `[from, to)`.
int watchSecondsInWindow(
  List<DailyWatchStats> daily,
  DateTime from,
  DateTime to,
) {
  int total = 0;
  for (final DailyWatchStats day in daily) {
    final List<int> hours = day.hourSeconds;
    if (hours.isEmpty) {
      final DateTime noon = DateTime(
        day.date.year,
        day.date.month,
        day.date.day,
        12,
      ).toUtc();
      if (!noon.isBefore(from) && noon.isBefore(to)) {
        total += day.watchedSeconds;
      }
      continue;
    }
    for (int hour = 0; hour < hours.length && hour < 24; hour++) {
      final int seconds = hours[hour];
      if (seconds <= 0) continue;
      final DateTime instant = DateTime(
        day.date.year,
        day.date.month,
        day.date.day,
        hour,
      ).toUtc();
      if (!instant.isBefore(from) && instant.isBefore(to)) {
        total += seconds;
      }
    }
  }
  return total;
}

/// Counts the episodes recorded on local days that fall inside the window.
/// Noon local time is used, so a day never lands on the wrong side of a UTC
/// boundary for usual time zones.
int watchEpisodesInWindow(
  List<DailyWatchStats> daily,
  DateTime from,
  DateTime to,
) {
  int total = 0;
  for (final DailyWatchStats day in daily) {
    final DateTime noon = DateTime(
      day.date.year,
      day.date.month,
      day.date.day,
      12,
    ).toUtc();
    if (!noon.isBefore(from) && noon.isBefore(to)) {
      total += day.episodes;
    }
  }
  return total;
}

/// The top three genres by watched time, with every +18 genre left out.
List<String> topPublicGenres(Map<String, int> genreSeconds) {
  final List<MapEntry<String, int>> entries = <MapEntry<String, int>>[
    for (final MapEntry<String, int> entry in genreSeconds.entries)
      if (entry.value > 0 &&
          entry.key.trim().isNotEmpty &&
          !hasAdultGenre(<String>[entry.key]))
        entry,
  ];
  entries.sort((MapEntry<String, int> a, MapEntry<String, int> b) {
    final int byTime = b.value.compareTo(a.value);
    if (byTime != 0) return byTime;
    return a.key.compareTo(b.key);
  });
  final List<String> result = <String>[];
  for (final MapEntry<String, int> entry in entries) {
    final String label = entry.key.trim();
    final String safe = label.length > 40 ? label.substring(0, 40) : label;
    if (!result.contains(safe)) result.add(safe);
    if (result.length == 3) break;
  }
  return result;
}

PublicProfileStats computePublicProfileStats({
  required List<DailyWatchStats> daily,
  required WatchStatsTotals totals,
  required DateTime now,
}) {
  final DateTime weekStart = startOfWeekUtc(now);
  final DateTime weekEnd = weekStart.add(const Duration(days: 7));
  final DateTime prevStart = weekStart.subtract(const Duration(days: 7));
  return PublicProfileStats(
    totalSeconds: totals.totalWatchedSeconds,
    totalEpisodes: totals.uniqueEpisodes,
    weeklySeconds: watchSecondsInWindow(daily, weekStart, weekEnd),
    weeklyEpisodes: watchEpisodesInWindow(daily, weekStart, weekEnd),
    prevWeekSeconds: watchSecondsInWindow(daily, prevStart, weekStart),
    prevWeekEpisodes: watchEpisodesInWindow(daily, prevStart, weekStart),
    topGenres: topPublicGenres(totals.genreSeconds),
  );
}

/// Where a profile sits in the ranking for one metric and period.
enum LeaderboardMetric { hours, episodes }

enum LeaderboardPeriod { weekly, allTime }

/// How the rank moved since the last ranking saved on this device.
enum RankMovement { up, down, same, none }

@immutable
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.profile,
    required this.rank,
    required this.movement,
    this.previousRank,
  });

  final PublicProfile profile;
  final int rank;
  final RankMovement movement;
  final int? previousRank;

  Map<String, Object?> toJson() => <String, Object?>{
    'profile': profile.toJson(),
    'rank': rank,
    'movement': movement.name,
    'previousRank': previousRank,
  };

  static LeaderboardEntry? fromJson(Object? value) {
    if (value is! Map) return null;
    final Map<String, Object?> map = value.map<String, Object?>(
      (Object? key, Object? value) => MapEntry<String, Object?>(key.toString(), value),
    );
    final Object? rawProfile = map['profile'];
    if (rawProfile is! Map) return null;
    final Map<String, Object?> profileMap = rawProfile.map<String, Object?>(
      (Object? key, Object? value) => MapEntry<String, Object?>(key.toString(), value),
    );
    final String uid = profileMap['uid'] is String
        ? profileMap['uid']as String
        : '';
    final PublicProfile? profile = PublicProfile.fromMap(uid, profileMap);
    if (profile == null) return null;
    final String movementName = map['movement'] is String
        ? map['movement']as String
        : '';
    return LeaderboardEntry(
      profile: profile,
      rank: _asInt(map['rank']),
      movement: RankMovement.values.firstWhere(
        (RankMovement value) => value.name == movementName,
        orElse: () => RankMovement.none,
      ),
      previousRank: map['previousRank'] is num
          ? (map['previousRank']! as num).toInt()
          : null,
    );
  }
}

int _primary(PublicProfile p, LeaderboardMetric metric, LeaderboardPeriod period) =>
    switch ((metric, period)) {
      (LeaderboardMetric.hours, LeaderboardPeriod.weekly) => p.weeklySeconds,
      (LeaderboardMetric.hours, LeaderboardPeriod.allTime) => p.totalSeconds,
      (LeaderboardMetric.episodes, LeaderboardPeriod.weekly) => p.weeklyEpisodes,
      (LeaderboardMetric.episodes, LeaderboardPeriod.allTime) => p.totalEpisodes,
    };

int _secondary(PublicProfile p, LeaderboardMetric metric, LeaderboardPeriod period) =>
    switch ((metric, period)) {
      (LeaderboardMetric.hours, LeaderboardPeriod.weekly) => p.weeklyEpisodes,
      (LeaderboardMetric.hours, LeaderboardPeriod.allTime) => p.totalEpisodes,
      (LeaderboardMetric.episodes, LeaderboardPeriod.weekly) => p.weeklySeconds,
      (LeaderboardMetric.episodes, LeaderboardPeriod.allTime) => p.totalSeconds,
    };

/// Ranks visible profiles. The primary metric decides first, then the other
/// metric breaks ties, so equal hours are settled by the episode count.
List<PublicProfile> rankPublicProfiles(
  Iterable<PublicProfile> profiles, {
  required LeaderboardMetric metric,
  required LeaderboardPeriod period,
  required String weekKey,
}) {
  final List<PublicProfile> list = <PublicProfile>[
    for (final PublicProfile profile in profiles)
      if (profile.isPublic &&
          (period == LeaderboardPeriod.allTime || profile.weekKey == weekKey))
        profile,
  ];
  list.sort((PublicProfile a, PublicProfile b) {
    int result = _primary(
      b,
      metric,
      period,
    ).compareTo(_primary(a, metric, period));
    if (result != 0) return result;
    result = _secondary(
      b,
      metric,
      period,
    ).compareTo(_secondary(a, metric, period));
    if (result != 0) return result;
    result = a.username.compareTo(b.username);
    if (result != 0) return result;
    return a.uid.compareTo(b.uid);
  });
  return list.take(10).toList(growable: false);
}

List<LeaderboardEntry> buildLeaderboardEntries(
  List<PublicProfile> ranked,
  Map<String, int> previousRanks,
) {
  return <LeaderboardEntry>[
    for (int index = 0; index < ranked.length; index++)
      LeaderboardEntry(
        profile: ranked[index],
        rank: index + 1,
        previousRank: previousRanks[ranked[index].uid],
        movement: switch (previousRanks[ranked[index].uid]) {
          null => RankMovement.none,
          final int previous when index + 1 < previous => RankMovement.up,
          final int previous when index + 1 > previous => RankMovement.down,
          _ => RankMovement.same,
        },
      ),
  ];
}

/// How two accounts match: half from shared top genres, half from shared works.
/// It exists only when both sides have at least five works.
@immutable
class CompatibilityResult {
  const CompatibilityResult({
    required this.percent,
    required this.sharedRefs,
    required this.sharedCount,
  });

  final int percent;
  final Set<String> sharedRefs;
  final int sharedCount;
}

CompatibilityResult? computeCompatibility({
  required List<String> myGenres,
  required Set<String> myRefs,
  required List<String> otherGenres,
  required Set<String> otherRefs,
}) {
  const int minimumWorks = 5;
  if (myRefs.length < minimumWorks || otherRefs.length < minimumWorks) {
    return null;
  }
  final Set<String> shared = myRefs.intersection(otherRefs);
  final int largerLibrary = myRefs.length > otherRefs.length
      ? myRefs.length
      : otherRefs.length;
  final double sharedScore = largerLibrary == 0
      ? 0
      : shared.length / largerLibrary;
  final Set<String> mySet = <String>{
    for (final String g in myGenres)
      if (g.trim().isNotEmpty) g.trim().toLowerCase(),
  };
  final Set<String> otherSet = <String>{
    for (final String g in otherGenres)
      if (g.trim().isNotEmpty) g.trim().toLowerCase(),
  };
  final Set<String> union = mySet.union(otherSet);
  final double genreScore = union.isEmpty
      ? 0
      : mySet.intersection(otherSet).length / union.length;
  final int percent = ((sharedScore * 0.5 + genreScore * 0.5) * 100)
      .round()
      .clamp(0, 100);
  return CompatibilityResult(
    percent: percent,
    sharedRefs: shared,
    sharedCount: shared.length,
  );
}

/// Picks the better of two weekly records (hours first, then episodes).
int compareWeeklyRecords({
  required int secondsA,
  required int episodesA,
  required int secondsB,
  required int episodesB,
}) {
  final int bySeconds = secondsA.compareTo(secondsB);
  if (bySeconds != 0) return bySeconds;
  return episodesA.compareTo(episodesB);
}
