import 'dart:convert';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_theme.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/account/data/consent_repository.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/domain/auth_failure.dart';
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
  String? lastUsername;
  String? lastDisplayName;
  String? lastCountry;
  String? throwNext;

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
    final String? next = throwNext;
    throwNext = null;
    if (next == 'taken') throw const AuthUsernameTakenFailure();
    if (next == 'network') throw const AuthNetworkFailure();
    completed++;
    lastUsername = username;
    lastDisplayName = displayName;
    lastCountry = countryCode;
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

  final List<String> accepted = <String>[];

  @override
  Future<void> accept(String uid) async {
    accepted.add(uid);
  }
}

Future<
  ({
    _FakeAuthController controller,
    _FakeConsentRepository consent,
    ValueNotifier<int> onCompletedCalls,
  })
>
_pumpSheet(
  WidgetTester tester, {
  required AppUser user,
  int draftStep = 3,
  bool withDraft = true,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final SharedPreferences prefs = await SharedPreferences.getInstance();
  if (withDraft) {
    await prefs.setString(
      'auth.completionDraft.${user.id}',
      jsonEncode(<String, Object?>{
        'username': 'tester',
        'displayName': 'Tester',
        'birthDate': DateTime(2000, 1, 1).toIso8601String(),
        'countryCode': 'SA',
        'step': draftStep,
      }),
    );
  }

  final _FakeAuthController controller = _FakeAuthController(user);
  final _FakeConsentRepository consent = _FakeConsentRepository();
  final ValueNotifier<int> onCompletedCalls = ValueNotifier<int>(0);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authControllerProvider.overrideWith(() => controller),
        consentRepositoryProvider.overrideWithValue(consent),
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
              return ProfileCompletionSheet(
                onCompleted: () => onCompletedCalls.value++,
              );
            },
          ),
        ),
      ),
    ),
  );
  // Wait for the controller future, then for the sheet to build.
  await tester.pump();
  await tester.pump();
  return (
    controller: controller,
    consent: consent,
    onCompletedCalls: onCompletedCalls,
  );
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
  final AppLocalizations l10n = lookupAppLocalizations(const Locale('ar'));

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Google account is told to accept, then finishes and records all', (
    WidgetTester tester,
  ) async {
    final result = await _pumpSheet(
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
    final _FakeAuthController controller = result.controller;

    // Pressing Finish without consent never submits silently: the box is
    // highlighted and the reason is shown.
    expect(tester.widget<FilledButton>(_finishButton).onPressed, isNotNull);
    await _tapFinish(tester);
    expect(controller.completed, 0);
    expect(
      find.byKey(const ValueKey<String>('completion-consent-error')),
      findsOneWidget,
    );

    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('completion-consent-error')),
      findsNothing,
    );

    await _tapFinish(tester);
    expect(controller.completed, 1);
    expect(controller.lastUsername, 'tester');
    expect(controller.lastDisplayName, 'Tester');
    expect(controller.lastCountry, 'SA');
    expect(result.consent.accepted, contains('google-user'));
    expect(result.onCompletedCalls.value, 1);
  });

  testWidgets('Email account finishes without a consent box', (
    WidgetTester tester,
  ) async {
    final result = await _pumpSheet(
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
    final _FakeAuthController controller = result.controller;

    expect(find.byType(Checkbox), findsNothing);
    expect(tester.widget<FilledButton>(_finishButton).onPressed, isNotNull);
    await _tapFinish(tester);

    expect(controller.completed, 1);
    expect(controller.lastUsername, 'tester');
    expect(result.onCompletedCalls.value, 1);
  });

  testWidgets('a saved draft restores the same step and its values', (
    WidgetTester tester,
  ) async {
    await _pumpSheet(
      tester,
      draftStep: 1,
      user: const AppUser(
        id: 'draft-user',
        displayName: 'Old Name',
        email: 'd@example.com',
        providers: <String>['email'],
        emailVerified: false,
        profileComplete: false,
      ),
    );
    expect(find.text(l10n.completionDisplayTitle), findsWidgets);
    final TextField field = tester.widget<TextField>(
      find.byType(TextField).first,
    );
    expect(field.controller?.text, 'Tester');
  });

  testWidgets('a network failure keeps the input and retry completes it', (
    WidgetTester tester,
  ) async {
    final result = await _pumpSheet(
      tester,
      user: const AppUser(
        id: 'retry-user',
        displayName: 'Retry User',
        email: 'r@example.com',
        providers: <String>['email'],
        emailVerified: false,
        profileComplete: false,
      ),
    );
    final _FakeAuthController controller = result.controller;
    controller.throwNext = 'network';

    await _tapFinish(tester);
    expect(controller.completed, 0);
    expect(
      find.byKey(const ValueKey<String>('completion-retry')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('completion-retry')));
    await tester.pump();
    await tester.pump();
    expect(controller.completed, 1);
    expect(controller.lastUsername, 'tester');
    expect(controller.lastDisplayName, 'Tester');
  });

  testWidgets('a handle taken at submit returns to the username step', (
    WidgetTester tester,
  ) async {
    final result = await _pumpSheet(
      tester,
      user: const AppUser(
        id: 'taken-user',
        displayName: 'Taken User',
        email: 't@example.com',
        providers: <String>['email'],
        emailVerified: false,
        profileComplete: false,
      ),
    );
    final _FakeAuthController controller = result.controller;
    controller.throwNext = 'taken';

    await _tapFinish(tester);
    expect(controller.completed, 0);
    expect(find.text(l10n.completionUsernameTitle), findsOneWidget);
    expect(find.text(l10n.authErrorUsernameTaken), findsOneWidget);
    // The draft now points at the username step with the other fields kept.
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? draft = prefs.getString('auth.completionDraft.taken-user');
    expect(draft, isNotNull);
    expect(draft, contains('"step":0'));
  });
}
