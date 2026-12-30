import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/auth/domain/auth_failure.dart';
import 'package:material_ui/material_ui.dart';

/// The one friendly line shown for a failure.
String authFailureMessage(
  AppLocalizations l10n,
  AuthFailure failure, {
  AppNumbers? numbers,
}) => switch (failure) {
  AuthInvalidCredentialsFailure() => l10n.authErrorInvalidCredentials,
  AuthEmailInUseFailure() => l10n.authErrorEmailInUse,
  AuthUsernameTakenFailure() => l10n.authErrorUsernameTaken,
  AuthWeakPasswordFailure() => l10n.authErrorWeakPassword,
  AuthNetworkFailure() => l10n.authErrorNetwork,
  // Never confirm whether an address has an account.
  AuthUserNotFoundFailure() => l10n.authErrorInvalidCredentials,
  AuthUnknownFailure() => l10n.authErrorUnknown,
  AuthTransientFailure() => l10n.authErrorTransient,
  AuthGoogleSignInFailure() => l10n.authErrorGoogleSignIn,
  AuthGoogleConfigurationFailure() => l10n.authErrorGoogleConfig,
  AuthGoogleNetworkFailure() => l10n.authErrorGoogleNetwork,
  AuthGoogleMissingTokenFailure() => l10n.authErrorGoogleToken,
  // A cancelled flow is silent: the caller checks for it, and this string
  // is never shown.
  AuthGoogleCancelledFailure() => '',
  AuthUsernameCooldownFailure(nextAllowed: final DateTime next) =>
    l10n.authErrorUsernameCooldown(
      _formatDate(
        numbers ??
            AppNumbers(languageCode: l10n.localeName == 'en' ? 'en' : 'ar'),
        next,
      ),
    ),
  AuthDisplayNameCooldownFailure(nextAllowed: final DateTime next) =>
    l10n.authErrorDisplayNameCooldown(
      _formatDate(
        numbers ??
            AppNumbers(languageCode: l10n.localeName == 'en' ? 'en' : 'ar'),
        next,
      ),
    ),
  AuthAgeRestrictedFailure() => l10n.authErrorAgeRestricted,
  AuthAccountExistsWithDifferentCredentialFailure() =>
    l10n.authErrorDifferentCredential,
  AuthEmailNotVerifiedFailure() => l10n.authErrorEmailNotVerified,
  AuthPlayServicesFailure() => l10n.authErrorPlayServices,
  AuthTooManyRequestsFailure() => l10n.authErrorTooManyRequests,
  AuthOperationNotAllowedFailure() => l10n.authErrorOperationNotAllowed,
  AuthUserDisabledFailure() => l10n.authErrorUserDisabled,
  AuthRequiresRecentLoginFailure() => l10n.authErrorRequiresRecentLogin,
  AuthPermissionDeniedFailure() => l10n.authErrorPermissionDenied,
  AuthWrongPasswordFailure() => l10n.authErrorWrongPassword,
  AuthExpiredLinkFailure() => l10n.authErrorExpiredLink,
};

String _formatDate(AppNumbers numbers, DateTime date) {
  try {
    return numbers.date(date, pattern: 'yMd');
  } on Object {
    return numbers.text(date.toIso8601String().substring(0, 10));
  }
}

const String l10nLanguageCode = 'ar';

/// Maps a typed auth failure to one short toast message. Long explanations
/// stay on the form itself; technical detail goes to the diagnostics log.
ToastMessage authFailureToast(
  AuthFailure failure, {
  AppNumbers? numbers,
}) =>
    switch (failure) {
      AuthInvalidCredentialsFailure() ||
      AuthWrongPasswordFailure() => const ToastMessage(
        ToastKey.authWrongCredentials,
      ),
      AuthEmailInUseFailure() => const ToastMessage(ToastKey.authEmailInUse),
      AuthUsernameTakenFailure() => const ToastMessage(
        ToastKey.authUsernameTaken,
      ),
      AuthWeakPasswordFailure() => const ToastMessage(
        ToastKey.authWeakPassword,
      ),
      AuthNetworkFailure() ||
      AuthGoogleNetworkFailure() => const ToastMessage(ToastKey.errorOffline),
      AuthUserNotFoundFailure() => const ToastMessage(
        ToastKey.authWrongCredentials,
      ),
      AuthUnknownFailure() => const ToastMessage(ToastKey.errorUnknown),
      AuthTransientFailure() ||
      AuthTooManyRequestsFailure() => const ToastMessage(ToastKey.errorBusy),
      AuthGoogleSignInFailure() ||
      AuthGoogleConfigurationFailure() ||
      AuthGoogleMissingTokenFailure() => const ToastMessage(
        ToastKey.authSignInFailed,
      ),
      AuthGoogleCancelledFailure() => const ToastMessage(
        ToastKey.signInCancelled,
      ),
      AuthUsernameCooldownFailure(nextAllowed: final DateTime next) ||
      AuthDisplayNameCooldownFailure(nextAllowed: final DateTime next) =>
        ToastMessage(
          ToastKey.authCooldown,
          arg: _formatDate(
            numbers ?? const AppNumbers(languageCode: l10nLanguageCode),

            next,
          ),
        ),
      AuthAgeRestrictedFailure() => const ToastMessage(
        ToastKey.authAgeRestricted,
      ),
      AuthAccountExistsWithDifferentCredentialFailure() => const ToastMessage(
        ToastKey.authEmailFirst,
      ),
      AuthEmailNotVerifiedFailure() => const ToastMessage(
        ToastKey.authEmailNotVerified,
      ),
      AuthPlayServicesFailure() => const ToastMessage(
        ToastKey.authPlayServices,
      ),
      AuthOperationNotAllowedFailure() => const ToastMessage(
        ToastKey.authMethodUnavailable,
      ),
      AuthUserDisabledFailure() => const ToastMessage(
        ToastKey.authAccountDisabled,
      ),
      AuthRequiresRecentLoginFailure() => const ToastMessage(
        ToastKey.authSignInAgain,
      ),
      AuthPermissionDeniedFailure() => const ToastMessage(
        ToastKey.errorPermission,
      ),
      AuthExpiredLinkFailure() => const ToastMessage(ToastKey.errorUnknown),
    };

/// Shows a small floating error above the form, using the active theme.
void showAuthMessage(BuildContext context, ToastMessage message) {
  AppToast.error(context, message);
}
