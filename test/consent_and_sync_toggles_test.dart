import 'package:anilord/features/account/data/consent_repository.dart';
import 'package:anilord/features/account/domain/consent.dart';
import 'package:anilord/features/sync/domain/sync_rules.dart';
import 'package:anilord/features/sync/domain/sync_toggles.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('consent repository', () {
    test('stores termsVersion and acceptedAt under meta/consent', () async {
      final FakeFirebaseFirestore firestore = FakeFirebaseFirestore();
      final ConsentRepository repository = ConsentRepository(firestore);
      expect(await repository.hasCurrentConsent('u1'), isFalse);
      await repository.accept('u1');
      final doc = await firestore.doc('users/u1/meta/consent').get();
      expect(doc.data()?['termsVersion'], kConsentTermsVersion);
      expect(doc.data()?.containsKey('acceptedAt'), isTrue);
      expect(doc.data()?.keys.toSet(), <String>{'termsVersion', 'acceptedAt'});
      expect(await repository.hasCurrentConsent('u1'), isTrue);
    });

    test('an older accepted version is not the current consent', () async {
      final FakeFirebaseFirestore firestore = FakeFirebaseFirestore();
      final ConsentRepository repository = ConsentRepository(firestore);
      await firestore.doc('users/u2/meta/consent').set(<String, Object?>{
        'termsVersion': '0',
        'acceptedAt': DateTime.now().toUtc(),
      });
      expect(await repository.hasCurrentConsent('u2'), isFalse);
    });
  });

  group('sync category toggles', () {
    test('every category is on by default and can be turned off', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      for (final SyncCategory category in SyncCategory.values) {
        expect(SyncToggles.enabled(prefs, category), isTrue);
      }
      await SyncToggles.set(prefs, SyncCategory.library, false);
      expect(SyncToggles.enabled(prefs, SyncCategory.library), isFalse);
      expect(SyncToggles.enabled(prefs, SyncCategory.progress), isTrue);
      await SyncToggles.set(prefs, SyncCategory.library, true);
      expect(SyncToggles.enabled(prefs, SyncCategory.library), isTrue);
    });

    test('collections map to their category', () {
      expect(SyncToggles.forCollection('library'), SyncCategory.library);
      expect(SyncToggles.forCollection('progress'), SyncCategory.progress);
      expect(SyncToggles.forCollection('stats'), SyncCategory.stats);
      expect(SyncToggles.forCollection('settings'), SyncCategory.settings);
      expect(SyncToggles.forCollection('unknown'), isNull);
    });

    test('disabled search history is excluded without touching other keys', () {
      final Map<String, Object?> values = <String, Object?>{
        kRecentSearchesKey: <Object?>['a', 'b'],
        'theme.mode': 'dark',
      };
      final Map<String, Object?> enabled = settingsWithoutDisabledSearch(
        values,
        searchEnabled: true,
      );
      expect(enabled, values);
      final Map<String, Object?> disabled = settingsWithoutDisabledSearch(
        values,
        searchEnabled: false,
      );
      expect(disabled.containsKey(kRecentSearchesKey), isFalse);
      expect(disabled['theme.mode'], 'dark');
      expect(values.containsKey(kRecentSearchesKey), isTrue);
    });

    test('disabled search keeps the cloud search list on push', () {
      final Map<String, Object?> remote = <String, Object?>{
        kRecentSearchesKey: <Object?>['cloud'],
        'theme.mode': 'light',
      };
      final Map<String, Object?> merged = <String, Object?>{
        'theme.mode': 'dark',
      };
      final Map<String, Object?> disabled = preserveRemoteSearch(
        merged,
        remote,
        searchEnabled: false,
      );
      expect(disabled[kRecentSearchesKey], <Object?>['cloud']);
      expect(disabled['theme.mode'], 'dark');
      final Map<String, Object?> withoutRemoteKey = preserveRemoteSearch(
        <String, Object?>{kRecentSearchesKey: <Object?>['local'], 'theme.mode': 'dark'},
        <String, Object?>{'theme.mode': 'light'},
        searchEnabled: false,
      );
      expect(withoutRemoteKey.containsKey(kRecentSearchesKey), isFalse);
      final Map<String, Object?> enabled = preserveRemoteSearch(
        merged,
        remote,
        searchEnabled: true,
      );
      expect(enabled[kRecentSearchesKey], isNull);
    });
  });
}
