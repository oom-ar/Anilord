import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/features/account/domain/viewing_data.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final viewingDataWipeRepositoryProvider = Provider<ViewingDataWipeRepository>(
  (ref) {
    backendReadyOf(ref);
    return ViewingDataWipeRepository(Backend.firestoreOrNull);
  },
);

/// Clears viewing data from the cloud and records when each kind was wiped.
///
/// The wipe marker in `users/{uid}/meta/wipes` lets other devices clear their
/// local copy and refuse to upload anything older than the wipe, even if they
/// were offline at that time.
class ViewingDataWipeRepository {
  ViewingDataWipeRepository(this._provided);

  final FirebaseFirestore? _provided;
  FirebaseFirestore get _firestore => _provided ?? Backend.firestore;

  static const int _page = 400;

  DocumentReference<Map<String, dynamic>> markerRef(String uid) =>
      _firestore.doc('users/$uid/meta/wipes');

  /// Deletes the selected collections from the cloud, then writes the wipe
  /// times. Only the selected kinds change; the others keep their old time.
  Future<void> wipe(String uid, Set<ViewingDataKind> kinds) async {
    if (kinds.isEmpty) return;
    for (final ViewingDataKind kind in kinds) {
      final CollectionReference<Map<String, dynamic>> collection = _firestore
          .collection('users/$uid/${kind.collection}');
      while (true) {
        final QuerySnapshot<Map<String, dynamic>> snap = await collection
            .limit(_page)
            .get();
        if (snap.docs.isEmpty) break;
        final WriteBatch batch = _firestore.batch();
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
            in snap.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
        if (snap.docs.length < _page) break;
      }
    }
    final DocumentReference<Map<String, dynamic>> ref = markerRef(uid);
    final DocumentSnapshot<Map<String, dynamic>> current = await ref.get();
    final Map<String, dynamic>? data = current.data();
    final Map<String, Object?> next = <String, Object?>{
      for (final ViewingDataKind kind in ViewingDataKind.values)
        kind.wipeField:
            (data != null && data[kind.wipeField] is Timestamp)
            ? data[kind.wipeField]
            : Timestamp.fromDate(DateTime.utc(1970)),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    for (final ViewingDataKind kind in kinds) {
      next[kind.wipeField] = FieldValue.serverTimestamp();
    }
    await ref.set(next);
  }
}
