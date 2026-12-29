import 'dart:async';

import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/session/firestore_cache.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/auth/domain/account_state.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/domain/auth_repository.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/library/domain/library_entry.dart';
import 'package:anilord/features/library/domain/library_repository.dart';
import 'package:anilord/features/library/domain/library_section.dart';
import 'package:anilord/features/library/domain/watch_progress.dart';
import 'package:anilord/features/sync/data/sync_service.dart';
import 'package:anilord/features/sync/domain/sync_rules.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

AnimeSummary _anime(String key) => AnimeSummary(
  ref: AnimeRef(sourceId: 'test', key: key),
  title: key,
  coverUrl: '',
);

LibraryEntry _entry(String key, {required DateTime at}) => LibraryEntry(
  animeRef: _anime(key).ref,
  snapshot: _anime(key),
  section: LibrarySection.watching,
  addedAt: at,
  updatedAt: at,
);

Map<String, Object?> _libraryDoc(LibraryEntry entry, DateTime at) =>
    <String, Object?>{
      ...entry.toJson(),
      'schemaVersion': 1,
      'updatedAt': Timestamp.fromDate(at),
    };

class _MemoryLibrary implements LibraryRepository {
  _MemoryLibrary(Iterable<LibraryEntry> entries) {
    for (final LibraryEntry entry in entries) {
      _entries[entry.animeRef.opaque] = entry;
    }
  }

  final Map<String, LibraryEntry> _entries = <String, LibraryEntry>{};
  final StreamController<List<LibraryEntry>> _changes =
      StreamController<List<LibraryEntry>>.broadcast();

  List<LibraryEntry> get current => _entries.values.toList(growable: false);

  void _emit() => _changes.add(current);

  @override
  Stream<List<LibraryEntry>> watchAll() async* {
    yield current;
    yield* _changes.stream;
  }

  @override
  LibraryEntry? entry(AnimeRef animeRef) => _entries[animeRef.opaque];

  @override
  Future<void> add(AnimeSummary anime, LibrarySection section) async {
    _entries[anime.ref.opaque] = LibraryEntry(
      animeRef: anime.ref,
      snapshot: anime,
      section: section,
      addedAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    _emit();
  }

  @override
  Future<void> move(AnimeRef animeRef, LibrarySection section) async {}

  @override
  Future<void> remove(AnimeRef animeRef) async {
    _entries.remove(animeRef.opaque);
    _emit();
  }

  @override
  Future<void> refreshSnapshot(AnimeSummary anime) async {}

  @override
  Future<void> importRemote(LibraryEntry entry) async {
    _entries[entry.animeRef.opaque] = entry;
    _emit();
  }

  @override
  Future<void> markWatching(AnimeSummary anime) =>
      add(anime, LibrarySection.watching);

  void dispose() => _changes.close();
}

class _EmptyProgress implements WatchProgressRepository {
  @override
  Stream<List<WatchProgress>> watchAll() async* {
    yield const <WatchProgress>[];
  }

  @override
  WatchProgress? progress(EpisodeRef episodeRef) => null;

  @override
  List<WatchProgress> progressFor(AnimeRef animeRef) => const <WatchProgress>[];

  @override
  WatchProgress? continueEpisode(AnimeRef animeRef, {int? totalEpisodes}) =>
      null;

  @override
  Future<void> importRemote(WatchProgress progress) async {}

  @override
  Future<void> save(WatchProgress progress) async {}

  @override
  Future<void> remove(EpisodeRef episodeRef) async {}

  @override
  Future<void> markWatched(EpisodeRef episodeRef) async {}

  @override
  Future<void> markUnwatched(EpisodeRef episodeRef) async {}
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this.controller);

  final StreamController<AppUser?> controller;
  final List<String> calls = <String>[];

  @override
  Stream<AppUser?> authStateChanges() {
    calls.add('stream-opened');
    return controller.stream;
  }

  @override
  Future<void> clearLocalCaches() async {}

  @override
  Future<AppUser?> refreshProfile() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    '${invocation.memberName} is not used in this test',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('central account routing', () {
    test('completing a guest registration always leaves the auth screens', () {
      // Inside registration the unverified, incomplete account keeps the
      // register screen so the steps are not restarted.
      expect(
        sessionRedirect(
          accountState: AccountState.authenticatedUnverified,
          path: AppRoutes.register,
          profileComplete: false,
          registering: true,
        ),
        isNull,
      );
      // Once complete, even the register route moves inside the app.
      expect(
        sessionRedirect(
          accountState: AccountState.complete,
          path: AppRoutes.register,
          profileComplete: true,
          registering: true,
        ),
        AppRoutes.latest,
      );
      // With the flow closed, register is no longer exempt.
      expect(
        sessionRedirect(
          accountState: AccountState.authenticatedUnverified,
          path: AppRoutes.register,
          profileComplete: false,
        ),
        AppRoutes.complete,
      );
      expect(
        sessionRedirect(
          accountState: AccountState.authenticatedUnverified,
          path: AppRoutes.verifyEmail,
          profileComplete: true,
        ),
        isNull,
      );
      expect(
        sessionRedirect(
          accountState: AccountState.verifiedProfileIncomplete,
          path: AppRoutes.register,
          profileComplete: false,
          registering: true,
        ),
        isNull,
      );
    });

    test(
      'a stale profile snapshot never undoes completion or verification',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final SharedPreferences preferences =
            await SharedPreferences.getInstance();
        final StreamController<AppUser?> stream = StreamController<AppUser?>();
        final _FakeAuthRepository repository = _FakeAuthRepository(stream);
        final ProviderContainer container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(preferences),
            authRepositoryProvider.overrideWithValue(repository),
            firestorePendingWipeProvider.overrideWithValue(() async {}),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(stream.close);

        const AppUser complete = AppUser(
          id: 'u1',
          displayName: 'Alice',
          username: 'alice1',
          email: 'alice@example.com',
          emailVerified: true,
          profileComplete: true,
        );
        stream.add(complete);
        await container.read(authControllerProvider.future);

        stream.add(
          complete.copyWith(profileComplete: false, emailVerified: false),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final AppUser? current = container
            .read(authControllerProvider)
            .asData
            ?.value;
        expect(current?.profileComplete, isTrue);
        expect(current?.emailVerified, isTrue);
      },
    );
  });

  group('sync policy', () {
    late SharedPreferences prefs;
    late FakeFirebaseFirestore firestore;
    late DateTime now;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      firestore = FakeFirebaseFirestore();
      now = DateTime.utc(2026, 6, 1, 12);
    });

    test('only the whitelisted general settings sync', () {
      for (final String key in kSyncedSettingKeys) {
        expect(isSyncedSettingKey(key), isTrue, reason: key);
      }
      expect(kSyncedSettingKeys.length, 17);
      for (final String key in <String>[
        'app.updateNotified',
        'app.updateLatest',
        'app.updatePreferences',
        'migration.removedSourceV1',
        'notifications.preferences',
        'downloads.preferences',
        'settings.setupDone',
        'settings.dataSaverMode',
        'guest.syncPromptShown',
        'session.scope',
        'sync.mode',
      ]) {
        expect(isSyncedSettingKey(key), isFalse, reason: key);
      }
    });

    test(
      'a scheduled mode still pushes a local change within seconds',
      () async {
        final _MemoryLibrary library = _MemoryLibrary(<LibraryEntry>[
          _entry('a', at: now),
        ]);
        final SyncService service = SyncService(
          firestore: firestore,
          library: library,
          progress: _EmptyProgress(),
          preferences: prefs,
          clock: () => now,
        );
        addTearDown(() async {
          await service.detach();
          library.dispose();
        });

        await service.attach('u1', enabled: true, mode: SyncMode.hourly);
        final int baseline = service.documentsWritten;

        await library.add(_anime('b'), LibrarySection.watching);
        await Future<void>.delayed(
          kLibraryDebounce + const Duration(milliseconds: 500),
        );

        expect(service.documentsWritten, baseline + 1);
        final DocumentSnapshot<Map<String, dynamic>> remote = await firestore
            .doc('users/u1/library/${_anime('b').ref.opaque}')
            .get();
        expect(remote.exists, isTrue);
      },
    );

    test(
      'opening the app pulls immediately even before the interval',
      () async {
        final _MemoryLibrary first = _MemoryLibrary(const <LibraryEntry>[]);
        final SyncService firstService = SyncService(
          firestore: firestore,
          library: first,
          progress: _EmptyProgress(),
          preferences: prefs,
          clock: () => now,
        );
        await firstService.attach('u1', enabled: true, mode: SyncMode.hourly);
        await firstService.detach();
        first.dispose();

        final DateTime remoteAt = now.add(const Duration(seconds: 5));
        final LibraryEntry remote = _entry('remote', at: remoteAt);
        await firestore
            .doc('users/u1/library/${remote.animeRef.opaque}')
            .set(_libraryDoc(remote, remoteAt));

        final _MemoryLibrary second = _MemoryLibrary(const <LibraryEntry>[]);
        final SyncService secondService = SyncService(
          firestore: firestore,
          library: second,
          progress: _EmptyProgress(),
          preferences: prefs,
          // Ten seconds later: the one-hour interval has not elapsed.
          clock: () => now.add(const Duration(seconds: 10)),
        );
        addTearDown(() async {
          await secondService.detach();
          second.dispose();
        });

        await secondService.attach('u1', enabled: true, mode: SyncMode.hourly);
        await Future<void>.delayed(const Duration(milliseconds: 250));
        expect(second.entry(remote.animeRef), isNotNull);
      },
    );

    test(
      'returning to a scheduled app pulls what other devices wrote',
      () async {
        final _MemoryLibrary library = _MemoryLibrary(const <LibraryEntry>[]);
        final SyncService service = SyncService(
          firestore: firestore,
          library: library,
          progress: _EmptyProgress(),
          preferences: prefs,
          clock: () => now,
        );
        addTearDown(() async {
          await service.detach();
          library.dispose();
        });

        await service.attach('u1', enabled: true, mode: SyncMode.hourly);
        final DateTime remoteAt = now.add(const Duration(seconds: 5));
        final LibraryEntry remote = _entry('resumed', at: remoteAt);
        await firestore
            .doc('users/u1/library/${remote.animeRef.opaque}')
            .set(_libraryDoc(remote, remoteAt));

        await service.onResume();
        await Future<void>.delayed(const Duration(milliseconds: 250));
        expect(library.entry(remote.animeRef), isNotNull);
      },
    );
  });
}
