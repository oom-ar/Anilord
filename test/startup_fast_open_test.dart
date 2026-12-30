import 'dart:io';

import 'package:anilord/core/system/media_kit_bootstrap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('media_kit initializes once on the first player use', () {
    int calls = 0;
    MediaKitBootstrap.debugConfigure(initialize: () => calls++);
    addTearDown(MediaKitBootstrap.debugConfigure);

    expect(MediaKitBootstrap.isReady, isFalse);
    MediaKitBootstrap.ensureReady();
    MediaKitBootstrap.ensureReady();
    MediaKitBootstrap.ensureReady();

    expect(calls, 1);
    expect(MediaKitBootstrap.isReady, isTrue);
  });

  test('cold start does not switch the launcher icon in Application', () {
    final String source = File(
      'android/app/src/main/kotlin/com/anilord/app/AnilordApplication.kt',
    ).readAsStringSync();
    final int onCreate = source.indexOf('override fun onCreate()');
    expect(onCreate, greaterThanOrEqualTo(0));
    final String body = source.substring(onCreate);
    expect(body, isNot(contains('applyLauncherIcon')));
    expect(body, isNot(contains('syncLauncherIcon')));
  });

  test('launch does not initialize media_kit and the player does', () {
    final String mainSource = File('lib/main.dart').readAsStringSync();
    expect(mainSource, isNot(contains('mediaKit')));
    expect(mainSource, isNot(contains('MediaKit')));
    final String player = File(
      'lib/features/player/presentation/player_screen.dart',
    ).readAsStringSync();
    expect(player, contains('MediaKitBootstrap.ensureReady()'));
  });

  test('deferred start-up waits for the first content signal', () {
    final String mainSource = File('lib/main.dart').readAsStringSync();
    final int deferred = mainSource.indexOf('Future<void> _afterFirstFrame(');
    expect(deferred, greaterThanOrEqualTo(0));
    final int gate = mainSource.indexOf(
      'await contentGate.whenShown;',
      deferred,
    );
    final int steps = mainSource.indexOf('await runDeferredSteps(', deferred);
    expect(gate, greaterThan(deferred));
    expect(steps, greaterThan(gate));
    expect(
      mainSource,
      isNot(contains('unawaited(NotificationRunner.checkNow')),
    );
  });

  test('notification permission is requested only after setup is done', () {
    final String worker = File(
      'lib/features/notifications/data/notification_worker.dart',
    ).readAsStringSync();
    final int checkNow = worker.indexOf('static Future<void> checkNow(');
    final int flush = worker.indexOf(
      'static Future<void> flushIfDue(',
      checkNow,
    );
    final String checkBody = worker.substring(checkNow, flush);
    expect(checkBody, contains('StorageKeys.setupDone'));
    expect(checkBody, contains('requestPermissionIfEnabled'));

    final String mainSource = File('lib/main.dart').readAsStringSync();
    final int notifications = mainSource.indexOf(
      'Future<void> _startNotifications(',
    );
    final String body = mainSource.substring(notifications);
    final int permission = body.indexOf('requestPermissionIfEnabled');
    final int guard = body.indexOf('StorageKeys.setupDone');
    expect(guard, greaterThanOrEqualTo(0));
    expect(permission, greaterThan(guard));
  });

  test('splash waits only for the mark and local storage', () {
    final String splash = File(
      'lib/features/splash/presentation/splash_screen.dart',
    ).readAsStringSync();
    expect(splash, isNot(contains('backendBootstrapperProvider')));
    expect(splash, isNot(contains('firebase_core')));
    expect(splash, isNot(contains('Firebase.')));
    expect(splash, contains('minimumStorageReadyProvider'));
    expect(splash, contains('startupContentGateProvider'));
    final int run = splash.indexOf('Future<void> _run()');
    final int next = splash.indexOf('Future<void> _decodeMark()', run);
    final String runBody = splash.substring(run, next);
    // Only the mark and the local storage are awaited; the hand-off itself
    // has a watchdog, and the native splash is released from main.
    expect('withinBudget('.allMatches(runBody).length, 3);
    expect('await '.allMatches(runBody).length, 3);
    expect(splash, contains('_watchdog'));
    final String mainSource = File('lib/main.dart').readAsStringSync();
    expect(mainSource, contains('FlutterNativeSplash.remove();'));
  });
}
