import 'dart:io';

import 'package:anilord/app.dart';
import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/session/firestore_cache.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/core/system/connectivity_status.dart';
import 'package:anilord/core/system/media_kit_bootstrap.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/core/widgets/app_error_fallback.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/splash/presentation/splash_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_auth_repository.dart';

const AppUser _admin = AppUser(
  id: 'admin1',
  displayName: 'Admin',
  username: 'admin1',
  email: 'admin@example.com',
  emailVerified: true,
  profileComplete: true,
);

class _Env {
  const _Env({
    required this.name,
    required this.size,
    required this.locale,
    required this.theme,
    required this.textScale,
  });

  final String name;
  final Size size;
  final String locale;
  final String theme;
  final String textScale;

  @override
  String toString() => name;
}

const List<_Env> _envs = <_Env>[
  _Env(
    name: 'small ar light large',
    size: Size(320, 568),
    locale: 'ar',
    theme: 'light',
    textScale: 'large',
  ),
  _Env(
    name: 'landscape en dark normal',
    size: Size(860, 400),
    locale: 'en',
    theme: 'dark',
    textScale: 'normal',
  ),
  _Env(
    name: 'tablet en black large',
    size: Size(800, 1280),
    locale: 'en',
    theme: 'black',
    textScale: 'large',
  ),
];

Future<ProviderContainer> _pumpApp(
  WidgetTester tester, {
  required _Env env,
  required List<FlutterErrorDetails> errors,
}) async {
  tester.view.physicalSize = env.size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(<String, Object>{
    StorageKeys.setupDone: true,
    StorageKeys.lastAuthKind: LastAuthKind.account,
    StorageKeys.lastTab: 0,
    StorageKeys.locale: env.locale,
    StorageKeys.themeMode: env.theme,
    StorageKeys.amoledBlack: env.theme == 'black',
    StorageKeys.textScale: env.textScale,
  });
  final SharedPreferences preferences = await SharedPreferences.getInstance();
  final FakeAuthRepository repository = FakeAuthRepository();
  addTearDown(repository.controller.close);

  final BackendBootstrap backend = BackendBootstrap(() async {});
  final ProviderContainer container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      backendBootstrapperProvider.overrideWithValue(backend),
      minimumStorageReadyProvider.overrideWithValue(Future<void>.value()),
      firestorePendingWipeProvider.overrideWithValue(() async {}),
      authRepositoryProvider.overrideWithValue(repository),
      offlineProvider.overrideWithValue(false),
      isAdminProvider.overrideWith((Ref ref) => Stream<bool>.value(true)),
    ],
  );
  addTearDown(container.dispose);

  final ErrorWidgetBuilder previousBuilder = ErrorWidget.builder;
  Future<void> pump() async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AnilordApp(),
      ),
    );
    await tester.pump();
    repository.emit(_admin);
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  ErrorWidget.builder = (FlutterErrorDetails details) {
    errors.add(details);
    return const AppErrorFallback();
  };
  try {
    await pump();
  } finally {
    ErrorWidget.builder = previousBuilder;
  }
  expect(find.byType(SplashScreen), findsNothing);
  return container;
}

Future<void> _visit(
  WidgetTester tester,
  ProviderContainer container,
  String location,
) async {
  final GoRouter router = container.read(routerProvider);
  router.go(location);
  for (int i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 160));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    MediaKitBootstrap.debugConfigure(initialize: () {});
    tempDir = await Directory.systemTemp.createTemp('anilord_diag_');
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

  final List<String> routes = <String>[
    AppRoutes.latest,
    AppRoutes.explore,
    AppRoutes.library,
    AppRoutes.settings,
    AppRoutes.privacy,
    AppRoutes.terms,
    AppRoutes.helpGuide,
    AppRoutes.helpFaq,
    AppRoutes.admins,
    AppRoutes.myReports,
    AppRoutes.adminPanel,
    AppRoutes.adminCannedReplies,
    '/admin/reports/r1',
    '/admin/users/u1',
    AppRoutes.whatsNew,
    AppRoutes.game,
    AppRoutes.gameBadges,
    AppRoutes.profile,
    AppRoutes.watchStats,
    AppRoutes.leaderboard,
    '/u/u1',
    AppRoutes.notifications,
    '/downloads',
    '/anime/garbage',
    '/watch/garbage',
    '/does-not-exist',
  ];

  testWidgets('every route opens without an error screen or exception', (
    WidgetTester tester,
  ) async {
    final List<String> failures = <String>[];
    final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
    final void Function(FlutterErrorDetails)? previousOnError =
        FlutterError.onError;
    FlutterError.onError = errors.add;
    try {
      for (final _Env env in _envs) {
        final ProviderContainer container = await _pumpApp(
          tester,
          env: env,
          errors: errors,
        );
        for (final String location in routes) {
          errors.clear();
          await _visit(tester, container, location);
          final bool fallback = find
              .byType(AppErrorFallback)
              .evaluate()
              .isNotEmpty;
          final Object? exception = tester.takeException();
          if (errors.isNotEmpty || fallback || exception != null) {
            for (final FlutterErrorDetails d in errors) {
              // ignore: avoid_print
              print('--- [${env.name}] $location ---\n$d');
            }
            failures.add(
              '[${env.name}] $location -> '
              '${errors.map((FlutterErrorDetails d) => d.exceptionAsString()).toSet().join(' | ')}'
              '${exception == null ? '' : ' | takeException: $exception'}'
              '${fallback ? ' | AppErrorFallback shown' : ''}',
            );
          }
        }
      }
    } finally {
      FlutterError.onError = previousOnError;
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('long screens scroll to the end without overflow or exception', (
    WidgetTester tester,
  ) async {
    final List<String> failures = <String>[];
    final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
    final void Function(FlutterErrorDetails)? previousOnError =
        FlutterError.onError;
    FlutterError.onError = errors.add;
    try {
      for (final _Env env in _envs) {
        final ProviderContainer container = await _pumpApp(
          tester,
          env: env,
          errors: errors,
        );
        final GoRouter router = container.read(routerProvider);
        for (final String location in <String>[
          AppRoutes.settings,
          AppRoutes.profile,
          AppRoutes.game,
        ]) {
          router.go(location);
          for (int i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 160));
          }
          for (int step = 0; step < 18; step++) {
            errors.clear();
            final Finder scrollable = find.byType(Scrollable);
            if (scrollable.evaluate().isEmpty) break;
            await tester.drag(
              scrollable.first,
              const Offset(0, -320),
              warnIfMissed: false,
            );
            await tester.pump(const Duration(milliseconds: 120));
            final Object? exception = tester.takeException();
            if (errors.isNotEmpty || exception != null) {
              failures.add(
                '[${env.name}] $location scroll $step -> '
                '${errors.map((FlutterErrorDetails d) => d.exceptionAsString()).toSet().join(' | ')}'
                '${exception == null ? '' : ' | takeException: $exception'}',
              );
            }
          }
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    } finally {
      FlutterError.onError = previousOnError;
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 4)));
}
