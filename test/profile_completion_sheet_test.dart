import 'dart:convert';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_theme.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/account/data/consent_repository.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/auth/presentation/profile_completion_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(this.user);

  final AppUser user;
  int completed = 0;

  @override
  Future<AppUser?> build() async => user;

  @override
  Future<AppUser> completeProfile({
    required String username,
    required String displayName,
    required DateTime birthDate,
    required String countryCode,
    String? avatarUrl,
  }) async {
    completed++;
    return user.copyWith(
      username: username,
      displayName: displayName,
      countryCode: countryCode,
      profileComplete: true,
    );
  }
}

class _FakeConsentRepository extends ConsentRepository {
  _FakeConsentRepository() : super(null);

  @override
  Future<void> accept(String uid) async {}
}

Future<_FakeAuthController> _pumpSheet(
  WidgetTester tester, {
  required AppUser user,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    'auth.completionDraft.${user.id}',
    jsonEncode(<String, Object?>{
      'username': 'tester',
      'displayName': 'Tester',
      'birthDate': DateTime(2000, 1, 1).toIso8601String(),
      'countryCode': 'SA',
      'step': 3,
    }),
  );

  final _FakeAuthController controller = _FakeAuthController(user);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authControllerProvider.overrideWith(() => controller),
        consentRepositoryProvider.overrideWithValue(_FakeConsentRepository()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('ar'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              final AsyncValue<AppUser?> auth = ref.watch(
                authControllerProvider,
              );
              if (!auth.hasValue) return const SizedBox.shrink();
              return const ProfileCompletionSheet();
            },
          ),
        ),
      ),
    ),
  );
  // Wait for the controller future, then for the sheet to build.
  await tester.pump();
  await tester.pump();
  return controller;
}

/// Looks up the completion button (the pinned primary button on the last step).
Finder get _finishButton => find.byType(FilledButton);

Future<void> _tapFinish(WidgetTester tester) async {
  await tester.tap(_finishButton);
  await tester.pump();
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Google account finishes after ticking the consent box', (
    WidgetTester tester,
  ) async {
    final _FakeAuthController controller = await _pumpSheet(
      tester,
      user: const AppUser(
        id: 'google-user',
        displayName: 'Google User',
        email: 'g@example.com',
        providers: <String>['google'],
        emailVerified: false,
        profileComplete: false,
      ),
    );

    // Unticked consent: the button is disabled and nothing is submitted.
    expect(tester.widget<FilledButton>(_finishButton).onPressed, isNull);
    await _tapFinish(tester);
    expect(controller.completed, 0);

    await tester.tap(find.byType(Checkbox));
    await tester.pump();

    expect(tester.widget<FilledButton>(_finishButton).onPressed, isNotNull);
    await _tapFinish(tester);

    expect(controller.completed, 1);
  });

  testWidgets('Email account finishes without a consent box', (
    WidgetTester tester,
  ) async {
    final _FakeAuthController controller = await _pumpSheet(
      tester,
      user: const AppUser(
        id: 'email-user',
        displayName: 'Email User',
        email: 'e@example.com',
        providers: <String>['email'],
        emailVerified: false,
        profileComplete: false,
      ),
    );

    expect(find.byType(Checkbox), findsNothing);
    expect(tester.widget<FilledButton>(_finishButton).onPressed, isNotNull);
    await _tapFinish(tester);

    expect(controller.completed, 1);
  });
}
