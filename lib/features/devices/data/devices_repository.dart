import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/features/devices/domain/account_device.dart';
import 'package:anilord/features/sync/data/sync_firestore.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final devicesRepositoryProvider = Provider<DevicesRepository>((ref) {
  backendReadyOf(ref);
  return DevicesRepository(Backend.firestoreOrNull);
});

/// Reads and writes the account's device documents.
class DevicesRepository {
  DevicesRepository(this._provided);

  final FirebaseFirestore? _provided;
  FirebaseFirestore get _firestore => _provided ?? Backend.firestore;

  CollectionReference<Map<String, dynamic>> _devices(String uid) =>
      _firestore.collection('users/$uid/devices');

  DocumentReference<Map<String, dynamic>> _device(String uid, String id) =>
      _devices(uid).doc(id);

  AccountDevice? _parse(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic>? data = doc.data();
    if (data == null) return null;
    return AccountDevice.fromDoc(doc.id, plainRemoteMap(data));
  }

  /// Registers this device on first contact, or refreshes its activity and
  /// version. A device marked as signed out is never revived here.
  Future<DeviceTouchOutcome> touch(
    String uid, {
    required String deviceId,
    required String name,
    required String platform,
    required String appVersion,
  }) {
    return _firestore.runTransaction<DeviceTouchOutcome>((Transaction tx) async {
      final DocumentReference<Map<String, dynamic>> ref = _device(uid, deviceId);
      final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(ref);
      if (snap.exists) {
        if (snap.data()?['signedOut'] == true) {
          return DeviceTouchOutcome.revoked;
        }
        tx.update(ref, <String, Object?>{
          'platform': platform,
          'appVersion': appVersion,
          'lastActiveAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return DeviceTouchOutcome.active;
      }
      tx.set(ref, <String, Object?>{
        'name': name,
        'platform': platform,
        'appVersion': appVersion,
        'lastActiveAt': FieldValue.serverTimestamp(),
        'signedOut': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return DeviceTouchOutcome.active;
    });
  }

  Stream<List<AccountDevice>> watchAll(String uid) {
    if (_provided == null && !Backend.isReady) {
      return Stream<List<AccountDevice>>.value(const <AccountDevice>[]);
    }
    return _devices(uid).snapshots().map((
      QuerySnapshot<Map<String, dynamic>> snap,
    ) {
      final List<AccountDevice> list = <AccountDevice>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in snap.docs)
          AccountDevice.fromDoc(doc.id, plainRemoteMap(doc.data())),
      ];
      list.sort((AccountDevice a, AccountDevice b) {
        final DateTime? x = a.lastActiveAt;
        final DateTime? y = b.lastActiveAt;
        if (x == null && y == null) return a.name.compareTo(b.name);
        if (x == null) return 1;
        if (y == null) return -1;
        return y.compareTo(x);
      });
      return list;
    });
  }

  Stream<AccountDevice?> watchOne(String uid, String deviceId) {
    if (_provided == null && !Backend.isReady) {
      return Stream<AccountDevice?>.value(null);
    }
    return _device(uid, deviceId).snapshots().map(_parse);
  }

  Future<void> rename(String uid, String deviceId, String name) {
    return _device(uid, deviceId).update(<String, Object?>{
      'name': name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Marks one device as signed out. The result is the number of documents
  /// actually written, so the caller never reports more than really happened.
  Future<void> signOutDevice(String uid, String deviceId) {
    return _device(uid, deviceId).update(<String, Object?>{
      'signedOut': true,
      'signedOutAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Marks every other active device as signed out and returns how many were
  /// written. Older app versions will not react to the mark.
  Future<int> signOutOtherDevices(String uid, String currentDeviceId) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _devices(uid).get();
    final List<DocumentReference<Map<String, dynamic>>> targets =
        <DocumentReference<Map<String, dynamic>>>[
          for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
              in snap.docs)
            if (doc.id != currentDeviceId && doc.data()['signedOut'] != true)
              doc.reference,
        ];
    if (targets.isEmpty) return 0;
    final WriteBatch batch = _firestore.batch();
    for (final DocumentReference<Map<String, dynamic>> ref in targets) {
      batch.update(ref, <String, Object?>{
        'signedOut': true,
        'signedOutAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    return targets.length;
  }
}
