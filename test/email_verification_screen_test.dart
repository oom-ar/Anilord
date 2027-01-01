import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/domain/auth_failure.dart';
import 'package:anilord/features/auth/domain/auth_repository.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/auth/presentation/email_verification_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(
    this.result, {
    this.delay = Duration.zero,
    this.sendFails = false,
  });

  final EmailVerificationCheck result;
  final Duration delay;
  bool sendFails;
  int calls = 0;
  int sends = 0;

  @override
  Future<void> sendEmailVerification() async {
    sends++;
    verificationSend.value = const EmailVerificationSendState(
      EmailVerificationSendPhase.sending,
    );
    if (sendFails) {
      verificationSend.value = const EmailVerificationSendState(
        EmailVerificationSendPhase.failed,
        failure: AuthTransientFailure(),
      );
      throw const AuthTransientFailure();
    }
    verificationSend.value = const EmailVerificationSendState(
      EmailVerificationSendPhase.sent,
    );
  }

  @override
  Future<AppUser?> build() async => const AppUser(
    id: 'test',
    email: 'alice@example.com',
    displayName: 'Alice',
    isGuest: false,
    emailVerified: false,
    profileComplete: false,
  );

  @override
  Future<EmailVerificationCheck> checkEmailVerified() async {
    calls++;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return result;
  }
}

Future<_FakeAuthController> _pump(
  WidgetTester tester,
  EmailVerificationCheck result, {
  Duration delay = Duration.zero,
  bool sendFails = false,
  int? sentAtMs,
  SharedPreferences? prefs,
}) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  if (prefs == null) {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
  }
  if (sentAtMs != null) {
    await prefs.setInt('auth.lastVerificationSent.test', sentAtMs);
  }

  final _FakeAuthController controller = _FakeAuthController(
    result,
    delay: delay,
    sendFails: sendFails,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authControllerProvider.overrideWith(() => controller),
      ],
      child: const MaterialApp(
        locale: Locale('ar'),
        localizationsDelegates: <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: EmailVerificationScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  await tester.pump();
  return controller;
}

Finder get _button => find.byKey(const ValueKey<String>('verification-check'));

Finder get _resendButton =>
    find.byKey(const ValueKey<String>('verification-resend'));

Text _status(WidgetTester tester) => tester.widget<Text>(
  find.byKey(const ValueKey<String>('verification-send-status')),
);

Text _notice(WidgetTester tester) => tester.widget<Text>(
  find.byKey(const ValueKey<String>('verification-notice')),
);

void main() {
  final AppLocalizations l10n = lookupAppLocalizations(const Locale('ar'));

  testWidgets('an unverified address says so instead of staying silent', (
    WidgetTester tester,
  ) async {
    final _FakeAuthController controller = await _pump(
      tester,
      EmailVerificationCheck.pending,
    );

    expect(
      find.byKey(const ValueKey<String>('verification-notice')),
      findsNothing,
    );
    await tester.tap(_button);
    await tester.pump();
    await tester.pump();

    expect(controller.calls, 1);
    expect(_notice(tester).data, l10n.emailVerificationPending);
    // Nothing blocks the next attempt.
    expect(tester.widget<OutlinedButton>(_button).onPressed, isNotNull);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('a failed reload is an error with a retry gate', (
    WidgetTester tester,
  ) async {
    await _pump(tester, EmailVerificationCheck.unreachable);

    await tester.tap(_button);
    await tester.pump();
    await tester.pump();

    expect(_notice(tester).data, l10n.emailVerificationOffline);
    expect(tester.widget<OutlinedButton>(_button).onPressed, isNull);
    expect(find.text(l10n.emailVerificationRetryIn(5)), findsOneWidget);

    // The gate lifts on its own after the countdown.
    await tester.pump(const Duration(seconds: 5));
    expect(tester.widget<OutlinedButton>(_button).onPressed, isNotNull);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('the button spins while the check is running', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      EmailVerificationCheck.pending,
      delay: const Duration(seconds: 1),
    );
    await tester.tap(_button);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.widget<OutlinedButton>(_button).onPressed, isNull);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('an unsent address auto-sends once and says sent only on success', (
    WidgetTester tester,
  ) async {
    final _FakeAuthController controller = await _pump(
      tester,
      EmailVerificationCheck.pending,
    );

    expect(controller.sends, 1);
    expect(_status(tester).data, l10n.emailVerificationSentTo('alice@example.com'));
    expect(find.text(l10n.emailVerificationSpamHint), findsOneWidget);

    // The periodic checks never trigger another send.
    await tester.pump(const Duration(seconds: 8));
    expect(controller.sends, 1);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('a failed first send shows the reason and retry succeeds', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final _FakeAuthController controller = await _pump(
      tester,
      EmailVerificationCheck.pending,
      sendFails: true,
      prefs: prefs,
    );

    expect(controller.sends, 1);
    expect(_status(tester).data, l10n.authErrorTransient);
    expect(find.text(l10n.emailVerificationSpamHint), findsNothing);

    // The retry button is available and sends again.
    controller.sendFails = false;
    await tester.tap(_resendButton);
    await tester.pump();
    await tester.pump();
    expect(controller.sends, 2);
    expect(_status(tester).data, l10n.emailVerificationSentTo('alice@example.com'));
    expect(find.text(l10n.emailVerificationSpamHint), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('rapid taps run one check only', (WidgetTester tester) async {
    final _FakeAuthController controller = await _pump(
      tester,
      EmailVerificationCheck.pending,
      delay: const Duration(milliseconds: 800),
    );
    await tester.tap(_button);
    await tester.tap(_button, warnIfMissed: false);
    await tester.pump();
    expect(controller.calls, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(controller.calls, 1);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('a manual tap during an auto check is ignored', (
    WidgetTester tester,
  ) async {
    final _FakeAuthController controller = await _pump(
      tester,
      EmailVerificationCheck.pending,
      delay: const Duration(milliseconds: 800),
    );
    // The periodic auto-check fires at 4s and stays in flight.
    await tester.pump(const Duration(seconds: 4));
    expect(controller.calls, 1);
    expect(tester.widget<OutlinedButton>(_button).onPressed, isNull);
    await tester.tap(_button, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 900));
    expect(controller.calls, 1);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('a verified check stops timers and does not navigate twice', (
    WidgetTester tester,
  ) async {
    final _FakeAuthController controller = await _pump(
      tester,
      EmailVerificationCheck.verified,
      delay: const Duration(milliseconds: 300),
    );
    await tester.tap(_button);
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.calls, 1);
    expect(tester.takeException(), isNull);
    // The auto-check timer stopped: no further checks after transition.
    await tester.pump(const Duration(seconds: 9));
    expect(controller.calls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a persisted send keeps its 60s window and sends no duplicate', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final int tenSecondsAgo =
        DateTime.now().subtract(const Duration(seconds: 10)).millisecondsSinceEpoch;
    final _FakeAuthController controller = await _pump(
      tester,
      EmailVerificationCheck.pending,
      sentAtMs: tenSecondsAgo,
      prefs: prefs,
    );

    expect(controller.sends, 0);
    expect(_status(tester).data, l10n.emailVerificationSentTo('alice@example.com'));
    expect(tester.widget<TextButton>(_resendButton).onPressed, isNull);
    expect(find.textContaining(l10n.emailVerificationResendIn(50).split(' ').first), findsOneWidget);

    // Rebuilding the screen with the same prefs sends nothing either.
    final _FakeAuthController rebuilt = await _pump(
      tester,
      EmailVerificationCheck.pending,
      sentAtMs: tenSecondsAgo,
      prefs: prefs,
    );
    expect(rebuilt.sends, 0);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 400));
  });
}
