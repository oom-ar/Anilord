import 'dart:convert';

import 'package:anilord/core/settings/adult_content.dart';
import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/library/domain/library_entry.dart';
import 'package:anilord/features/library/domain/library_repository.dart';
import 'package:anilord/features/library/domain/library_section.dart';
import 'package:anilord/features/public_profile/data/public_profile_images.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
import 'package:anilord/features/public_profile/domain/week_key.dart';
import 'package:anilord/features/watch_stats/domain/watch_stats_models.dart';
import 'package:anilord/features/watch_stats/domain/watch_stats_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The own-profile state the settings section reads.
class OwnPublicProfileState {
  const OwnPublicProfileState({
    required this.settings,
    required this.hasCover,
    this.profile,
    this.offline = false,
    this.bioCleared = false,
    this.coverCleared = false,
    this.avatarCleared = false,
  });

  final PublicProfileSettings settings;
  final bool hasCover;
  final PublicProfile? profile;
  final bool offline;
  final bool bioCleared;
  final bool coverCleared;
  final bool avatarCleared;
}

/// One public page loaded from Firestore.
/// Rank among visible accounts, all time: more seconds first, then more
/// episodes. Both counts exclude the profile itself.
int profileRankFromCounts({
  required int greaterSeconds,
  required int tiedMoreEpisodes,
}) => greaterSeconds + tiedMoreEpisodes + 1;

class PublicPageData {
  const PublicPageData({
    required this.closed,
    this.profile,
    this.coverDataUrl,
    this.favorites = const <PublicFavorite>[],
    this.winnerWeekKey,
    this.rank,
    this.rankFailed = false,
    this.isAdmin = false,
    this.badges = const <String>[],
    this.compatibility,
    this.sharedFavorites = const <PublicFavorite>[],
  });

  const PublicPageData.closed()
    : closed = true,
      profile = null,
      coverDataUrl = null,
      favorites = const <PublicFavorite>[],
      winnerWeekKey = null,
      rank = null,
      rankFailed = false,
      isAdmin = false,
      badges = const <String>[],
      compatibility = null,
      sharedFavorites = const <PublicFavorite>[];

  final bool closed;
  final PublicProfile? profile;
  final String? coverDataUrl;
  final List<PublicFavorite> favorites;
  final String? winnerWeekKey;
  final int? rank;

  /// True when the rank query failed, so the page can offer a retry instead
  /// of showing a silent dash.
  final bool rankFailed;
  final bool isAdmin;
  final List<String> badges;
  final CompatibilityResult? compatibility;
  final List<PublicFavorite> sharedFavorites;
}

class LeaderboardLoadResult {
  const LeaderboardLoadResult({
    required this.entries,
    required this.fromCache,
    required this.weekKey,
    required this.fetchedAt,
  });

  final List<LeaderboardEntry> entries;
  final bool fromCache;
  final String weekKey;
  final DateTime fetchedAt;
}

class PublicProfileService {
  PublicProfileService(
    FirebaseFirestore? firestore,
    this._library,
    this._stats, {
    required SharedPreferences preferences,
    Future<String> Function(String)? avatarCompressor,
    DateTime Function()? clock,
  }) : _providedFirestore = firestore,
       _prefs = preferences,
       _avatarCompressor = avatarCompressor ?? compressAvatarThumbnail,
       _clock = clock ?? DateTime.now;

  final FirebaseFirestore? _providedFirestore;
  FirebaseFirestore get _firestore => _providedFirestore ?? Backend.firestore;
  final LibraryRepository _library;
  final WatchStatsRepository _stats;
  final SharedPreferences _prefs;
  final Future<String> Function(String) _avatarCompressor;
  final DateTime Function() _clock;

  DocumentReference<Map<String, dynamic>> _profileRef(String uid) =>
      _firestore.collection('publicProfiles').doc(uid);

  CollectionReference<Map<String, dynamic>> _favoritesCol(String uid) =>
      _profileRef(uid).collection('favorites');

  DocumentReference<Map<String, dynamic>> _coverRef(String uid) =>
      _profileRef(uid).collection('cover').doc('main');

  String _settingsKey(String uid) => 'publicProfile.settings.$uid';
  String _lastWriteKey(String uid) => 'publicProfile.lastWrite.$uid';
  String _avatarHashKey(String uid) => 'publicProfile.avatarHash.$uid';
  String _avatarThumbKey(String uid) => 'publicProfile.avatarThumb.$uid';
  String _favCacheKey(String uid) => 'publicProfile.favorites.$uid';
  String _leaderboardCacheKey(
    String uid,
    LeaderboardMetric metric,
    LeaderboardPeriod period,
  ) => 'publicProfile.leaderboard.$uid.${metric.name}.${period.name}';
  String _leaderboardRanksKey(
    String uid,
    LeaderboardMetric metric,
    LeaderboardPeriod period,
  ) => 'publicProfile.ranks.$uid.${metric.name}.${period.name}';
  String _awardKey(String uid, String weekKey) =>
      'publicProfile.award.$uid.$weekKey';

  // ------------------------------------------------------------ settings

  PublicProfileSettings _readSettings(String uid) {
    final String? raw = _prefs.getString(_settingsKey(uid));
    if (raw != null) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map) {
          return PublicProfileSettings.fromJson(
            decoded.map<String, Object?>(
              (Object? key, Object? value) =>
                  MapEntry<String, Object?>(key.toString(), value),
            ),
          );
        }
      } on Object {
        // Fall through to the defaults.
      }
    }
    return const PublicProfileSettings();
  }

  Future<void> _writeSettings(String uid, PublicProfileSettings settings) =>
      _prefs.setString(_settingsKey(uid), jsonEncode(settings.toJson()));

  Future<OwnPublicProfileState> loadOwnState(String uid) async {
    PublicProfileSettings settings = _readSettings(uid);
    PublicProfile? profile;
    bool hasCover = false;
    bool bioCleared = false;
    bool coverCleared = false;
    bool avatarCleared = false;
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap = await _profileRef(
        uid,
      ).get();
      if (snap.exists) {
        profile = PublicProfile.fromMap(uid, snap.data() ?? const {});
        if (profile != null) {
          settings = profile.settings;
          await _writeSettings(uid, settings);
        }
      }
      final DocumentSnapshot<Map<String, dynamic>> cover = await _coverRef(
        uid,
      ).get();
      hasCover = cover.exists;
      try {
        final DocumentSnapshot<Map<String, dynamic>> moderation = await _firestore
            .collection('moderation')
            .doc(uid)
            .get();
        if (moderation.exists) {
          final Map<String, Object?> data =
              moderation.data() ?? const <String, Object?>{};
          bioCleared = data['bioCleared'] == true;
          coverCleared = data['coverCleared'] == true;
          avatarCleared = data['avatarCleared'] == true;
          if (bioCleared) settings = settings.copyWith(bio: '');
          if (coverCleared) hasCover = false;
        }
      } on Object {
        // Moderation flags stay false when the read is unavailable.
      }
    } on Object {
      return OwnPublicProfileState(
        settings: settings,
        hasCover: hasCover,
        offline: true,
        bioCleared: bioCleared,
        coverCleared: coverCleared,
        avatarCleared: avatarCleared,
      );
    }
    return OwnPublicProfileState(
      settings: settings,
      hasCover: hasCover,
      profile: profile,
      bioCleared: bioCleared,
      coverCleared: coverCleared,
      avatarCleared: avatarCleared,
    );
  }

  /// Saves a user choice at once, then rewrites the public document with the
  /// new settings and the latest local numbers.
  Future<void> saveSettings({
    required AppUser user,
    required PublicProfileSettings settings,
  }) async {
    if (user.isGuest || user.username == null || user.username!.isEmpty) return;
    await _writeSettings(user.id, settings);
    await _writeProfile(user, settingsOverride: settings);
  }

  Future<void> saveCover(String uid, String dataUrl) async {
    await _coverRef(uid).set(<String, Object?>{
      'data': dataUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteCover(String uid) async {
    await _coverRef(uid).delete();
  }

  // ---------------------------------------------------------- auto sync

  /// Creates or refreshes the public profile when the 15-minute window has
  /// elapsed. Never throws: a sync failure must not break app start-up.
  Future<bool> syncIfDue(AppUser user, {bool force = false}) async {
    if (user.isGuest || user.username == null || user.username!.isEmpty) {
      return false;
    }
    final DateTime now = _clock().toUtc();
    final int? last = _prefs.getInt(_lastWriteKey(user.id));
    if (!force &&
        last != null &&
        now.millisecondsSinceEpoch - last <
            kPublicSyncInterval.inMilliseconds) {
      return false;
    }
    try {
      await _writeProfile(user);
      return true;
    } on Object {
      return false;
    }
  }

  /// App open: award the ended week when this account is an admin, then sync
  /// the public profile when it is due.
  Future<void> onAppOpen(AppUser user) async {
    if (user.isGuest) return;
    try {
      await maybeAwardWeekly(user);
    } on Object {
      // A failed award is retried on the next open or resume.
    }
    await syncIfDue(user);
  }

  /// App moved to the background: flush the public profile with fresh data.
  Future<bool> onBackground(AppUser user) => syncIfDue(user, force: true);

  static const Map<String, Object?> _emptyCosmetics = <String, Object?>{
    'avatarFrame': '',
    'title': '',
    'nameColor': '',
    'cover': '',
    'profileBackground': '',
    'entryEffect': '',
    'leaderboardFrame': '',
    'commentSticker': '',
    'pinnedBadge': '',
  };

  Future<void> _writeProfile(
    AppUser user, {
    PublicProfileSettings? settingsOverride,
  }) async {
    final String uid = user.id;
    final String username = user.username ?? '';
    if (username.isEmpty) return;
    final DateTime now = _clock().toUtc();
    final DocumentSnapshot<Map<String, dynamic>> existingSnap = await _profileRef(
      uid,
    ).get();
    final Map<String, Object?> existingData =
        existingSnap.data() ?? const <String, Object?>{};
    final PublicProfile? existing = existingSnap.exists
        ? PublicProfile.fromMap(uid, existingData)
        : null;
    // Admin moderation overrides are respected on every sync. A cleared photo
    // or bio never comes back from the local cache, and an admin hide stays.
    bool avatarCleared = false;
    bool bioCleared = false;
    bool moderationHidden = false;
    try {
      final DocumentSnapshot<Map<String, dynamic>> moderationSnap =
          await _firestore.collection('moderation').doc(uid).get();
      if (moderationSnap.exists) {
        final Map<String, Object?> moderation =
            moderationSnap.data() ?? const <String, Object?>{};
        avatarCleared = moderation['avatarCleared'] == true;
        bioCleared = moderation['bioCleared'] == true;
        moderationHidden = moderation['hidden'] == true;
      }
    } on Object {
      // Without the moderation read the normal owner rules still apply.
    }
    final bool hidden = existingData['hidden'] == true || moderationHidden;
    final PublicProfileSettings rawSettings =
        settingsOverride ?? existing?.settings ?? _readSettings(uid);
    final PublicProfileSettings settings = bioCleared
        ? rawSettings.copyWith(bio: '')
        : rawSettings;
    await _writeSettings(uid, settings);

    final List<DailyWatchStats> daily = await _stats.watchDaily().first;
    final WatchStatsTotals totals = await _stats.watchTotals().first;
    final PublicProfileStats stats = computePublicProfileStats(
      daily: daily,
      totals: totals,
      now: now,
    );
    final String avatar = avatarCleared
        ? ''
        : await _avatarThumbnail(uid, user.avatarUrl);
    final DateTime joinedAt =
        existing?.joinedAt ?? user.joinedAt?.toUtc() ?? now;
    final String displayName = user.displayName.trim().isEmpty
        ? username
        : user.displayName.trim();
    final List<String> sections = <String>[
      for (final LibrarySection section in LibrarySection.values)
        if (settings.sections.contains(section)) section.name,
    ];
    // The equipped shop items follow the public profile so the public page,
    // leaderboard and comments show the same look without extra reads.
    Map<String, Object?> equipped = _emptyCosmetics;
    try {
      final DocumentSnapshot<Map<String, dynamic>> gameProfile = await _firestore
          .doc('users/$uid/gameProfile/main')
          .get();
      final Map<String, dynamic>? raw = gameProfile.data();
      if (raw != null) {
        String read(String key) => raw[key] is String ? raw[key] as String : '';
        equipped = <String, Object?>{
          'avatarFrame': read('avatarFrame'),
          'title': read('title'),
          'nameColor': read('nameColor'),
          'cover': read('cover'),
          'profileBackground': read('profileBackground'),
          'entryEffect': read('entryEffect'),
          'leaderboardFrame': read('leaderboardFrame'),
          'commentSticker': read('commentSticker'),
          'pinnedBadge': read('pinnedBadge'),
        };
      }
    } on Object {
      // Without the equipped read the previous values stay empty.
    }
    await _profileRef(uid).set(<String, Object?>{
      'uid': uid,
      'username': username,
      'displayName': displayName,
      'avatar': avatar,
      'bio': settings.bio,
      'joinedAt': Timestamp.fromDate(joinedAt),
      'topGenres': stats.topGenres,
      'totalSeconds': stats.totalSeconds,
      'totalEpisodes': stats.totalEpisodes,
      'weeklySeconds': stats.weeklySeconds,
      'weeklyEpisodes': stats.weeklyEpisodes,
      'prevWeekSeconds': stats.prevWeekSeconds,
      'prevWeekEpisodes': stats.prevWeekEpisodes,
      'weekKey': currentWeekKey(now),
      'prevWeekKey': previousWeekKey(now),
      'visible': settings.visible,
      'hidden': hidden,
      'showLibrary': settings.showLibrary,
      'librarySections': sections,
      'schemaVersion': kPublicSchemaVersion,
      ...equipped,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await _syncFavorites(uid, settings);
    await _prefs.setInt(_lastWriteKey(uid), now.millisecondsSinceEpoch);
  }

  Future<String> _avatarThumbnail(String uid, String? avatarUrl) async {
    final String source = avatarUrl ?? '';
    if (source.isEmpty) {
      await _prefs.remove(_avatarHashKey(uid));
      await _prefs.remove(_avatarThumbKey(uid));
      return '';
    }
    final String hash = sha256.convert(utf8.encode(source)).toString();
    if (_prefs.getString(_avatarHashKey(uid)) == hash) {
      return _prefs.getString(_avatarThumbKey(uid)) ?? '';
    }
    try {
      final String thumb = await _avatarCompressor(source);
      if (thumb.isNotEmpty) {
        await _prefs.setString(_avatarHashKey(uid), hash);
        await _prefs.setString(_avatarThumbKey(uid), thumb);
        return thumb;
      }
    } on Object {
      // Keep the previous thumbnail when compression fails.
    }
    return _prefs.getString(_avatarThumbKey(uid)) ?? '';
  }

  bool _isAdultWork(LibraryEntry entry) {
    final List<String> genres = entry.snapshot.genres;
    if (hasAdultGenre(genres)) return true;
    return genres.isEmpty && hasAdultTitle(entry.snapshot.title);
  }

  Future<void> _syncFavorites(
    String uid,
    PublicProfileSettings settings,
  ) async {
    final List<LibraryEntry> entries = await _library.watchAll().first;
    final List<PublicFavorite> favorites = <PublicFavorite>[];
    if (settings.showLibrary && settings.sections.isNotEmpty) {
      final List<LibraryEntry> selected = <LibraryEntry>[
        for (final LibraryEntry entry in entries)
          if (settings.sections.contains(entry.section) && !_isAdultWork(entry))
            entry,
      ];
      selected.sort(
        (LibraryEntry a, LibraryEntry b) => b.updatedAt.compareTo(a.updatedAt),
      );
      for (final LibraryEntry entry in selected) {
        if (favorites.length >= kPublicFavoritesMax) break;
        final String ref = entry.animeRef.opaque;
        if (ref.length > 1500) continue;
        final String title = entry.snapshot.title.trim();
        if (title.isEmpty) continue;
        favorites.add(
          PublicFavorite(
            title: title.length > 200 ? title.substring(0, 200) : title,
            coverUrl: entry.snapshot.coverUrl.length > 500
                ? entry.snapshot.coverUrl.substring(0, 500)
                : entry.snapshot.coverUrl,
            section: entry.section,
            refOpaque: ref,
            addedAtMillis: entry.addedAt.millisecondsSinceEpoch,
          ),
        );
      }
    }

    final Map<String, String> oldCache = <String, String>{};
    final String? oldRaw = _prefs.getString(_favCacheKey(uid));
    if (oldRaw != null) {
      try {
        final Object? decoded = jsonDecode(oldRaw);
        if (decoded is Map) {
          for (final MapEntry<Object?, Object?> entry in decoded.entries) {
            if (entry.value is String) {
              oldCache[entry.key.toString()] = entry.value as String;
            }
          }
        }
      } on Object {
        // Start from an empty cache.
      }
    }

    final Map<String, PublicFavorite> nextById = <String, PublicFavorite>{
      for (final PublicFavorite favorite in favorites)
        favorite.docId: favorite,
    };
    final Map<String, String> nextSignatures = <String, String>{
      for (final MapEntry<String, PublicFavorite> entry in nextById.entries)
        entry.key: jsonEncode(entry.value.toJson()),
    };
    final Set<String> toDelete = <String>{
      for (final String id in oldCache.keys)
        if (!nextById.containsKey(id)) id,
    };
    final List<PublicFavorite> toWrite = <PublicFavorite>[
      for (final PublicFavorite favorite in favorites)
        if (oldCache[favorite.docId] != nextSignatures[favorite.docId])
          favorite,
    ];

    // When the local cache did not know about an earlier library share, read
    // the subcollection once so stale documents from another device go away.
    if (oldCache.isEmpty && favorites.isNotEmpty) {
      try {
        final QuerySnapshot<Map<String, dynamic>> snap = await _favoritesCol(
          uid,
        ).get();
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
          if (!nextById.containsKey(doc.id)) toDelete.add(doc.id);
        }
      } on Object {
        // The stale documents are cleaned on the next sync.
      }
    }

    if (toDelete.isNotEmpty || toWrite.isNotEmpty) {
      final WriteBatch batch = _firestore.batch();
      for (final String id in toDelete) {
        batch.delete(_favoritesCol(uid).doc(id));
      }
      for (final PublicFavorite favorite in toWrite) {
        batch.set(_favoritesCol(uid).doc(favorite.docId), <String, Object?>{
          ...favorite.toJson(),
          'schemaVersion': 1,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
    await _prefs.setString(_favCacheKey(uid), jsonEncode(nextSignatures));
  }

  // ----------------------------------------------------------- public page

  Future<PublicPageData> loadPublicPage({
    required String uid,
    required DateTime now,
  }) async {
    DocumentSnapshot<Map<String, dynamic>> snap;
    try {
      snap = await _profileRef(uid).get();
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied' || error.code == 'not-found') {
        return const PublicPageData.closed();
      }
      rethrow;
    }
    if (!snap.exists) return const PublicPageData.closed();
    final PublicProfile? profile = PublicProfile.fromMap(
      uid,
      snap.data() ?? const <String, Object?> {},
    );
    bool isAdminProfile = false;
    bool viewerIsAdmin = false;
    final User? viewer = Backend.authOrNull?.currentUser;
    if (viewer == null) {
      // The rules let a guest read only an admin's public page, so a
      // successful profile read without a session means it is an admin page.
      isAdminProfile = true;
    } else {
      try {
        final DocumentSnapshot<Map<String, dynamic>> admin = await _firestore
            .collection('admins')
            .doc(uid)
            .get();
        isAdminProfile = admin.exists;
        final DocumentSnapshot<Map<String, dynamic>> viewerAdmin =
            await _firestore.collection('admins').doc(viewer.uid).get();
        viewerIsAdmin = viewerAdmin.exists;
      } on Object {
        // Keep the public-only visibility check when the admin lookup fails.
      }
    }
    if (profile == null ||
        (!profile.isPublic && !isAdminProfile && !viewerIsAdmin)) {
      return const PublicPageData.closed();
    }
    PublicProfile visibleProfile = profile;
    if (!profile.hasCosmetics) {
      // Profiles written before the equipped mirror existed still show the
      // owner's equipped items from the showcase document.
      try {
        final DocumentSnapshot<Map<String, dynamic>> showcase = await _firestore
            .doc('gameShowcase/$uid')
            .get();
        final Map<String, dynamic>? raw = showcase.data();
        if (raw != null) {
          String read(String key) => raw[key] is String ? raw[key] as String : '';
          visibleProfile = profile.copyWith(
            avatarFrame: read('avatarFrame'),
            title: read('title'),
            nameColor: read('nameColor'),
            cover: read('cover'),
            profileBackground: read('profileBackground'),
            entryEffect: read('entryEffect'),
            leaderboardFrame: read('leaderboardFrame'),
            commentSticker: read('commentSticker'),
            pinnedBadge: read('pinnedBadge'),
          );
        }
      } on Object {
        // Keep the profile as stored.
      }
    }

    String? coverDataUrl;
    try {
      final DocumentSnapshot<Map<String, dynamic>> cover = await _coverRef(
        uid,
      ).get();
      final Object? data = cover.data()?['data'];
      if (cover.exists && data is String && data.isNotEmpty) {
        coverDataUrl = data;
      }
    } on Object {
      coverDataUrl = null;
    }

    List<PublicFavorite> favorites = const <PublicFavorite>[];
    if (visibleProfile.showLibrary) {
      try {
        final QuerySnapshot<Map<String, dynamic>> favSnap = await _favoritesCol(
          uid,
        ).orderBy('addedAt', descending: true).limit(kPublicFavoritesMax).get();
        favorites = favSnap.docs
            .map(
              (QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
                  PublicFavorite.fromMap(doc.data()),
            )
            .whereType<PublicFavorite>()
            .toList();
      } on Object {
        favorites = const <PublicFavorite>[];
      }
    }

    String? winnerWeekKey;
    try {
      final QuerySnapshot<Map<String, dynamic>> winners = await _firestore
          .collection('weeklyWinners')
          .where('uid', isEqualTo: uid)
          .limit(1)
          .get();
      if (winners.docs.isNotEmpty) {
        final Object? key = winners.docs.first.data()['weekKey'];
        if (key is String && key.isNotEmpty) winnerWeekKey = key;
      }
    } on Object {
      winnerWeekKey = null;
    }

    int? rank;
    bool rankFailed = false;
    try {
      final AggregateQuerySnapshot greaterSeconds = await _firestore
          .collection('publicProfiles')
          .where('visible', isEqualTo: true)
          .where('hidden', isEqualTo: false)
          .where('totalSeconds', isGreaterThan: visibleProfile.totalSeconds)
          .count()
          .get();
      // Same hours: more watched episodes comes first, matching the leaderboard.
      final AggregateQuerySnapshot tiedMoreEpisodes = await _firestore
          .collection('publicProfiles')
          .where('visible', isEqualTo: true)
          .where('hidden', isEqualTo: false)
          .where('totalSeconds', isEqualTo: visibleProfile.totalSeconds)
          .where('totalEpisodes', isGreaterThan: visibleProfile.totalEpisodes)
          .count()
          .get();
      rank = profileRankFromCounts(
        greaterSeconds: greaterSeconds.count ?? 0,
        tiedMoreEpisodes: tiedMoreEpisodes.count ?? 0,
      );
    } on Object {
      rank = null;
      rankFailed = true;
    }

    List<String> badges = const <String>[];
    try {
      final DocumentSnapshot<Map<String, dynamic>> badgeSnap = await _firestore
          .collection('userBadges')
          .doc(uid)
          .get();
      if (badgeSnap.exists) {
        final Object? ids = badgeSnap.data()?['ids'];
        if (ids is List) {
          badges = <String>[
            for (final Object? item in ids)
              if (item is String && item.isNotEmpty) item,
          ];
        }
      }
    } on Object {
      badges = const <String>[];
    }

    CompatibilityResult? compatibility;
    List<PublicFavorite> sharedFavorites = const <PublicFavorite>[];
    if (viewer != null && viewer.uid != uid && visibleProfile.showLibrary && favorites.isNotEmpty) {
      try {
        final List<LibraryEntry> mine = await _library.watchAll().first;
        final Set<String> myRefs = <String>{
          for (final LibraryEntry entry in mine)
            if (!_isAdultWork(entry)) entry.animeRef.opaque,
        };
        List<String> myGenres = const <String>[];
        try {
          final DocumentSnapshot<Map<String, dynamic>> mySnap =
              await _profileRef(viewer.uid).get();
          final Object? rawGenres = mySnap.data()?['topGenres'];
          if (rawGenres is List) {
            myGenres = <String>[
              for (final Object? g in rawGenres)
                if (g is String) g,
            ];
          }
        } on Object {
          myGenres = const <String>[];
        }
        final Set<String> otherRefs = <String>{
          for (final PublicFavorite favorite in favorites) favorite.refOpaque,
        };
        compatibility = computeCompatibility(
          myGenres: myGenres,
          myRefs: myRefs,
          otherGenres: visibleProfile.topGenres,
          otherRefs: otherRefs,
        );
        final CompatibilityResult? result = compatibility;
        if (result != null && result.sharedRefs.isNotEmpty) {
          sharedFavorites = <PublicFavorite>[
            for (final PublicFavorite favorite in favorites)
              if (result.sharedRefs.contains(favorite.refOpaque)) favorite,
          ];
        }
      } on Object {
        compatibility = null;
      }
    }

    return PublicPageData(
      closed: false,
      profile: visibleProfile.copyWith(badges: badges),
      coverDataUrl: coverDataUrl,
      favorites: favorites,
      winnerWeekKey: winnerWeekKey,
      rank: rank,
      rankFailed: rankFailed,
      isAdmin: isAdminProfile,
      badges: badges,
      compatibility: compatibility,
      sharedFavorites: sharedFavorites,
    );
  }

  /// Only the saved copy of one leaderboard, read without any network call so
  /// the screen can draw it at once and refresh quietly behind it.
  LeaderboardLoadResult? readCachedLeaderboard({
    required String currentUid,
    required LeaderboardMetric metric,
    required LeaderboardPeriod period,
  }) {
    final DateTime now = _clock().toUtc();
    final String weekKey = currentWeekKey(now);
    final String cacheKey = _leaderboardCacheKey(currentUid, metric, period);
    final String? raw = _prefs.getString(cacheKey);
    if (raw == null) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final int fetchedAt = decoded['fetchedAt'] is num
          ? (decoded['fetchedAt']! as num).toInt()
          : 0;
      final bool sameWeek =
          period == LeaderboardPeriod.allTime || decoded['weekKey'] == weekKey;
      if (!sameWeek) return null;
      final List<LeaderboardEntry> cached = <LeaderboardEntry>[];
      for (final Object? item
          in (decoded['entries'] as List<Object?>?) ?? const <Object?>[]) {
        final LeaderboardEntry? entry = LeaderboardEntry.fromJson(item);
        if (entry != null) cached.add(entry);
      }
      return LeaderboardLoadResult(
        entries: cached,
        fromCache: true,
        weekKey: weekKey,
        fetchedAt: DateTime.fromMillisecondsSinceEpoch(
          fetchedAt,
          isUtc: true,
        ),
      );
    } on Object {
      return null;
    }
  }

  /// Public accounts whose @username starts with the typed text, limited to
  /// ten. Only visible, non-hidden accounts can match.
  Future<List<PublicProfile>> searchPublicProfiles(
    String raw, {
    int limit = 10,
  }) async {
    final String prefix = raw.trim().toLowerCase().replaceAll('@', '');
    if (prefix.length < 2) return const <PublicProfile>[];
    final QuerySnapshot<Map<String, dynamic>> snap = await _firestore
        .collection('publicProfiles')
        .where('visible', isEqualTo: true)
        .where('hidden', isEqualTo: false)
        .orderBy('username')
        .startAt(<Object?>[prefix])
        .endAt(<Object?>['$prefix\uf8ff'])
        .limit(limit)
        .get();
    if (snap.docs.isEmpty) return const <PublicProfile>[];
    Set<String> adminUids = const <String>{};
    Map<String, List<String>> badgeMap = const <String, List<String>>{};
    try {
      final QuerySnapshot<Map<String, dynamic>> admins = await _firestore
          .collection('admins')
          .get();
      adminUids = <String>{for (final doc in admins.docs) doc.id};
    } on Object {
      adminUids = const <String>{};
    }
    try {
      final QuerySnapshot<Map<String, dynamic>> badgeSnap = await _firestore
          .collection('userBadges')
          .limit(500)
          .get();
      badgeMap = <String, List<String>>{
        for (final doc in badgeSnap.docs)
          doc.id: <String>[
            if (doc.data()['ids'] is List)
              for (final Object? item in doc.data()['ids']! as List<Object?>)
                if (item is String) item,
          ],
      };
    } on Object {
      badgeMap = const <String, List<String>>{};
    }
    final List<PublicProfile> result = <PublicProfile>[];
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final PublicProfile? profile = PublicProfile.fromMap(doc.id, doc.data());
      if (profile == null) continue;
      result.add(
        profile.copyWith(
          isAdmin: adminUids.contains(doc.id),
          badges: badgeMap[doc.id] ?? const <String>[],
        ),
      );
    }
    return result;
  }

  // ---------------------------------------------------------- leaderboard

  Future<LeaderboardLoadResult?> loadLeaderboard({
    required String currentUid,
    required LeaderboardMetric metric,
    required LeaderboardPeriod period,
    bool forceRefresh = false,
  }) async {
    final DateTime now = _clock().toUtc();
    final String weekKey = currentWeekKey(now);
    final String cacheKey = _leaderboardCacheKey(currentUid, metric, period);
    if (!forceRefresh) {
      final String? raw = _prefs.getString(cacheKey);
      if (raw != null) {
        try {
          final Object? decoded = jsonDecode(raw);
          if (decoded is Map) {
            final int fetchedAt = decoded['fetchedAt'] is num
                ? (decoded['fetchedAt']! as num).toInt()
                : 0;
            final bool fresh =
                now.millisecondsSinceEpoch - fetchedAt <
                const Duration(hours: 1).inMilliseconds;
            final bool sameWeek =
                period == LeaderboardPeriod.allTime ||
                decoded['weekKey'] == weekKey;
            if (fresh && sameWeek) {
              final List<LeaderboardEntry> cached = <LeaderboardEntry>[];
              for (final Object? item
                  in (decoded['entries'] as List<Object?>?) ??
                      const <Object?>[]) {
                final LeaderboardEntry? entry = LeaderboardEntry.fromJson(item);
                if (entry != null) cached.add(entry);
              }
              return LeaderboardLoadResult(
                entries: cached,
                fromCache: true,
                weekKey: weekKey,
                fetchedAt: DateTime.fromMillisecondsSinceEpoch(
                  fetchedAt,
                  isUtc: true,
                ),
              );
            }
          }
        } on Object {
          // A broken cache is ignored and fetched again.
        }
      }
    }

    // The week key is checked on the device by rankPublicProfiles instead of
    // being an equality filter on the server. A profile that has not opened
    // the app since the week rolled over still carries the old weekKey, and a
    // server filter would drop it before it could be judged. Ordering only by
    // the visible/hidden flags and the two counters also needs the two stable
    // composite indexes that ship in firestore.indexes.json.
    Query<Map<String, dynamic>> query = _firestore
        .collection('publicProfiles')
        .where('visible', isEqualTo: true)
        .where('hidden', isEqualTo: false);
    final String primaryField;
    final String secondaryField;
    switch ((metric, period)) {
      case (LeaderboardMetric.hours, LeaderboardPeriod.weekly):
        primaryField = 'weeklySeconds';
        secondaryField = 'weeklyEpisodes';
      case (LeaderboardMetric.hours, LeaderboardPeriod.allTime):
        primaryField = 'totalSeconds';
        secondaryField = 'totalEpisodes';
      case (LeaderboardMetric.episodes, LeaderboardPeriod.weekly):
        primaryField = 'weeklyEpisodes';
        secondaryField = 'weeklySeconds';
      case (LeaderboardMetric.episodes, LeaderboardPeriod.allTime):
        primaryField = 'totalEpisodes';
        secondaryField = 'totalSeconds';
    }
    query = query
        .orderBy(primaryField, descending: true)
        .orderBy(secondaryField, descending: true)
        .limit(100);
    final QuerySnapshot<Map<String, dynamic>> snap = await query.get();
    Set<String> adminUids = const <String>{};
    try {
      final QuerySnapshot<Map<String, dynamic>> admins = await _firestore
          .collection('admins')
          .get();
      adminUids = <String>{
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in admins.docs)
          doc.id,
      };
    } on Object {
      adminUids = const <String>{};
    }
    Map<String, List<String>> badgeMap = const <String, List<String>>{};
    try {
      final QuerySnapshot<Map<String, dynamic>> badgeSnap = await _firestore
          .collection('userBadges')
          .limit(500)
          .get();
      badgeMap = <String, List<String>>{
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in badgeSnap.docs)
          doc.id: <String>[
            if (doc.data()['ids'] is List)
              for (final Object? item
                  in doc.data()['ids']! as List<Object?>)
                if (item is String) item,
          ],
      };
    } on Object {
      badgeMap = const <String, List<String>>{};
    }
    final List<PublicProfile> profiles = <PublicProfile>[];
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final PublicProfile? profile = PublicProfile.fromMap(doc.id, doc.data());
      if (profile != null) {
        profiles.add(
          profile.copyWith(
            isAdmin: adminUids.contains(doc.id),
            badges: badgeMap[doc.id] ?? const <String>[],
          ),
        );
      }
    }
    final List<PublicProfile> ranked = rankPublicProfiles(
      profiles,
      metric: metric,
      period: period,
      weekKey: weekKey,
    );
    final Map<String, int> previousRanks = _readRankMap(
      _leaderboardRanksKey(currentUid, metric, period),
    );
    final List<LeaderboardEntry> entries = buildLeaderboardEntries(
      ranked,
      previousRanks,
    );
    final Map<String, int> nextRanks = <String, int>{
      for (final LeaderboardEntry entry in entries) entry.profile.uid: entry.rank,
    };
    await _prefs.setString(
      _leaderboardRanksKey(currentUid, metric, period),
      jsonEncode(nextRanks),
    );
    await _prefs.setString(
      cacheKey,
      jsonEncode(<String, Object?>{
        'fetchedAt': now.millisecondsSinceEpoch,
        'weekKey': weekKey,
        'entries': <Object?>[for (final LeaderboardEntry e in entries) e.toJson()],
      }),
    );
    return LeaderboardLoadResult(
      entries: entries,
      fromCache: false,
      weekKey: weekKey,
      fetchedAt: now,
    );
  }

  Map<String, int> _readRankMap(String key) {
    try {
      final String? raw = _prefs.getString(key);
      if (raw == null) return const <String, int>{};
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return const <String, int>{};
      return <String, int>{
        for (final MapEntry<Object?, Object?> entry in decoded.entries)
          if (entry.value is num)
            entry.key.toString(): (entry.value! as num).toInt(),
      };
    } on Object {
      return const <String, int>{};
    }
  }

  // -------------------------------------------------------- weekly winner

  Future<bool> _isAdmin(String uid) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> doc = await _firestore
          .collection('admins')
          .doc(uid)
          .get();
      return doc.exists;
    } on Object {
      return false;
    }
  }

  /// Award the ended week once per admin and week. Only accounts listed in
  /// admins/{uid} from the Firebase Console can write a winner.
  Future<void> maybeAwardWeekly(AppUser user) async {
    if (user.isGuest) return;
    final DateTime now = _clock().toUtc();
    final String endedKey = previousWeekKey(now);
    final String doneKey = _awardKey(user.id, endedKey);
    if (_prefs.getBool(doneKey) == true) return;
    if (!await _isAdmin(user.id)) return;
    try {
      final DocumentSnapshot<Map<String, dynamic>> existing = await _firestore
          .collection('weeklyWinners')
          .doc(endedKey)
          .get();
      if (existing.exists) {
        await _prefs.setBool(doneKey, true);
        return;
      }
    } on Object {
      // Offline: retry later instead of marking the week done.
      return;
    }

    final String currentKey = currentWeekKey(now);
    PublicProfile? best;
    int bestSeconds = -1;
    int bestEpisodes = -1;

    void consider(PublicProfile profile, int seconds, int episodes) {
      if (best == null ||
          compareWeeklyRecords(
                secondsA: seconds,
                episodesA: episodes,
                secondsB: bestSeconds,
                episodesB: bestEpisodes,
              ) >
              0) {
        best = profile;
        bestSeconds = seconds;
        bestEpisodes = episodes;
      }
    }

    try {
      // Profiles already refreshed this week carry the ended week in
      // prevWeekSeconds/prevWeekEpisodes.
      final QuerySnapshot<Map<String, dynamic>> currentWeek = await _firestore
          .collection('publicProfiles')
          .where('visible', isEqualTo: true)
          .where('hidden', isEqualTo: false)
          .where('weekKey', isEqualTo: currentKey)
          .orderBy('prevWeekSeconds', descending: true)
          .orderBy('prevWeekEpisodes', descending: true)
          .limit(1)
          .get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
          in currentWeek.docs) {
        final PublicProfile? profile = PublicProfile.fromMap(doc.id, doc.data());
        if (profile != null) {
          consider(profile, profile.prevWeekSeconds, profile.prevWeekEpisodes);
        }
      }

      // Profiles that have not opened the app yet this week still carry the
      // ended week in weeklySeconds/weeklyEpisodes.
      final QuerySnapshot<Map<String, dynamic>> previousWeek = await _firestore
          .collection('publicProfiles')
          .where('visible', isEqualTo: true)
          .where('hidden', isEqualTo: false)
          .where('weekKey', isEqualTo: endedKey)
          .orderBy('weeklySeconds', descending: true)
          .orderBy('weeklyEpisodes', descending: true)
          .limit(1)
          .get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
          in previousWeek.docs) {
        final PublicProfile? profile = PublicProfile.fromMap(doc.id, doc.data());
        if (profile != null) {
          consider(profile, profile.weeklySeconds, profile.weeklyEpisodes);
        }
      }
    } on Object {
      // Queries failed (offline): retry later.
      return;
    }

    final PublicProfile? winner = best;
    if (winner == null || bestSeconds <= 0) {
      await _prefs.setBool(doneKey, true);
      return;
    }
    try {
      await _firestore.collection('weeklyWinners').doc(endedKey).set(
        <String, Object?>{
          'uid': winner.uid,
          'username': winner.username,
          'displayName': winner.displayName,
          'avatar': winner.avatar,
          'weekKey': endedKey,
          'weeklySeconds': bestSeconds,
          'weeklyEpisodes': bestEpisodes,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
      await _prefs.setBool(doneKey, true);
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied' ||
          error.code == 'already-exists') {
        // Another admin wrote it first, or the rules refused the write.
        await _prefs.setBool(doneKey, true);
      }
    }
  }
}
