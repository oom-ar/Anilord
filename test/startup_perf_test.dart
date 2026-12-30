import 'dart:async';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/startup/app_bootstrap.dart';
import 'package:anilord/core/startup/startup_guard.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('only the local preferences are awaited before runApp', () async {
    final List<String> events = <String>[];
    final Completer<SharedPreferences?> preferencesGate =
        Completer<SharedPreferences?>();
    final Completer<void> diagnostics = Completer<void>();
    final Completer<void> storage = Completer<void>();
    final StartupGuard guard = StartupGuard();
    final AppBootstrap bootstrap = AppBootstrap(
      guard: guard,
      openDiagnostics: () async {
        events.add('diagnostics.start');
        await diagnostics.future;
        events.add('diagnostics.end');
      },
      loadPreferences: () async {
        events.add('preferences.start');
        final SharedPreferences? prefs = await preferencesGate.future;
        events.add('preferences.end');
        return prefs;
      },
      applyNightMode: (SharedPreferences? prefs) async {
        events.add('night');
      },
      openMinimumStorage: () async {
        events.add('storage.start');
        await storage.future;
        events.add('storage.end');
      },
      configureSystemChrome: () => events.add('chrome'),
    );

    final Future<SharedPreferences?> prefsFuture = bootstrap
        .preparePreferences();
    await Future<void>.delayed(Duration.zero);
    // Nothing but the local store runs before runApp.
    expect(events, <String>['preferences.start']);

    preferencesGate.complete(null);
    expect(await prefsFuture, isNull);

    // The rest starts in the background and is not awaited by the launch.
    final Future<void> storageReady = bootstrap.startStorage();
    bootstrap.startBackground(preferences: null);
    await Future<void>.delayed(Duration.zero);
    expect(
      events,
      containsAll(<String>[
        'diagnostics.start',
        'storage.start',
        'night',
        'chrome',
      ]),
    );
    bool storageFinished = false;
    unawaited(storageReady.then((_) => storageFinished = true));
    await Future<void>.delayed(Duration.zero);
    expect(storageFinished, isFalse);
    expect(events, isNot(contains('diagnostics.end')));

    diagnostics.complete();
    storage.complete();
    await storageReady;
    expect(storageFinished, isTrue);
    expect(events, containsAll(<String>['diagnostics.end', 'storage.end']));

    final List<String> names = guard.phases.map((p) => p.name).toList();
    expect(
      names,
      containsAll(<String>[
        'preferences',
        'diagnostics',
        'storage',
        'nativeNightMode',
        'systemChrome',
      ]),
    );
    for (final StartupPhase phase in guard.phases) {
      expect(
        phase.endMilliseconds,
        greaterThanOrEqualTo(phase.startMilliseconds),
      );
    }
  });

  test(
    'failing or slow steps time out with fallbacks and never block',
    () async {
      final List<String> errors = <String>[];
      final StartupGuard guard = StartupGuard();
      final AppBootstrap bootstrap = AppBootstrap(
        guard: guard,
        diagnosticsTimeout: const Duration(milliseconds: 30),
        preferencesTimeout: const Duration(milliseconds: 30),
        nightModeTimeout: const Duration(milliseconds: 30),
        storageTimeout: const Duration(milliseconds: 30),
        openDiagnostics: () => Completer<void>().future,
        loadPreferences: () async {
          errors.add('prefs');
          throw StateError('broken preferences');
        },
        applyNightMode: (SharedPreferences? prefs) async => errors.add('night'),
        openMinimumStorage: () => Completer<void>().future,
        configureSystemChrome: () => errors.add('chrome'),
      );

      final Stopwatch watch = Stopwatch()..start();
      expect(await bootstrap.preparePreferences(), isNull);
      watch.stop();
      expect(watch.elapsedMilliseconds, lessThan(500));

      final Future<void> storageReady = bootstrap.startStorage();
      bootstrap.startBackground(preferences: null);
      await storageReady.timeout(const Duration(milliseconds: 500));
      // Let the equally bounded diagnostics step record its timeout too.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(errors, containsAll(<String>['prefs', 'night', 'chrome']));
      final Map<String, StartupPhase> phases = <String, StartupPhase>{
        for (final StartupPhase phase in guard.phases) phase.name: phase,
      };
      expect(phases['diagnostics']!.failed, isTrue);
      expect(phases['preferences']!.failed, isTrue);
      expect(phases['storage']!.failed, isTrue);
    },
  );

  test(
    'deferred steps never start before runApp and run sequentially',
    () async {
      final List<String> events = <String>[];
      final StartupGuard guard = StartupGuard();
      final AppBootstrap bootstrap = AppBootstrap(
        guard: guard,
        openDiagnostics: () async {},
        loadPreferences: () async => null,
        applyNightMode: (SharedPreferences? prefs) async {},
        openMinimumStorage: () async {},
        configureSystemChrome: () {},
      );
      await bootstrap.preparePreferences();
      expect(events, isEmpty);

      events.add('runApp');
      final Completer<void> slow = Completer<void>();
      final Future<void> running = runDeferredSteps(guard, <DeferredStep>[
        DeferredStep(
          name: 'first',
          delay: const Duration(milliseconds: 5),
          run: () async => events.add('first'),
        ),
        DeferredStep(
          name: 'slowSecond',
          timeout: const Duration(milliseconds: 60),
          run: () {
            events.add('second.start');
            return slow.future;
          },
        ),
        DeferredStep(
          name: 'third',
          delay: const Duration(milliseconds: 5),
          run: () async => events.add('third'),
        ),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(events, <String>['runApp', 'first', 'second.start']);
      await running;
      expect(events, <String>['runApp', 'first', 'second.start', 'third']);
      expect(
        guard.phases.map((p) => p.name),
        containsAll(<String>['first', 'slowSecond', 'third']),
      );
      expect(
        guard.phases.firstWhere((p) => p.name == 'slowSecond').failed,
        isTrue,
      );
    },
  );

  test(
    'content gate holds deferred work until the first screen is shown',
    () async {
      final StartupContentGate gate = StartupContentGate();
      expect(gate.isShown, isFalse);
      bool done = false;
      final Future<void> waiting = gate.whenShown.then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      gate.markShown();
      await waiting;
      expect(done, isTrue);
      // A second signal is harmless.
      gate.markShown();
      await gate.whenShown;
    },
  );

  test('backend starts once and finishes before the pending wipe', () async {
    final List<String> events = <String>[];
    final Completer<void> backendGate = Completer<void>();
    final BackendBootstrap backend = BackendBootstrap(() async {
      events.add('backend.start');
      await backendGate.future;
      events.add('backend.end');
    });
    SharedPreferences.setMockInitialValues(<String, Object>{
      StorageKeys.firestorePendingWipe: true,
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Future<void> preparing = prepareBeforeAuth(
      backend: backend,
      preferences: prefs,
      wipe: () async => events.add('wipe'),
    );
    await Future<void>.delayed(Duration.zero);
    expect(events, <String>['backend.start']);
    backendGate.complete();
    await preparing;
    expect(events, <String>['backend.start', 'backend.end', 'wipe']);
    await backend.ensureStarted();
    expect(events.length, 3);
  });
}
