import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/features/account/domain/consent.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final consentRepositoryProvider = Provider<ConsentRepository>((ref) {
  backendReadyOf(ref);
  return ConsentRepository(Backend.firestoreOrNull);
});

/// Stores the legal consent of an account in `users/{uid}/meta/consent`.
class ConsentRepository {
  ConsentRepository(this._provided);

  final FirebaseFirestore? _provided;
  FirebaseFirestore get _firestore => _provided ?? Backend.firestore;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _firestore.doc('users/$uid/meta/consent');

  /// True when the account already accepted the current terms version.
  Future<bool> hasCurrentConsent(String uid) async {
    final DocumentSnapshot<Map<String, dynamic>> snap = await _doc(uid).get();
    if (!snap.exists) return false;
    return snap.data()?['termsVersion'] == kConsentTermsVersion;
  }

  /// Records the acceptance with the server time as `acceptedAt`.
  Future<void> accept(String uid) async {
    await _doc(uid).set(<String, Object?>{
      'termsVersion': kConsentTermsVersion,
      'acceptedAt': FieldValue.serverTimestamp(),
    });
  }
}
