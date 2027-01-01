import 'dart:async';

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/domain/auth_failure.dart';
import 'package:anilord/features/auth/domain/auth_repository.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/auth/presentation/auth_failure_text.dart';
import 'package:anilord/features/auth/presentation/auth_validators.dart';
import 'package:anilord/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// The verification screen: the address, a 60-second resend countdown, the
/// mail app, a silent check every four seconds, a new address and sign-out.
/// The router keeps the app unreachable until the address is verified.
class EmailVerificationScreen extends ConsumerStatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  ConsumerState<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState
    extends ConsumerState<EmailVerificationScreen> {
  static const int _resendSeconds = 60;
  static const Duration _autoCheckEvery = Duration(seconds: 4);

  Timer? _countdown;
  Timer? _autoCheck;
  int _secondsLeft = 0;
  bool _busy = false;
  bool _sent = false;
  bool _sending = false;
  String? _sendError;
  bool _autoSendHandled = false;

  /// The last answer of the check, and the retry gate after a failed one.
  bool _checking = false;
  EmailVerificationCheck? _result;
  int _shake = 0;
  Timer? _retry;
  int _retrySeconds = 0;

  @override
  void initState() {
    super.initState();
    _autoCheck = Timer.periodic(_autoCheckEvery, (_) => _check(quiet: true));
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_ensureSent()));
  }

  /// The repository stores the last successful send per uid (the same key its
  /// cooldown reads). No key means the first mail never arrived on the server,
  /// so send it once now instead of claiming it was sent.
  static String _sentKey(String uid) => 'auth.lastVerificationSent.$uid';

  Future<DateTime?> _lastSentAt() async {
    final String? uid = ref.read(authControllerProvider).asData?.value?.id;
    if (uid == null || uid.isEmpty) return null;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final int ms = prefs.getInt(_sentKey(uid)) ?? 0;
      if (ms > 0) return DateTime.fromMillisecondsSinceEpoch(ms);
    } catch (_) {
      // Preferences unavailable: behave as if no mail was recorded.
    }
    return null;
  }

  Future<void> _ensureSent() async {
    if (_autoSendHandled) return;
    _autoSendHandled = true;
    final DateTime? last = await _lastSentAt();
    if (!mounted) return;
    if (last != null) {
      final int elapsed = DateTime.now().difference(last).inSeconds;
      setState(() => _sent = true);
      final int left = _resendSeconds - elapsed;
      if (left > 0) _startCountdown(seconds: left);
      return;
    }
    await _send(auto: true);
  }

  @override
  void dispose() {
    _countdown?.cancel();
    _autoCheck?.cancel();
    _retry?.cancel();
    super.dispose();
  }

  /// A short wait before the next manual attempt after the network failed, so
  /// a rate-limited server is not hammered by repeated taps.
  void _startRetryGate() {
    _retry?.cancel();
    setState(() => _retrySeconds = 5);
    _retry = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) return;
      setState(() => _retrySeconds = _retrySeconds - 1);
      if (_retrySeconds <= 0) timer.cancel();
    });
  }

  void _startCountdown({int? seconds}) {
    _countdown?.cancel();
    final int start = (seconds ?? _resendSeconds).clamp(1, _resendSeconds);
    setState(() => _secondsLeft = start);
    _countdown = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _secondsLeft = _secondsLeft - 1);
      if (_secondsLeft <= 0) timer.cancel();
    });
  }

  Future<void> _resend() => _send(auto: false);

  Future<void> _send({required bool auto}) async {
    if (_sending) return;
    if (!auto && _secondsLeft > 0) return;
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).sendEmailVerification();
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sent = true;
        _sendError = null;
      });
      if (!auto) {
        AppToast.success(
          context,
          const ToastMessage(ToastKey.emailVerificationSent),
        );
      }
      _startCountdown();
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      // The 60-second gate firing means a mail did go out recently.
      if (failure is AuthTooManyRequestsFailure) {
        final DateTime? last = await _lastSentAt();
        if (!mounted) return;
        if (last != null) {
          final int elapsed = DateTime.now().difference(last).inSeconds;
          setState(() {
            _sending = false;
            _sent = true;
            _sendError = null;
          });
          final int left = _resendSeconds - elapsed;
          if (left > 0) _startCountdown(seconds: left);
          return;
        }
      }
      final AppLocalizations l10n = AppLocalizations.of(context);
      final String reason = authFailureMessage(
        l10n,
        failure,
        numbers: appNumbersOf(context),
      );
      setState(() {
        _sending = false;
        _sent = false;
        _sendError = reason.isEmpty ? l10n.authErrorUnknown : reason;
      });
      if (!auto) {
        showAuthMessage(
          context,
          authFailureToast(failure, numbers: appNumbersOf(context)),
        );
      }
    } on Object {
      if (!mounted) return;
      final String reason = AppLocalizations.of(context).authErrorUnknown;
      setState(() {
        _sending = false;
        _sent = false;
        _sendError = reason;
      });
      if (!auto) {
        showAuthMessage(context, const ToastMessage(ToastKey.errorUnknown));
      }
    }
  }

  Future<void> _check({bool quiet = false}) async {
    if (_checking || _retrySeconds > 0 || _sending) return;
    if (mounted) setState(() => _checking = true);
    EmailVerificationCheck result;
    try {
      result = await ref
          .read(authControllerProvider.notifier)
          .checkEmailVerified();
    } on Object {
      result = EmailVerificationCheck.unreachable;
    }
    if (!mounted) return;
    if (result == EmailVerificationCheck.verified) {
      _autoCheck?.cancel();
      _retry?.cancel();
      setState(() {
        _checking = false;
        _result = result;
      });
      AppToast.success(context, const ToastMessage(ToastKey.emailVerified));
      // The auth state change triggers the router redirect to the app. A
      // second context.go here raced that redirect and threw on the disposed
      // screen, which closed the app.
      return;
    }
    setState(() {
      _checking = false;
      _result = result;
      // A quiet poll never makes the message jump; a tap does.
      if (!quiet && result == EmailVerificationCheck.pending) _shake++;
    });
    // A failed reload is logged by the repository; a plain `pending` is not a
    // failure and does not belong in the diagnostics log.
    if (result == EmailVerificationCheck.unreachable) _startRetryGate();
  }

  Future<void> _openMail() async {
    try {
      final bool opened = await launchUrl(
        Uri(scheme: 'mailto'),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        showAuthMessage(context, const ToastMessage(ToastKey.errorUnknown));
      }
    } catch (_) {
      if (mounted) {
        showAuthMessage(context, const ToastMessage(ToastKey.errorUnknown));
      }
    }
  }

  Future<void> _changeEmail() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? email = await AppSheets.raw<String>(
      context,
      builder: (BuildContext context) => _NewEmailSheet(l10n: l10n),
    );
    if (email == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .verifyBeforeUpdateEmail(email);
      if (!mounted) return;
      AppToast.success(
        context,
        const ToastMessage(ToastKey.emailVerificationSent),
      );
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      showAuthMessage(
        context,
        authFailureToast(failure, numbers: appNumbersOf(context)),
      );
    } on Object {
      if (mounted) {
        showAuthMessage(context, const ToastMessage(ToastKey.errorUnknown));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    await ref.read(authControllerProvider.notifier).signOut();
    if (mounted) context.go(AppRoutes.signIn);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppUser? user = ref.watch(authControllerProvider).asData?.value;

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SizedBox(height: AppSpacing.xxl),
              Icon(AppIcons.envelopeSimple, size: 64, color: scheme.primary),
              const SizedBox(height: AppSpacing.lg),
              Text(
                l10n.emailVerificationTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.emailVerificationBody(user?.email ?? ''),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSpacing.sm),
                child: _sending
                    ? Row(
                        key: const ValueKey<String>('verification-send-status'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: scheme.primary,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              l10n.emailVerificationSending,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Text(
                        _sent
                            ? l10n.emailVerificationSent
                            : (_sendError ?? l10n.emailVerificationNotSent),
                        key: const ValueKey<String>('verification-send-status'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _sent
                              ? scheme.primary
                              : (_sendError != null
                                    ? scheme.error
                                    : scheme.onSurfaceVariant),
                        ),
                      ),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: _busy ? null : _openMail,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadii.pillShape,
                  ),
                  textStyle: theme.textTheme.labelLarge,
                ),
                child: Text(l10n.emailVerificationOpenMail),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                key: const ValueKey<String>('verification-check'),
                onPressed:
                    _busy || _checking || _sending || _retrySeconds > 0
                    ? null
                    : _check,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadii.pillShape,
                  ),
                  textStyle: theme.textTheme.labelLarge,
                ),
                child: _checking
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Flexible(
                            child: Text(
                              l10n.emailVerificationWaiting,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        _retrySeconds > 0
                            ? l10n.emailVerificationRetryIn(_retrySeconds)
                            : l10n.emailVerificationCheckNow,
                      ),
              ),
              if (_result != null && _result != EmailVerificationCheck.verified)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: AppSpacing.sm),
                  child:
                      Text(
                            _result == EmailVerificationCheck.pending
                                ? l10n.emailVerificationPending
                                : l10n.emailVerificationOffline,
                            key: const ValueKey<String>('verification-notice'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: _result == EmailVerificationCheck.pending
                                  ? scheme.onSurfaceVariant
                                  : scheme.error,
                            ),
                          )
                          .animate(key: ValueKey<int>(_shake))
                          .shake(
                            hz: 3.5,
                            duration: const Duration(milliseconds: 320),
                          ),
                ),
              const SizedBox(height: AppSpacing.md),
              TextButton(
                onPressed: _busy || _sending || _secondsLeft > 0
                    ? null
                    : _resend,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  textStyle: theme.textTheme.labelMedium,
                ),
                child: Text(
                  _secondsLeft > 0
                      ? l10n.emailVerificationResendIn(_secondsLeft)
                      : l10n.emailVerificationResend,
                ),
              ),
              TextButton(
                onPressed: _busy ? null : _changeEmail,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  textStyle: theme.textTheme.labelMedium,
                ),
                child: Text(l10n.emailVerificationChangeEmail),
              ),
              const SizedBox(height: AppSpacing.xl),
              TextButton(
                onPressed: _busy ? null : _signOut,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  foregroundColor: scheme.onSurfaceVariant,
                  textStyle: theme.textTheme.labelMedium,
                ),
                child: Text(l10n.signOutAction),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks for the replacement address before Firebase's verify-before-update
/// flow sends its link.
class _NewEmailSheet extends StatefulWidget {
  const _NewEmailSheet({required this.l10n});

  final AppLocalizations l10n;

  @override
  State<_NewEmailSheet> createState() => _NewEmailSheetState();
}

class _NewEmailSheetState extends State<_NewEmailSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    Navigator.of(context).pop(_email.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppLocalizations l10n = widget.l10n;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.emailChangeTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            AuthTextField(
              controller: _email,
              label: l10n.emailVerificationNewEmail,
              icon: AppIcons.envelopeSimple,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autofillHints: const <String>[AutofillHints.email],
              validator: (String? value) => validateEmail(l10n, value),
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadii.pillShape,
                ),
                textStyle: theme.textTheme.labelLarge,
              ),
              child: Text(l10n.sendAction),
            ),
          ],
        ),
      ),
    );
  }
}
