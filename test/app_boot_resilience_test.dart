import 'dart:async';
import 'dart:io';

import 'package:anilord/app.dart';
import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/session/firestore_cache.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/core/system/connectivity_status.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/core/widgets/app_error_fallback.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/splash/presentation/splash_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_repository.dart';

const AppUser _guest = AppUser.guest();

const AppUser _account = AppUser(
  id: 'u1',
  displayName: 'Alice',
  username: 'alice1',
  email: 'alice@example.com',
  emailVerified: true,
  profileComplete: true,
);

const AppUser _admin = AppUser(
  id: 'admin1',
  displayName: 'Admin',
  username: 'admin1',
  email: 'admin@example.com',
  emailVerified: true,
  profileComplete: true,
);

const List<String> _tabs = <String>[
  AppRoutes.latest,
  AppRoutes.explore,
  AppRoutes.library,
  AppRoutes.settings,
];

/// Pumps the whole app with Firebase never initialized, records every
/// framework error and every use of the error fallback, and returns the
/// container so the test can check the screen that was reached.
Future<ProviderContainer> _pumpApp(
  WidgetTester tester, {
  required AppUser? user,
  required int savedTab,
  bool offline = false,
  bool firebaseThrows = false,
  bool admin = false,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    StorageKeys.setupDone: true,
    StorageKeys.lastAuthKind: user == null
        ? LastAuthKind.signedOut
        : (user.isGuest ? LastAuthKind.guest : LastAuthKind.account),
    StorageKeys.lastTab: savedTab,
  });
  final SharedPreferences preferences = await SharedPreferences.getInstance();
  final FakeAuthRepository repository = FakeAuthRepository();
  addTearDown(repository.controller.close);

  final BackendBootstrap backend = firebaseThrows
      ? BackendBootstrap(() async => throw StateError('firebase failed'))
      : BackendBootstrap(() async {});

  final ProviderContainer container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      backendBootstrapperProvider.overrideWithValue(backend),
      minimumStorageReadyProvider.overrideWithValue(Future<void>.value()),
      firestorePendingWipeProvider.overrideWithValue(() async {}),
      authRepositoryProvider.overrideWithValue(repository),
      offlineProvider.overrideWithValue(offline),
      if (admin)
        isAdminProvider.overrideWith((Ref ref) => Stream<bool>.value(true)),
    ],
  );
  addTearDown(container.dispose);

  final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
  final ErrorWidgetBuilder previousBuilder = ErrorWidget.builder;
  final void Function(FlutterErrorDetails)? previousOnError =
      FlutterError.onError;
  ErrorWidget.builder = (FlutterErrorDetails details) {
    errors.add(details);
    return const AppErrorFallback();
  };
  FlutterError.onError = errors.add;
  addTearDown(() {
    ErrorWidget.builder = previousBuilder;
    FlutterError.onError = previousOnError;
  });

  try {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AnilordApp(),
      ),
    );
    await tester.pump();
    // The fake session answers before the splash hands over.
    repository.emit(user);
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    // Let the blocked network timeouts expire so no fake timer survives the
    // test; a failing source request leaves its guard timer behind.
    await tester.pump(const Duration(seconds: 11));
  } finally {
    ErrorWidget.builder = previousBuilder;
    FlutterError.onError = previousOnError;
  }

  expect(
    find.byType(AppErrorFallback),
    findsNothing,
    reason:
        'The error fallback covered the app. Framework errors: '
        '${errors.map((FlutterErrorDetails d) => d.toString()).join(' | ')}',
  );
  expect(
    errors.map((FlutterErrorDetails d) => d.toString()).toList(),
    isEmpty,
    reason: 'A framework error was reported while pumping the app.',
  );
  expect(find.byType(SplashScreen), findsNothing);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anilord_boot_');
    Hive.init(tempDir.path);
    for (final String box in <String>[
      'library_entries',
      'watch_progress',
      'watch_stats',
      'library_lists',
      'downloads',
    ]) {
      await Hive.openBox<dynamic>(box);
    }
  });

  tearDownAll(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  group('cold start without Firebase', () {
    testWidgets('guest reaches the first screen with Firebase not initialized', (
      WidgetTester tester,
    ) async {
      final ProviderContainer container = await _pumpApp(
        tester,
        user: _guest,
        savedTab: 0,
      );
      expect(
        container.read(routerProvider).state.uri.path,
        isNot(AppRoutes.splash),
      );
    });

    testWidgets('signed-out cold start reaches sign-in', (
      WidgetTester tester,
    ) async {
      final ProviderContainer container = await _pumpApp(
        tester,
        user: null,
        savedTab: 0,
      );
      expect(container.read(routerProvider).state.uri.path, AppRoutes.signIn);
    });

    testWidgets('account and admin sessions reach the saved tab', (
      WidgetTester tester,
    ) async {
      for (int tab = 0; tab < _tabs.length; tab++) {
        final ProviderContainer container = await _pumpApp(
          tester,
          user: _account,
          savedTab: tab,
        );
        expect(
          container.read(routerProvider).state.uri.path,
          _tabs[tab],
          reason: 'saved tab $tab',
        );
      }
      for (int tab = 0; tab < _tabs.length; tab++) {
        final ProviderContainer container = await _pumpApp(
          tester,
          user: _admin,
          savedTab: tab,
          admin: true,
        );
        expect(
          container.read(routerProvider).state.uri.path,
          _tabs[tab],
          reason: 'admin saved tab $tab',
        );
      }
    });

    testWidgets(
      'every saved tab opens without errors for guest, account and admin',
      (WidgetTester tester) async {
        for (final AppUser user in <AppUser>[_guest, _account, _admin]) {
          final bool admin = user.id == _admin.id;
          for (int tab = 0; tab < _tabs.length; tab++) {
            final ProviderContainer container = await _pumpApp(
              tester,
              user: user,
              savedTab: tab,
              admin: admin,
            );
            expect(
              container.read(routerProvider).state.uri.path,
              _tabs[tab],
              reason:
                  '${admin ? 'admin' : (user.isGuest ? 'guest' : 'account')} '
                  'tab $tab',
            );
          }
        }
      },
    );

    testWidgets('offline cold start reaches every saved tab for every user', (
      WidgetTester tester,
    ) async {
      for (final AppUser user in <AppUser>[_guest, _account, _admin]) {
        final bool admin = user.id == _admin.id;
        for (int tab = 0; tab < _tabs.length; tab++) {
          final ProviderContainer container = await _pumpApp(
            tester,
            user: user,
            savedTab: tab,
            offline: true,
            admin: admin,
          );
          expect(
            container.read(routerProvider).state.uri.path,
            _tabs[tab],
            reason:
                '${admin ? 'admin' : (user.isGuest ? 'guest' : 'account')} '
                'offline tab $tab',
          );
        }
      }
    });

    testWidgets('Firebase failure still reaches every saved tab for every user', (
      WidgetTester tester,
    ) async {
      for (final AppUser user in <AppUser>[_guest, _account, _admin]) {
        final bool admin = user.id == _admin.id;
        for (int tab = 0; tab < _tabs.length; tab++) {
          final ProviderContainer container = await _pumpApp(
            tester,
            user: user,
            savedTab: tab,
            firebaseThrows: true,
            admin: admin,
          );
          expect(
            container.read(routerProvider).state.uri.path,
            _tabs[tab],
            reason:
                '${admin ? 'admin' : (user.isGuest ? 'guest' : 'account')} '
                'failed Firebase tab $tab',
          );
        }
      }
    });

    testWidgets('profile and its resume keep working without Firebase', (
      WidgetTester tester,
    ) async {
      final ProviderContainer container = await _pumpApp(
        tester,
        user: _account,
        savedTab: 3,
        firebaseThrows: true,
      );
      unawaited(container.read(routerProvider).push(AppRoutes.profile));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(container.read(routerProvider).state.uri.path, AppRoutes.profile);
      expect(find.byType(AppErrorFallback), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(milliseconds: 200));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(container.read(routerProvider).state.uri.path, AppRoutes.profile);
      expect(find.byType(AppErrorFallback), findsNothing);
    });

    testWidgets('resume from background on the last tab stays on that tab', (
      WidgetTester tester,
    ) async {
      final ProviderContainer container = await _pumpApp(
        tester,
        user: _account,
        savedTab: 2,
      );
      expect(container.read(routerProvider).state.uri.path, AppRoutes.library);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(milliseconds: 200));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(container.read(routerProvider).state.uri.path, AppRoutes.library);
      expect(find.byType(AppErrorFallback), findsNothing);
    });
  });
}
