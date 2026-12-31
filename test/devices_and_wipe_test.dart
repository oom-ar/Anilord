import 'package:anilord/features/account/data/viewing_data_wipe_repository.dart';
import 'package:anilord/features/account/domain/viewing_data.dart';
import 'package:anilord/features/devices/data/devices_repository.dart';
import 'package:anilord/features/devices/domain/account_device.dart';
import 'package:anilord/features/devices/domain/device_identity.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('device identity', () {
    test('random ids match the document-id shape and differ', () {
      final String a = newDeviceId();
      final String b = newDeviceId();
      expect(RegExp(r'^[A-Za-z0-9_-]{16,64}$').hasMatch(a), isTrue);
      expect(RegExp(r'^[A-Za-z0-9_-]{16,64}$').hasMatch(b), isTrue);
      expect(a, isNot(b));
    });
  });

  group('devices repository', () {
    const String uid = 'alice';
    final String id = newDeviceId();
    const String id2 = 'device_abcdefghijklmnop22';
    const String id3 = 'device_abcdefghijklmnop33';

    Future<DevicesRepository> seed() async {
      final FakeFirebaseFirestore db = FakeFirebaseFirestore();
      final DevicesRepository repo = DevicesRepository(db);
      await repo.touch(
        uid,
        deviceId: id,
        name: 'Phone',
        platform: 'android',
        appVersion: '1.0.0',
      );
      return repo;
    }

    test('touch registers the device once and never revives a signed-out one',
        () async {
      final FakeFirebaseFirestore db = FakeFirebaseFirestore();
      final DevicesRepository repo = DevicesRepository(db);
      final DeviceTouchOutcome first = await repo.touch(
        uid,
        deviceId: id,
        name: 'Phone',
        platform: 'android',
        appVersion: '1.0.0',
      );
      expect(first, DeviceTouchOutcome.active);
      final created = (await db.doc('users/$uid/devices/$id').get()).data()!;
      expect(created['name'], 'Phone');
      expect(created['signedOut'], false);
      expect(created['createdAt'], isNotNull);

      await repo.rename(uid, id, 'My phone');
      final DeviceTouchOutcome second = await repo.touch(
        uid,
        deviceId: id,
        name: 'Phone',
        platform: 'android',
        appVersion: '2.0.0',
      );
      expect(second, DeviceTouchOutcome.active);
      final updated = (await db.doc('users/$uid/devices/$id').get()).data()!;
      expect(updated['name'], 'My phone');
      expect(updated['appVersion'], '2.0.0');

      await repo.signOutDevice(uid, id);
      final DeviceTouchOutcome third = await repo.touch(
        uid,
        deviceId: id,
        name: 'Phone',
        platform: 'android',
        appVersion: '2.0.0',
      );
      expect(third, DeviceTouchOutcome.revoked);
      final after = (await db.doc('users/$uid/devices/$id').get()).data()!;
      expect(after['signedOut'], true);
    });

    test('signOutOtherDevices writes only the other active devices', () async {
      final FakeFirebaseFirestore db = FakeFirebaseFirestore();
      final DevicesRepository repo = DevicesRepository(db);
      await repo.touch(
        uid,
        deviceId: id,
        name: 'Mine',
        platform: 'android',
        appVersion: '1.0.0',
      );
      await repo.touch(
        uid,
        deviceId: id2,
        name: 'Other 1',
        platform: 'ios',
        appVersion: '1.0.0',
      );
      await repo.touch(
        uid,
        deviceId: id3,
        name: 'Other 2',
        platform: 'android',
        appVersion: '1.0.0',
      );
      await repo.signOutDevice(uid, id3);
      final int count = await repo.signOutOtherDevices(uid, id);
      expect(count, 1);
      final mine = (await db.doc('users/$uid/devices/$id').get()).data()!;
      final other = (await db.doc('users/$uid/devices/$id2').get()).data()!;
      expect(mine['signedOut'], false);
      expect(other['signedOut'], true);
      expect(await repo.signOutOtherDevices(uid, id), 0);
    });

    test('watchAll lists the devices', () async {
      final DevicesRepository repo = await seed();
      final List<AccountDevice> list = await repo.watchAll(uid).first;
      expect(list.map((AccountDevice d) => d.name), contains('Phone'));
      expect(list.first.signedOut, isFalse);
    });
  });

  group('viewing-data wipe repository', () {
    const String uid = 'alice';

    test('wipe deletes only the chosen kind and records its time', () async {
      final FakeFirebaseFirestore db = FakeFirebaseFirestore();
      final ViewingDataWipeRepository repo = ViewingDataWipeRepository(db);
      await db.doc('users/$uid/library/a').set(<String, Object?>{'v': 1});
      await db.doc('users/$uid/library/b').set(<String, Object?>{'v': 1});
      await db.doc('users/$uid/progress/a').set(<String, Object?>{'v': 1});
      await db.doc('users/$uid/stats/2026-01-01').set(<String, Object?>{'v': 1});

      await repo.wipe(uid, <ViewingDataKind>{ViewingDataKind.library});
      expect((await db.collection('users/$uid/library').get()).docs, isEmpty);
      expect(
        (await db.collection('users/$uid/progress').get()).docs.length,
        1,
      );
      expect((await db.collection('users/$uid/stats').get()).docs.length, 1);
      final marker1 = (await repo.markerRef(uid).get()).data()!;
      expect(marker1['libraryAt'], isA<Timestamp>());
      expect(marker1['progressAt'], isA<Timestamp>());
      expect(marker1['statsAt'], isA<Timestamp>());
      expect(marker1['updatedAt'], isNotNull);
      final Timestamp firstProgress = marker1['progressAt'] as Timestamp;

      await repo.wipe(uid, <ViewingDataKind>{ViewingDataKind.stats});
      expect((await db.collection('users/$uid/progress').get()).docs.length, 1);
      final marker2 = (await repo.markerRef(uid).get()).data()!;
      expect(marker2['progressAt'], firstProgress);
      expect(marker2.keys.toSet(), <String>{
        'libraryAt',
        'progressAt',
        'statsAt',
        'updatedAt',
      });
      expect(
        (marker2['statsAt'] as Timestamp).millisecondsSinceEpoch,
        greaterThanOrEqualTo(firstProgress.millisecondsSinceEpoch),
      );
    });
  });
}
