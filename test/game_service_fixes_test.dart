import 'package:anilord/features/game/data/game_service.dart';
import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _publicProfileDoc(String uid) => <String, Object?>{
  'uid': uid,
  'username': 'alice',
  'displayName': 'Alice',
  'avatar': '',
  'bio': '',
  'joinedAt': Timestamp.fromDate(DateTime.utc(2026, 1, 1)),
  'topGenres': <String>['Action'],
  'totalSeconds': 0,
  'totalEpisodes': 0,
  'weeklySeconds': 0,
  'weeklyEpisodes': 0,
  'prevWeekSeconds': 0,
  'prevWeekEpisodes': 0,
  'weekKey': '2026-12-26',
  'prevWeekKey': '2026-12-19',
  'visible': true,
  'hidden': false,
  'showLibrary': false,
  'librarySections': <String>['watching'],
  'schemaVersion': 1,
  'updatedAt': Timestamp.fromDate(DateTime.utc(2026, 12, 30)),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('claim points: speed, approval and rejection', () {
    late FakeFirebaseFirestore db;
    late GameService service;
    final DateTime now = DateTime.utc(2026, 12, 31, 12);

    setUp(() {
      db = FakeFirebaseFirestore();
      service = GameService(firestore: db, clock: () => now);
    });

    test('success: one base read, balance updated once, repeat refused', () async {
      await service.ensureBase('u1');
      await service.ensureBase('u1');
      await service.ensureBase('u1');
      expect(service.debugBaseChecks, 1);

      await service.claimTask(
        uid: 'u1',
        taskId: 'dailyBonus',
        periodKey: dayKeyOf(now),
        amount: 50,
        section: 'daily',
      );
      final Map<String, dynamic>? wallet =
          (await db.doc('users/u1/wallet/coins').get()).data();
      expect(wallet!['balance'], 50);
      expect(service.debugBaseChecks, 1);

      // The claim receipt is written in the same batch as the balance.
      final Map<String, dynamic>? claim =
          (await db.doc('users/u1/gameClaims/dailyBonus_${dayKeyOf(now)}').get())
              .data();
      expect(claim, isNotNull);
      expect(claim!['amount'], 50);

      // A repeated claim is rejected and leaves the balance unchanged.
      await expectLater(
        service.claimTask(
          uid: 'u1',
          taskId: 'dailyBonus',
          periodKey: dayKeyOf(now),
          amount: 50,
          section: 'daily',
        ),
        throwsA(isA<GameAlreadyClaimed>()),
      );
      final Map<String, dynamic>? after =
          (await db.doc('users/u1/wallet/coins').get()).data();
      expect(after!['balance'], 50);
      expect(service.debugBaseChecks, 1);
    });

    test('concurrent base checks run once, not once per call', () async {
      await Future.wait<void>(<Future<void>>[
        service.ensureBase('u2'),
        service.ensureBase('u2'),
        service.ensureBase('u2'),
      ]);
      expect(service.debugBaseChecks, 1);
      await service.ensureBase('u2');
      expect(service.debugBaseChecks, 1);
    });

    test('a different account still gets its own base check', () async {
      await service.ensureBase('u1');
      await service.ensureBase('u3');
      expect(service.debugBaseChecks, 2);
    });

    test('rejected claim leaves the balance unchanged', () async {
      await service.ensureBase('u4');
      // Simulate a claim that the server rejects because the receipt already
      // exists: the transaction fails, so no points are granted.
      await db.doc('users/u4/gameClaims/dailyBonus_${dayKeyOf(now)}').set(
        <String, Object?>{
          'taskId': 'dailyBonus',
          'periodKey': dayKeyOf(now),
          'amount': 50,
          'dayKey': dayKeyOf(now),
          'dayStart': Timestamp.fromDate(startOfDayUtc(now)),
          'createdAt': Timestamp.now(),
        },
      );
      await expectLater(
        service.claimTask(
          uid: 'u4',
          taskId: 'dailyBonus',
          periodKey: dayKeyOf(now),
          amount: 50,
          section: 'daily',
        ),
        throwsA(isA<GameAlreadyClaimed>()),
      );
      final Map<String, dynamic>? after =
          (await db.doc('users/u4/wallet/coins').get()).data();
      expect(after!['balance'], 0);
    });
  });

  group('equipped items reach the public profile', () {
    late FakeFirebaseFirestore db;
    late GameService service;

    setUp(() async {
      db = FakeFirebaseFirestore();
      service = GameService(firestore: db, clock: () => DateTime.utc(2026, 12, 31));
      await db.doc('users/u1/wallet/coins').set(<String, Object?>{
        'balance': 50000,
        'lifetimeEarned': 50000,
        'lifetimeSpent': 0,
        'earnedToday': 0,
        'dayStart': Timestamp.fromDate(DateTime.utc(1970)),
        'lastClaimId': '',
        'lastOrderId': '',
        'updatedAt': Timestamp.now(),
      });
      await service.ensureBase('u1');
    });

    Future<void> buy(String itemId) async {
      final ShopItemDef item = kShopItemsById[itemId]!;
      await service.purchaseItem(uid: 'u1', item: item, price: item.price);
    }

    test('frame, title, name colour, cover, background, entry, board, sticker and pinned badge mirror', () async {
      await db.doc('publicProfiles/u1').set(_publicProfileDoc('u1'));
      await db.doc('users/u1/gameBadges/firstStep').set(<String, Object?>{
        'badgeId': 'firstStep',
        'createdAt': Timestamp.now(),
      });
      await buy('frame_0_0');
      await buy('title_0');
      await buy('color_0');
      await buy('cover_0_0');
      await buy('bg_0');
      await buy('entry_0');
      await buy('board_0_0');
      await buy('sticker_0_0');

      final Map<GameProfileField, String> picks = <GameProfileField, String>{
        GameProfileField.avatarFrame: 'frame_0_0',
        GameProfileField.title: 'title_0',
        GameProfileField.nameColor: 'color_0',
        GameProfileField.cover: 'cover_0_0',
        GameProfileField.profileBackground: 'bg_0',
        GameProfileField.entryEffect: 'entry_0',
        GameProfileField.leaderboardFrame: 'board_0_0',
        GameProfileField.commentSticker: 'sticker_0_0',
        GameProfileField.pinnedBadge: 'firstStep',
      };
      for (final MapEntry<GameProfileField, String> entry in picks.entries) {
        await service.equip(uid: 'u1', field: entry.key, value: entry.value);
      }

      final Map<String, dynamic>? profile =
          (await db.doc('users/u1/gameProfile/main').get()).data();
      final Map<String, dynamic>? showcase =
          (await db.doc('gameShowcase/u1').get()).data();
      final Map<String, dynamic>? pub =
          (await db.doc('publicProfiles/u1').get()).data();
      for (final MapEntry<GameProfileField, String> entry in picks.entries) {
        expect(profile![entry.key.name], entry.value, reason: entry.key.name);
        expect(showcase![entry.key.name], entry.value, reason: entry.key.name);
        expect(pub![entry.key.name], entry.value, reason: entry.key.name);
      }
      // Existing public fields are kept intact.
      expect(pub!['username'], 'alice');
      expect(pub['hidden'], false);
      expect(pub['updatedAt'], isA<Timestamp>());

      // Clearing an item removes it from every copy.
      await service.equip(
        uid: 'u1',
        field: GameProfileField.avatarFrame,
        value: '',
      );
      final Map<String, dynamic>? pubAfter =
          (await db.doc('publicProfiles/u1').get()).data();
      expect(pubAfter!['avatarFrame'], '');
      expect(pubAfter['title'], 'title_0');
    });

    test('purchase writes the order and the owned item in one go', () async {
      await buy('frame_0_1');
      expect(
        (await db.doc('users/u1/ownedItems/frame_0_1').get()).exists,
        isTrue,
      );
      final Map<String, dynamic>? wallet =
          (await db.doc('users/u1/wallet/coins').get()).data();
      final ShopItemDef item = kShopItemsById['frame_0_1']!;
      expect(wallet!['balance'], 50000 - item.price);
    });
  });
}
