import 'dart:async';
import 'dart:convert';

import 'package:anilord/core/session/session_providers.dart';
import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:anilord/features/game/domain/game_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The catalog documents are missing or unreadable.
class GameCatalogMissing implements Exception {
  const GameCatalogMissing();
}

class GameInsufficientCoins implements Exception {
  const GameInsufficientCoins(this.missing);

  final int missing;
}

class GameAlreadyOwned implements Exception {
  const GameAlreadyOwned();
}

class GameAlreadyClaimed implements Exception {
  const GameAlreadyClaimed();
}

class GameWallet {
  const GameWallet({
    this.balance = 0,
    this.lifetimeEarned = 0,
    this.lifetimeSpent = 0,
    this.earnedToday = 0,
    this.dayStart,
    this.lastClaimId = '',
    this.lastOrderId = '',
  });

  final int balance;
  final int lifetimeEarned;
  final int lifetimeSpent;
  final int earnedToday;
  final DateTime? dayStart;
  final String lastClaimId;
  final String lastOrderId;

  static GameWallet fromMap(Map<String, dynamic>? raw) {
    if (raw == null) return const GameWallet();
    final Object? start = raw['dayStart'];
    return GameWallet(
      balance: (raw['balance'] as num?)?.toInt() ?? 0,
      lifetimeEarned: (raw['lifetimeEarned'] as num?)?.toInt() ?? 0,
      lifetimeSpent: (raw['lifetimeSpent'] as num?)?.toInt() ?? 0,
      earnedToday: (raw['earnedToday'] as num?)?.toInt() ?? 0,
      dayStart: start is Timestamp ? start.toDate().toUtc() : null,
      lastClaimId: raw['lastClaimId'] as String? ?? '',
      lastOrderId: raw['lastOrderId'] as String? ?? '',
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'balance': balance,
    'lifetimeEarned': lifetimeEarned,
    'lifetimeSpent': lifetimeSpent,
    'earnedToday': earnedToday,
    'dayStart': Timestamp.fromDate(
      dayStart ?? DateTime.utc(1970),
    ),
    'lastClaimId': lastClaimId,
    'lastOrderId': lastOrderId,
    'updatedAt': FieldValue.serverTimestamp(),
  };
}

/// What the account has equipped; mirrored to the public showcase.
class GameEquipped {
  const GameEquipped({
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

  final String avatarFrame;
  final String title;
  final String nameColor;
  final String cover;
  final String profileBackground;
  final String entryEffect;
  final String leaderboardFrame;
  final String commentSticker;
  final String pinnedBadge;

  static GameEquipped fromMap(Map<String, dynamic>? raw) {
    String read(String key) => raw?[key] as String? ?? '';
    return GameEquipped(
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

  String valueFor(GameProfileField field) => switch (field) {
    GameProfileField.avatarFrame => avatarFrame,
    GameProfileField.title => title,
    GameProfileField.nameColor => nameColor,
    GameProfileField.cover => cover,
    GameProfileField.profileBackground => profileBackground,
    GameProfileField.entryEffect => entryEffect,
    GameProfileField.leaderboardFrame => leaderboardFrame,
    GameProfileField.commentSticker => commentSticker,
    GameProfileField.pinnedBadge => pinnedBadge,
  };

  GameEquipped copyField(GameProfileField field, String value) {
    return GameEquipped(
      avatarFrame: field == GameProfileField.avatarFrame ? value : avatarFrame,
      title: field == GameProfileField.title ? value : title,
      nameColor: field == GameProfileField.nameColor ? value : nameColor,
      cover: field == GameProfileField.cover ? value : cover,
      profileBackground: field == GameProfileField.profileBackground
          ? value
          : profileBackground,
      entryEffect: field == GameProfileField.entryEffect ? value : entryEffect,
      leaderboardFrame: field == GameProfileField.leaderboardFrame
          ? value
          : leaderboardFrame,
      commentSticker: field == GameProfileField.commentSticker
          ? value
          : commentSticker,
      pinnedBadge: field == GameProfileField.pinnedBadge ? value : pinnedBadge,
    );
  }

  Map<String, Object?> toMap({bool withBadges = false, List<String>? badges}) =>
      <String, Object?>{
        'avatarFrame': avatarFrame,
        'title': title,
        'nameColor': nameColor,
        'cover': cover,
        'profileBackground': profileBackground,
        'entryEffect': entryEffect,
        'leaderboardFrame': leaderboardFrame,
        'commentSticker': commentSticker,
        'pinnedBadge': pinnedBadge,
        if (withBadges) 'badges': badges ?? const <String>[],
        'updatedAt': FieldValue.serverTimestamp(),
      };

  bool get hasAny =>
      avatarFrame.isNotEmpty || title.isNotEmpty || nameColor.isNotEmpty ||
      cover.isNotEmpty || profileBackground.isNotEmpty ||
      entryEffect.isNotEmpty || leaderboardFrame.isNotEmpty ||
      commentSticker.isNotEmpty || pinnedBadge.isNotEmpty;

  GameProfileField? fieldForItem(ShopItemDef item) => switch (item.kind) {
    ShopKind.frame => GameProfileField.avatarFrame,
    ShopKind.title => GameProfileField.title,
    ShopKind.nameColor => GameProfileField.nameColor,
    ShopKind.cover => GameProfileField.cover,
    ShopKind.profileBackground => GameProfileField.profileBackground,
    ShopKind.entryEffect => GameProfileField.entryEffect,
    ShopKind.leaderboardFrame => GameProfileField.leaderboardFrame,
    ShopKind.commentSticker => GameProfileField.commentSticker,
    ShopKind.utility => null,
  };
}

/// The equipped field an item belongs to. Utilities have no visible slot.
enum GameProfileField {
  avatarFrame,
  title,
  nameColor,
  cover,
  profileBackground,
  entryEffect,
  leaderboardFrame,
  commentSticker,
  pinnedBadge,
}

GameProfileField? slotForKind(ShopKind kind) => switch (kind) {
  ShopKind.frame => GameProfileField.avatarFrame,
  ShopKind.title => GameProfileField.title,
  ShopKind.nameColor => GameProfileField.nameColor,
  ShopKind.cover => GameProfileField.cover,
  ShopKind.profileBackground => GameProfileField.profileBackground,
  ShopKind.entryEffect => GameProfileField.entryEffect,
  ShopKind.leaderboardFrame => GameProfileField.leaderboardFrame,
  ShopKind.commentSticker => GameProfileField.commentSticker,
  ShopKind.utility => null,
};

/// The catalog as uploaded to `gameCatalog/{tasks,shop,config}`.
class GameCatalogData {
  const GameCatalogData({
    required this.rewards,
    required this.periods,
    required this.dailyBonusReward,
    required this.prices,
    required this.kinds,
    required this.offers,
    required this.offersUntil,
    required this.badges,
    required this.maxDailyEarn,
  });

  final Map<String, int> rewards;
  final Map<String, String> periods;
  final int dailyBonusReward;
  final Map<String, int> prices;
  final Map<String, String> kinds;
  final Map<String, int> offers;
  final DateTime? offersUntil;
  final Set<String> badges;
  final int maxDailyEarn;

  bool get offerActive =>
      offers.isNotEmpty &&
      offersUntil != null &&
      DateTime.now().toUtc().isBefore(offersUntil!);

  int priceFor(ShopItemDef item) =>
      offerActive && offers.containsKey(item.id) ? offers[item.id]! : item.price;

  bool isOffer(ShopItemDef item) => offerActive && offers.containsKey(item.id);

  static Map<String, int> _intMap(Object? raw) => <String, int>{
    if (raw is Map)
      for (final MapEntry<Object?, Object?> e in raw.entries)
        if (e.key is String && e.value is num) e.key! as String: (e.value! as num).toInt(),
  };

  static Map<String, String> _stringMap(Object? raw) => <String, String>{
    if (raw is Map)
      for (final MapEntry<Object?, Object?> e in raw.entries)
        if (e.key is String && e.value is String) e.key! as String: e.value! as String,
  };
}

/// Firestore operations for tasks, wallet, badges and the shop.
///
/// Every write that changes the balance goes through a single batch with a
/// claim or an order document; firestore.rules re-checks the catalog amount,
/// the daily cap, uniqueness and the non-negative balance.
class GameService {
  GameService({
    FirebaseFirestore? firestore,
    DateTime Function()? clock,
  }) : _provided = firestore,
       _clock = clock ?? DateTime.now;

  /// Null means "use the ready backend when a method runs", so building the
  /// service never touches Firebase.
  final FirebaseFirestore? _provided;
  FirebaseFirestore get _firestore => _provided ?? Backend.firestore;
  final DateTime Function() _clock;

  DocumentReference<Map<String, dynamic>> walletRef(String uid) =>
      _firestore.doc('users/$uid/wallet/coins');
  DocumentReference<Map<String, dynamic>> statsRef(String uid) =>
      _firestore.doc('users/$uid/gameStats/main');
  DocumentReference<Map<String, dynamic>> profileRef(String uid) =>
      _firestore.doc('users/$uid/gameProfile/main');

  String logId(String prefix, String value) {
    final String hash = sha1.convert(utf8.encode(value)).toString();
    return '${prefix}_${hash.substring(0, 32)}';
  }

  Future<GameCatalogData> fetchCatalog() async {
    try {
      final List<DocumentSnapshot<Map<String, dynamic>>> docs =
          await Future.wait(<Future<DocumentSnapshot<Map<String, dynamic>>>>[
            _firestore.doc('gameCatalog/tasks').get(),
            _firestore.doc('gameCatalog/shop').get(),
            _firestore.doc('gameCatalog/config').get(),
          ]);
      final Map<String, dynamic>? tasks = docs[0].data();
      final Map<String, dynamic>? shop = docs[1].data();
      final Map<String, dynamic>? config = docs[2].data();
      if (tasks == null || shop == null || config == null) {
        throw const GameCatalogMissing();
      }
      final Object? until = shop['offersUntil'];
      final Object? badgesRaw = config['badges'];
      return GameCatalogData(
        rewards: GameCatalogData._intMap(tasks['rewards']),
        periods: GameCatalogData._stringMap(tasks['periods']),
        dailyBonusReward: (tasks['dailyBonusReward'] as num?)?.toInt() ?? 0,
        prices: GameCatalogData._intMap(shop['prices']),
        kinds: GameCatalogData._stringMap(shop['kinds']),
        offers: GameCatalogData._intMap(shop['offers']),
        offersUntil: until is Timestamp ? until.toDate().toUtc() : null,
        badges: <String>{
          if (badgesRaw is Map)
            for (final MapEntry<Object?, Object?> e in badgesRaw.entries)
              if (e.value == true && e.key is String) e.key! as String,
        },
        maxDailyEarn: (config['maxDailyEarn'] as num?)?.toInt() ?? 3000,
      );
    } on GameCatalogMissing {
      rethrow;
    } on Object {
      throw const GameCatalogMissing();
    }
  }

  final Set<String> _ensuredUids = <String>{};
  final Map<String, Future<void>> _ensuring = <String, Future<void>>{};

  /// Counts how many times the base documents were actually read. A claim
  /// after the first one in the same session adds no base reads.
  @visibleForTesting
  int debugBaseChecks = 0;

  Future<void> ensureBase(String uid) {
    if (_ensuredUids.contains(uid)) return Future<void>.value();
    final Future<void>? pending = _ensuring[uid];
    if (pending != null) return pending;
    final Future<void> future = _ensureBaseOnce(uid).whenComplete(() {
      _ensuring.remove(uid);
    });
    _ensuring[uid] = future;
    return future;
  }

  Future<void> _ensureBaseOnce(String uid) async {
    debugBaseChecks++;
    final List<DocumentSnapshot<Map<String, dynamic>>> snapshots =
        await Future.wait<DocumentSnapshot<Map<String, dynamic>>>(
          <Future<DocumentSnapshot<Map<String, dynamic>>>>[
            walletRef(uid).get(),
            statsRef(uid).get(),
          ],
        );
    final List<Future<void>> writes = <Future<void>>[];
    if (!snapshots[0].exists) {
      writes.add(
        walletRef(uid).set(<String, Object?>{
          'balance': 0,
          'lifetimeEarned': 0,
          'lifetimeSpent': 0,
          'earnedToday': 0,
          'dayStart': Timestamp.fromDate(DateTime.utc(1970)),
          'lastClaimId': '',
          'lastOrderId': '',
          'updatedAt': FieldValue.serverTimestamp(),
        }),
      );
    }
    if (!snapshots[1].exists) {
      writes.add(
        statsRef(uid).set(const GameStats().toMap(FieldValue.serverTimestamp())),
      );
    }
    if (writes.isNotEmpty) await Future.wait<void>(writes);
    _ensuredUids.add(uid);
  }

  Future<void> recordLogin(String uid) async {
    final DateTime now = _clock();
    final GameStats stats = await _readStats(uid);
    if ((stats.days[dayKeyOf(now)]?.logins ?? 0) > 0) return;
    final _StatsEdit edit = _StatsEdit(stats);
    edit.login(now);
    await statsRef(uid).set(edit.stats.toMap(FieldValue.serverTimestamp()));
  }

  Future<GameStats> _readStats(String uid) async {
    final DocumentSnapshot<Map<String, dynamic>> snap = await statsRef(uid).get();
    return GameStats.fromMap(snap.data());
  }

  Future<bool> _recordLog({
    required String uid,
    required String logId,
    required String kind,
    required void Function(_StatsEdit edit) apply,
  }) async {
    final DateTime now = _clock();
    return _firestore.runTransaction<bool>((Transaction tx) async {
      final DocumentReference<Map<String, dynamic>> logRef =
          _firestore.doc('users/$uid/gameLogs/$logId');
      final DocumentSnapshot<Map<String, dynamic>> logSnap = await tx.get(logRef);
      if (logSnap.exists) return false;
      final DocumentSnapshot<Map<String, dynamic>> statsSnap = await tx.get(
        statsRef(uid),
      );
      final GameStats stats = GameStats.fromMap(statsSnap.data());
      final _StatsEdit edit = _StatsEdit(stats);
      apply(edit);
      tx.set(logRef, <String, Object?>{
        'kind': kind,
        'dayKey': dayKeyOf(now),
        'at': FieldValue.serverTimestamp(),
      });
      tx.set(statsRef(uid), edit.stats.toMap(FieldValue.serverTimestamp()));
      return true;
    });
  }

  Future<bool> recordEpisode({
    required String uid,
    required String episodeKey,
    required String animeKey,
    required int seconds,
    required List<String> genres,
    required bool dubbed,
    required bool cartoon,
    required bool night,
    required bool completedWork,
  }) {
    final DateTime now = _clock();
    return _recordLog(
      uid: uid,
      logId: logId('ep', '$animeKey|$episodeKey'),
      kind: 'episode',
      apply: (_StatsEdit edit) => edit.episode(
        now: now,
        seconds: seconds,
        genres: genres,
        dubbed: dubbed,
        cartoon: cartoon,
        night: night,
        completedWork: completedWork,
      ),
    );
  }

  Future<bool> recordMovie({
    required String uid,
    required String movieKey,
    required int seconds,
  }) {
    final DateTime now = _clock();
    return _recordLog(
      uid: uid,
      logId: logId('movie', movieKey),
      kind: 'movie',
      apply: (_StatsEdit edit) => edit.movie(now: now, seconds: seconds),
    );
  }

  Future<bool> recordLibraryAdd({
    required String uid,
    required String animeKey,
  }) {
    final DateTime now = _clock();
    return _recordLog(
      uid: uid,
      logId: logId('lib', animeKey),
      kind: 'library',
      apply: (_StatsEdit edit) => edit.libraryAdd(now),
    );
  }

  Future<void> recordVote(String uid, String postId, int optionIndex) async {
    final DateTime now = _clock();
    await _recordLog(
      uid: uid,
      logId: logId('vote', '$postId|$optionIndex|${weekKeyOf(now)}'),
      kind: 'vote',
      apply: (_StatsEdit edit) => edit.vote(now),
    );
  }

  Future<void> recordComment(String uid, String postId, String commentId) async {
    final DateTime now = _clock();
    await _recordLog(
      uid: uid,
      logId: logId('comment', '$postId|$commentId'),
      kind: 'comment',
      apply: (_StatsEdit edit) => edit.comment(now),
    );
  }

  Future<void> recordSeason(String uid, String animeKey) async {
    final DateTime now = _clock();
    await _recordLog(
      uid: uid,
      logId: logId('season', animeKey),
      kind: 'season',
      apply: (_StatsEdit edit) => edit.season(now),
    );
  }

  Future<void> recordBestRank(String uid, int rank) async {
    if (rank <= 0) return;
    final DocumentSnapshot<Map<String, dynamic>> snap = await statsRef(uid).get();
    final GameStats stats = GameStats.fromMap(snap.data());
    if (stats.bestRank > 0 && stats.bestRank <= rank) return;
    await statsRef(uid).set(
      _StatsEdit(stats).withBestRank(rank).toMap(FieldValue.serverTimestamp()),
    );
  }

  /// Claims one task reward in one batch: the unique claim document plus the
  /// wallet update, and the weekly counter when the task is weekly.
  Future<void> claimTask({
    required String uid,
    required String taskId,
    required String periodKey,
    required int amount,
    required String section,
  }) async {
    final DateTime now = _clock();
    await ensureBase(uid);
    final String claimId = '${taskId}_$periodKey';
    final DocumentReference<Map<String, dynamic>> claimRef = _firestore.doc(
      'users/$uid/gameClaims/$claimId',
    );
    final DateTime dayStart = startOfDayUtc(now);
    await _firestore.runTransaction<void>((Transaction tx) async {
      // Reads are issued together and the stats document is only read for a
      // weekly task, so one claim costs fewer round trips.
      final Future<DocumentSnapshot<Map<String, dynamic>>> existingFuture =
          tx.get(claimRef);
      final Future<DocumentSnapshot<Map<String, dynamic>>> walletFuture =
          tx.get(walletRef(uid));
      final Future<DocumentSnapshot<Map<String, dynamic>>>? statsFuture =
          section == 'weekly' ? tx.get(statsRef(uid)) : null;
      final DocumentSnapshot<Map<String, dynamic>> existing =
          await existingFuture;
      if (existing.exists) throw const GameAlreadyClaimed();
      final DocumentSnapshot<Map<String, dynamic>> walletSnap =
          await walletFuture;
      final GameWallet wallet = GameWallet.fromMap(walletSnap.data());
      final bool sameDay =
          wallet.dayStart != null && wallet.dayStart!.isAtSameMomentAs(dayStart);
      final int earnedToday = sameDay ? wallet.earnedToday + amount : amount;
      tx.set(claimRef, <String, Object?>{
        'taskId': taskId,
        'periodKey': periodKey,
        'amount': amount,
        'dayKey': dayKeyOf(now),
        'dayStart': Timestamp.fromDate(dayStart),
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(walletRef(uid), <String, Object?>{
        'balance': wallet.balance + amount,
        'lifetimeEarned': wallet.lifetimeEarned + amount,
        'lifetimeSpent': wallet.lifetimeSpent,
        'earnedToday': earnedToday,
        'dayStart': Timestamp.fromDate(dayStart),
        'lastClaimId': claimId,
        'lastOrderId': wallet.lastOrderId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (statsFuture != null) {
        final DocumentSnapshot<Map<String, dynamic>> statsSnap =
            await statsFuture;
        final _StatsEdit edit = _StatsEdit(GameStats.fromMap(statsSnap.data()));
        edit.weeklyClaim();
        tx.set(statsRef(uid), edit.stats.toMap(FieldValue.serverTimestamp()));
      }
    });
  }

  Future<void> claimBadge(String uid, String badgeId) async {
    await ensureBase(uid);
    final DocumentReference<Map<String, dynamic>> badgeRef = _firestore.doc(
      'users/$uid/gameBadges/$badgeId',
    );
    await _firestore.runTransaction<void>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> existing = await tx.get(badgeRef);
      if (existing.exists) throw const GameAlreadyClaimed();
      final DocumentSnapshot<Map<String, dynamic>> statsSnap = await tx.get(
        statsRef(uid),
      );
      final _StatsEdit edit = _StatsEdit(GameStats.fromMap(statsSnap.data()));
      edit.badge();
      tx.set(badgeRef, <String, Object?>{
        'badgeId': badgeId,
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(statsRef(uid), edit.stats.toMap(FieldValue.serverTimestamp()));
    });
  }

  Future<void> purchaseItem({
    required String uid,
    required ShopItemDef item,
    required int price,
  }) async {
    await ensureBase(uid);
    final CollectionReference<Map<String, dynamic>> orders = _firestore.collection(
      'users/$uid/gameOrders',
    );
    final DocumentReference<Map<String, dynamic>> orderRef = orders.doc();
    final DocumentReference<Map<String, dynamic>> ownedRef = _firestore.doc(
      'users/$uid/ownedItems/${item.id}',
    );
    await _firestore.runTransaction<void>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> ownedSnap = await tx.get(ownedRef);
      if (ownedSnap.exists) throw const GameAlreadyOwned();
      final DocumentSnapshot<Map<String, dynamic>> walletSnap = await tx.get(
        walletRef(uid),
      );
      final DocumentSnapshot<Map<String, dynamic>> statsSnap = await tx.get(
        statsRef(uid),
      );
      final GameWallet wallet = GameWallet.fromMap(walletSnap.data());
      if (wallet.balance < price) {
        throw GameInsufficientCoins(price - wallet.balance);
      }
      tx.set(orderRef, <String, Object?>{
        'itemId': item.id,
        'price': price,
        'kind': item.kind.name,
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(ownedRef, <String, Object?>{
        'itemId': item.id,
        'price': price,
        'orderId': orderRef.id,
        'acquiredAt': FieldValue.serverTimestamp(),
      });
      tx.set(walletRef(uid), <String, Object?>{
        'balance': wallet.balance - price,
        'lifetimeEarned': wallet.lifetimeEarned,
        'lifetimeSpent': wallet.lifetimeSpent + price,
        'earnedToday': wallet.earnedToday,
        'dayStart': Timestamp.fromDate(wallet.dayStart ?? DateTime.utc(1970)),
        'lastClaimId': wallet.lastClaimId,
        'lastOrderId': orderRef.id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final _StatsEdit edit = _StatsEdit(GameStats.fromMap(statsSnap.data()));
      edit.purchase();
      tx.set(statsRef(uid), edit.stats.toMap(FieldValue.serverTimestamp()));
    });
  }

  /// Equips or clears one cosmetic slot and mirrors the result to the public
  /// showcase document in the same batch.
  Future<void> equip({
    required String uid,
    required GameProfileField field,
    required String value,
  }) async {
    final DocumentReference<Map<String, dynamic>> showcaseRef = _firestore.doc(
      'gameShowcase/$uid',
    );
    final QuerySnapshot<Map<String, dynamic>> badges = await _firestore
        .collection('users/$uid/gameBadges')
        .get();
    final List<String> badgeIds = <String>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in badges.docs)
        doc.id,
    ];
    late GameEquipped next;
    await _firestore.runTransaction<void>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(
        profileRef(uid),
      );
      final GameEquipped current = GameEquipped.fromMap(snap.data());
      next = current.copyField(field, value);
      tx.set(profileRef(uid), next.toMap());
      tx.set(
        showcaseRef,
        next.toMap(withBadges: true, badges: badgeIds),
      );
    });
    await _mirrorEquipped(uid, next);
  }

  /// Copies the equipped items onto the public profile, best effort, so the
  /// public page and leaderboard show them at once. A failure here never
  /// breaks the equip itself; the next profile sync writes them again.
  Future<void> _mirrorEquipped(String uid, GameEquipped next) async {
    try {
      final DocumentReference<Map<String, dynamic>> pubRef = _firestore.doc(
        'publicProfiles/$uid',
      );
      final DocumentSnapshot<Map<String, dynamic>> pubSnap = await pubRef.get();
      if (!pubSnap.exists) return;
      final Map<String, Object?> data = <String, Object?>{
        ...?pubSnap.data(),
        'avatarFrame': next.avatarFrame,
        'title': next.title,
        'nameColor': next.nameColor,
        'cover': next.cover,
        'profileBackground': next.profileBackground,
        'entryEffect': next.entryEffect,
        'leaderboardFrame': next.leaderboardFrame,
        'commentSticker': next.commentSticker,
        'pinnedBadge': next.pinnedBadge,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await pubRef.set(data);
    } on Object {
      // The public profile sync later carries the same fields.
    }
  }

  Stream<GameWallet> watchWallet(String uid) => walletRef(uid)
      .snapshots()
      .map((DocumentSnapshot<Map<String, dynamic>> s) => GameWallet.fromMap(s.data()));

  Stream<GameStats> watchStats(String uid) => statsRef(uid)
      .snapshots()
      .map((DocumentSnapshot<Map<String, dynamic>> s) => GameStats.fromMap(s.data()));

  Stream<Set<String>> watchOwned(String uid) =>
      _firestore.collection('users/$uid/ownedItems').snapshots().map(
        (QuerySnapshot<Map<String, dynamic>> s) =>
            s.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> d) => d.id).toSet(),
      );

  Stream<Set<String>> watchBadges(String uid) =>
      _firestore.collection('users/$uid/gameBadges').snapshots().map(
        (QuerySnapshot<Map<String, dynamic>> s) =>
            s.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> d) => d.id).toSet(),
      );

  Stream<GameEquipped> watchEquipped(String uid) => profileRef(uid)
      .snapshots()
      .map((DocumentSnapshot<Map<String, dynamic>> s) => GameEquipped.fromMap(s.data()));

  /// Claims in the current day, week, month, year or the once bucket.
  Stream<Set<String>> watchActiveClaims(String uid, DateTime now) {
    final List<String> keys = <String>[
      periodKeyFor(TaskSection.daily, now),
      periodKeyFor(TaskSection.weekly, now),
      periodKeyFor(TaskSection.monthly, now),
      periodKeyFor(TaskSection.yearly, now),
      'once',
    ];
    return _firestore
        .collection('users/$uid/gameClaims')
        .where('periodKey', whereIn: keys)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> s) =>
              s.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> d) => d.id).toSet(),
        );
  }

  /// Account facts needed by the one-time tasks.
  Stream<GameFlags> watchFlags(String uid, String? avatarUrl) async* {
    await for (final DocumentSnapshot<Map<String, dynamic>> profile
        in _firestore.doc('publicProfiles/$uid').snapshots()) {
      Map<String, dynamic>? cover;
      try {
        cover = (await _firestore.doc('publicProfiles/$uid/cover/main').get()).data();
      } on Object {
        cover = null;
      }
      yield GameFlags(
        hasAvatar: avatarUrl != null && avatarUrl.isNotEmpty,
        hasBio: ((profile.data()?['bio'] as String?) ?? '').isNotEmpty,
        hasCover: ((cover?['coverUrl'] as String?) ?? '').isNotEmpty,
      );
    }
  }

  /// Newest first ledger for the coin history sheet.
  Future<List<GameLedgerEntry>> fetchLedger(String uid) async {
    final List<GameLedgerEntry> entries = <GameLedgerEntry>[];
    final QuerySnapshot<Map<String, dynamic>> claims = await _firestore
        .collection('users/$uid/gameClaims')
        .orderBy('createdAt', descending: true)
        .limit(60)
        .get();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in claims.docs) {
      final Map<String, dynamic> data = doc.data();
      final Object? at = data['createdAt'];
      entries.add(
        GameLedgerEntry(
          label: data['taskId'] as String? ?? '',
          amount: (data['amount'] as num?)?.toInt() ?? 0,
          at: at is Timestamp ? at.toDate() : null,
          isEarn: true,
        ),
      );
    }
    final QuerySnapshot<Map<String, dynamic>> orders = await _firestore
        .collection('users/$uid/gameOrders')
        .orderBy('createdAt', descending: true)
        .limit(60)
        .get();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in orders.docs) {
      final Map<String, dynamic> data = doc.data();
      final Object? at = data['createdAt'];
      entries.add(
        GameLedgerEntry(
          label: data['itemId'] as String? ?? '',
          amount: (data['price'] as num?)?.toInt() ?? 0,
          at: at is Timestamp ? at.toDate() : null,
          isEarn: false,
        ),
      );
    }
    entries.sort((GameLedgerEntry a, GameLedgerEntry b) {
      final DateTime ad = a.at ?? DateTime.fromMillisecondsSinceEpoch(0);
      final DateTime bd = b.at ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bd.compareTo(ad);
    });
    return entries;
  }
}

class GameLedgerEntry {
  const GameLedgerEntry({
    required this.label,
    required this.amount,
    required this.at,
    required this.isEarn,
  });

  final String label;
  final int amount;
  final DateTime? at;
  final bool isEarn;
}

/// Small mutable helper that applies one event to a [GameStats] snapshot.
class _StatsEdit {
  _StatsEdit(this.stats);

  GameStats stats;

  GameStats _withPeriods(DateTime now, _Delta d) {
    Map<String, PeriodCounters> add(Map<String, PeriodCounters> map, String key) {
      return <String, PeriodCounters>{
        ...map,
        key: _bumped(map[key] ?? const PeriodCounters(), d),
      };
    }

    stats = GameStats(
      totalSeconds: stats.totalSeconds + d.seconds,
      totalEpisodes: stats.totalEpisodes + d.episodes,
      totalMovies: stats.totalMovies + d.movies,
      nightEpisodes: stats.nightEpisodes + d.night,
      totalSeasons: stats.totalSeasons + d.seasons,
      totalCompleted: stats.totalCompleted + d.completed,
      libraryCount: stats.libraryCount + d.library,
      totalComments: stats.totalComments + d.comments,
      totalVotes: stats.totalVotes + d.votes,
      purchases: stats.purchases,
      badges: stats.badges,
      weeklyClaims: stats.weeklyClaims,
      bestRank: stats.bestRank,
      genres: <String>{...stats.genres, ...d.genres},
      days: add(stats.days, dayKeyOf(now)),
      weeks: add(stats.weeks, weekKeyOf(now)),
      months: add(stats.months, monthKeyOf(now)),
      years: add(stats.years, yearKeyOf(now)),
    );
    return stats;
  }

  static PeriodCounters _bumped(PeriodCounters c, _Delta d) => PeriodCounters(
    logins: c.logins + d.logins,
    episodes: c.episodes + d.episodes,
    animeEpisodes: c.animeEpisodes + d.anime,
    dubbedEpisodes: c.dubbedEpisodes + d.dubbed,
    cartoonEpisodes: c.cartoonEpisodes + d.cartoon,
    nightEpisodes: c.nightEpisodes + d.night,
    seconds: c.seconds + d.seconds,
    movies: c.movies + d.movies,
    libraryAdds: c.libraryAdds + d.library,
    votes: c.votes + d.votes,
    comments: c.comments + d.comments,
    seasons: c.seasons + d.seasons,
    completedWorks: c.completedWorks + d.completed,
    genres: <String>{...c.genres, ...d.genres},
  );

  GameStats _simple(GameStats Function(GameStats s) change) {
    stats = change(stats);
    return stats;
  }

  GameStats login(DateTime now) => _withPeriods(now, const _Delta(logins: 1));

  GameStats episode({
    required DateTime now,
    required int seconds,
    required List<String> genres,
    required bool dubbed,
    required bool cartoon,
    required bool night,
    required bool completedWork,
  }) {
    final bool anime = !dubbed && !cartoon;
    return _withPeriods(
      now,
      _Delta(
        episodes: 1,
        anime: anime ? 1 : 0,
        dubbed: dubbed ? 1 : 0,
        cartoon: cartoon ? 1 : 0,
        night: night ? 1 : 0,
        seconds: seconds,
        completed: completedWork ? 1 : 0,
        genres: genres,
      ),
    );
  }

  GameStats movie({required DateTime now, required int seconds}) =>
      _withPeriods(now, _Delta(movies: 1, seconds: seconds));

  GameStats libraryAdd(DateTime now) =>
      _withPeriods(now, const _Delta(library: 1));

  GameStats vote(DateTime now) => _withPeriods(now, const _Delta(votes: 1));

  GameStats comment(DateTime now) =>
      _withPeriods(now, const _Delta(comments: 1));

  GameStats season(DateTime now) =>
      _withPeriods(now, const _Delta(seasons: 1));

  GameStats weeklyClaim() => _simple(
    (GameStats s) => GameStats(
      totalSeconds: s.totalSeconds,
      totalEpisodes: s.totalEpisodes,
      totalMovies: s.totalMovies,
      nightEpisodes: s.nightEpisodes,
      totalSeasons: s.totalSeasons,
      totalCompleted: s.totalCompleted,
      libraryCount: s.libraryCount,
      totalComments: s.totalComments,
      totalVotes: s.totalVotes,
      purchases: s.purchases,
      badges: s.badges,
      weeklyClaims: s.weeklyClaims + 1,
      bestRank: s.bestRank,
      genres: s.genres,
      days: s.days,
      weeks: s.weeks,
      months: s.months,
      years: s.years,
    ),
  );

  GameStats badge() => _simple(
    (GameStats s) => GameStats(
      totalSeconds: s.totalSeconds,
      totalEpisodes: s.totalEpisodes,
      totalMovies: s.totalMovies,
      nightEpisodes: s.nightEpisodes,
      totalSeasons: s.totalSeasons,
      totalCompleted: s.totalCompleted,
      libraryCount: s.libraryCount,
      totalComments: s.totalComments,
      totalVotes: s.totalVotes,
      purchases: s.purchases,
      badges: s.badges + 1,
      weeklyClaims: s.weeklyClaims,
      bestRank: s.bestRank,
      genres: s.genres,
      days: s.days,
      weeks: s.weeks,
      months: s.months,
      years: s.years,
    ),
  );

  GameStats purchase() => _simple(
    (GameStats s) => GameStats(
      totalSeconds: s.totalSeconds,
      totalEpisodes: s.totalEpisodes,
      totalMovies: s.totalMovies,
      nightEpisodes: s.nightEpisodes,
      totalSeasons: s.totalSeasons,
      totalCompleted: s.totalCompleted,
      libraryCount: s.libraryCount,
      totalComments: s.totalComments,
      totalVotes: s.totalVotes,
      purchases: s.purchases + 1,
      badges: s.badges,
      weeklyClaims: s.weeklyClaims,
      bestRank: s.bestRank,
      genres: s.genres,
      days: s.days,
      weeks: s.weeks,
      months: s.months,
      years: s.years,
    ),
  );

  GameStats withBestRank(int rank) => _simple(
    (GameStats s) => GameStats(
      totalSeconds: s.totalSeconds,
      totalEpisodes: s.totalEpisodes,
      totalMovies: s.totalMovies,
      nightEpisodes: s.nightEpisodes,
      totalSeasons: s.totalSeasons,
      totalCompleted: s.totalCompleted,
      libraryCount: s.libraryCount,
      totalComments: s.totalComments,
      totalVotes: s.totalVotes,
      purchases: s.purchases,
      badges: s.badges,
      weeklyClaims: s.weeklyClaims,
      bestRank: rank,
      genres: s.genres,
      days: s.days,
      weeks: s.weeks,
      months: s.months,
      years: s.years,
    ),
  );
}

class _Delta {
  const _Delta({
    this.logins = 0,
    this.episodes = 0,
    this.anime = 0,
    this.dubbed = 0,
    this.cartoon = 0,
    this.night = 0,
    this.seconds = 0,
    this.movies = 0,
    this.library = 0,
    this.votes = 0,
    this.comments = 0,
    this.seasons = 0,
    this.completed = 0,
    this.genres = const <String>[],
  });

  final int logins;
  final int episodes;
  final int anime;
  final int dubbed;
  final int cartoon;
  final int night;
  final int seconds;
  final int movies;
  final int library;
  final int votes;
  final int comments;
  final int seasons;
  final int completed;
  final List<String> genres;
}

/// Riverpod wiring for the game feature.
final gameServiceProvider = Provider<GameService>((Ref ref) {
  ref.watch(sessionScopeProvider);
  backendReadyOf(ref);
  return GameService(firestore: Backend.firestoreOrNull);
});

Duration? _noRetry(int retryCount, Object error) => null;

AppUser? _realAccount(Ref ref) {
  // Without Firebase no game stream is opened; the readiness watch rebuilds
  // every provider as soon as the backend starts.
  if (!backendReadyOf(ref)) return null;
  final AppUser? user = ref.watch(authControllerProvider).asData?.value;
  if (user == null || user.isGuest) return null;
  return user;
}

const String kGameCatalogCacheKey = 'game.catalog.cache.v1';

Map<String, Object?> _catalogToCache(GameCatalogData data) => <String, Object?>{
  'rewards': data.rewards,
  'periods': data.periods,
  'dailyBonusReward': data.dailyBonusReward,
  'prices': data.prices,
  'kinds': data.kinds,
  'offers': data.offers,
  'offersUntil': data.offersUntil?.millisecondsSinceEpoch,
  'badges': data.badges.toList(),
  'maxDailyEarn': data.maxDailyEarn,
};

GameCatalogData? _catalogFromCache(Object? raw) {
  if (raw is! Map) return null;
  try {
    final Object? until = raw['offersUntil'];
    return GameCatalogData(
      rewards: GameCatalogData._intMap(raw['rewards']),
      periods: GameCatalogData._stringMap(raw['periods']),
      dailyBonusReward: (raw['dailyBonusReward'] as num?)?.toInt() ?? 0,
      prices: GameCatalogData._intMap(raw['prices']),
      kinds: GameCatalogData._stringMap(raw['kinds']),
      offers: GameCatalogData._intMap(raw['offers']),
      offersUntil: until is num
          ? DateTime.fromMillisecondsSinceEpoch(until.toInt(), isUtc: true)
          : null,
      badges: <String>{
        if (raw['badges'] is List)
          for (final Object? b in raw['badges']! as List)
            if (b is String) b,
      },
      maxDailyEarn: (raw['maxDailyEarn'] as num?)?.toInt() ?? 3000,
    );
  } catch (_) {
    return null;
  }
}

/// The catalog is cached locally so the shop keeps working offline and an
/// expired weekly offer never disables the normal prices.
final gameCatalogProvider = FutureProvider<GameCatalogData>((Ref ref) async {
  SharedPreferences? prefs;
  GameCatalogData? cached;
  try {
    final SharedPreferences loaded = ref.read(sharedPreferencesProvider);
    prefs = loaded;
    final String? stored = loaded.getString(kGameCatalogCacheKey);
    if (stored != null && stored.isNotEmpty) {
      cached = _catalogFromCache(jsonDecode(stored));
    }
  } catch (_) {
    prefs = null;
    cached = null;
  }
  if (!backendReadyOf(ref)) {
    final GameCatalogData? offline = cached;
    if (offline != null) return offline;
    throw const GameCatalogMissing();
  }
  try {
    final GameCatalogData fresh = await ref
        .watch(gameServiceProvider)
        .fetchCatalog();
    try {
      await prefs?.setString(
        kGameCatalogCacheKey,
        jsonEncode(_catalogToCache(fresh)),
      );
    } catch (_) {
      // A missing cache must not break the live catalog.
    }
    return fresh;
  } on Object {
    final GameCatalogData? offline = cached;
    if (offline != null) return offline;
    rethrow;
  }
}, retry: _noRetry);

final gameWalletProvider = StreamProvider<GameWallet>((Ref ref) {
  final AppUser? user = _realAccount(ref);
  if (user == null) return Stream<GameWallet>.value(const GameWallet());
  return ref.watch(gameServiceProvider).watchWallet(user.id);
});

final gameStatsProvider = StreamProvider<GameStats>((Ref ref) {
  final AppUser? user = _realAccount(ref);
  if (user == null) return Stream<GameStats>.value(const GameStats());
  return ref.watch(gameServiceProvider).watchStats(user.id);
});

final gameOwnedProvider = StreamProvider<Set<String>>((Ref ref) {
  final AppUser? user = _realAccount(ref);
  if (user == null) return Stream<Set<String>>.value(const <String>{});
  return ref.watch(gameServiceProvider).watchOwned(user.id);
});

final gameBadgesProvider = StreamProvider<Set<String>>((Ref ref) {
  final AppUser? user = _realAccount(ref);
  if (user == null) return Stream<Set<String>>.value(const <String>{});
  return ref.watch(gameServiceProvider).watchBadges(user.id);
});

final gameEquippedProvider = StreamProvider<GameEquipped>((Ref ref) {
  final AppUser? user = _realAccount(ref);
  if (user == null) return Stream<GameEquipped>.value(const GameEquipped());
  return ref.watch(gameServiceProvider).watchEquipped(user.id);
});

final gameClaimsProvider = StreamProvider<Set<String>>((Ref ref) {
  final AppUser? user = _realAccount(ref);
  if (user == null) return Stream<Set<String>>.value(const <String>{});
  return ref
      .watch(gameServiceProvider)
      .watchActiveClaims(user.id, DateTime.now());
});

final gameFlagsProvider = StreamProvider<GameFlags>((Ref ref) {
  final AppUser? user = _realAccount(ref);
  if (user == null) return Stream<GameFlags>.value(const GameFlags());
  return ref.watch(gameServiceProvider).watchFlags(user.id, user.avatarUrl);
});

final gameLedgerProvider = FutureProvider<List<GameLedgerEntry>>((Ref ref) async {
  final AppUser? user = _realAccount(ref);
  if (user == null) return const <GameLedgerEntry>[];
  return ref.watch(gameServiceProvider).fetchLedger(user.id);
}, retry: _noRetry);
