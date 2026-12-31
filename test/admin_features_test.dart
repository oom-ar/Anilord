import 'package:anilord/features/admin/domain/user_badges.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/profile_completion_sheet.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('profile completion consent', () {
    const AppUser googleUser = AppUser(
      id: 'u1',
      displayName: 'Google User',
      providers: <String>['google'],
    );
    const AppUser emailUser = AppUser(
      id: 'u2',
      displayName: 'Email User',
      providers: <String>['password'],
    );
    const AppUser bothUser = AppUser(
      id: 'u3',
      displayName: 'Both',
      providers: <String>['password', 'google'],
    );

    test('only Google accounts need the consent box', () {
      expect(requiresProfileConsent(googleUser), isTrue);
      expect(requiresProfileConsent(bothUser), isTrue);
      expect(requiresProfileConsent(emailUser), isFalse);
    });

    test('guests and missing users are never blocked by consent', () {
      expect(requiresProfileConsent(const AppUser.guest()), isFalse);
      expect(requiresProfileConsent(null), isFalse);
    });
  });

  group('compatibility', () {
    Set<String> refs(int start, int count) =>
        <String>{for (int i = start; i < start + count; i++) 'anime:$i'};

    test('needs at least five works on both sides', () {
      expect(
        computeCompatibility(
          myGenres: const <String>['action'],
          myRefs: refs(0, 4),
          otherGenres: const <String>['action'],
          otherRefs: refs(0, 10),
        ),
        isNull,
      );
      expect(
        computeCompatibility(
          myGenres: const <String>['action'],
          myRefs: refs(0, 10),
          otherGenres: const <String>['action'],
          otherRefs: refs(0, 4),
        ),
        isNull,
      );
    });

    test('mixes half genre overlap and half shared works', () {
      final CompatibilityResult? result = computeCompatibility(
        myGenres: const <String>['Action', 'Comedy'],
        myRefs: refs(0, 5), // 5 works: 0..4
        otherGenres: const <String>['action', 'Drama'],
        otherRefs: refs(0, 10), // 10 works: 0..9
      );
      expect(result, isNotNull);
      // Genres: intersection 1 (action), union 3 -> 1/3.
      // Works: shared 5 / larger library 10 -> 1/2.
      // Score: 0.5 * 0.5 + 0.5 * (1/3) = 0.4167 -> 42.
      expect(result!.percent, 42);
      expect(result.sharedCount, 5);
      expect(result.sharedRefs, refs(0, 5));
    });

    test('disjoint libraries with equal genres score fifty', () {
      final CompatibilityResult? result = computeCompatibility(
        myGenres: const <String>['action'],
        myRefs: refs(0, 5),
        otherGenres: const <String>['action'],
        otherRefs: refs(10, 5),
      );
      expect(result!.percent, 50);
      expect(result.sharedCount, 0);
    });

    test('identical libraries and genres score one hundred', () {
      final CompatibilityResult? result = computeCompatibility(
        myGenres: const <String>['action', 'comedy'],
        myRefs: refs(0, 5),
        otherGenres: const <String>['Action', ' comedy '],
        otherRefs: refs(0, 5),
      );
      expect(result!.percent, 100);
      expect(result.sharedCount, 5);
    });
  });

  group('user badges', () {
    test('featured and supporter are defined with distinct colors', () {
      expect(kUserBadgeDefs.map((UserBadgeDef d) => d.id), <String>[
        'featured',
        'supporter',
      ]);
      for (final UserBadgeDef def in kUserBadgeDefs) {
        expect(def.light, isNot(def.dark));
      }
      expect(userBadgeDef('featured'), isNotNull);
      expect(userBadgeDef('unknown'), isNull);
    });
  });
}
