import 'package:anilord/core/constants/countries.dart';
import 'package:anilord/core/diagnostics/diagnostics_log.dart';
import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/system/connectivity_status.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_avatar.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/account/data/consent_repository.dart';
import 'package:anilord/features/account/presentation/consent_agreement.dart';
import 'package:anilord/features/auth/domain/account_state.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/domain/auth_failure.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/auth/presentation/auth_failure_text.dart';
import 'package:anilord/features/auth/presentation/auth_validators.dart';
import 'package:anilord/features/auth/presentation/username_rules.dart';
import 'package:anilord/features/auth/presentation/widgets/auth_buttons.dart';
import 'package:anilord/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:anilord/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:anilord/features/auth/presentation/widgets/birth_date_picker.dart';
import 'package:anilord/features/auth/presentation/widgets/country_picker.dart';
import 'package:anilord/features/auth/presentation/widgets/profile_photo.dart';
import 'package:anilord/features/auth/presentation/widgets/username_field.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The progressive registration and completion screen.
///
/// Email → password → confirm (the account is created here, quietly sending
/// the verification email) → display name → handle → photo → birth date →
/// country. Only the current step is active; finished ones collapse into
/// compact rows that can be tapped again.
class ProgressiveRegisterScreen extends ConsumerStatefulWidget {
  const ProgressiveRegisterScreen({
    super.key,
    this.resumeMode = false,
    this.googleMode = false,
    this.inSheet = false,
    this.onCompleted,
  });

  final bool resumeMode;
  final bool googleMode;

  /// Shown inside the non-dismissible completion sheet.
  final bool inSheet;

  /// Called instead of navigating when the profile is saved.
  final VoidCallback? onCompleted;

  @override
  ConsumerState<ProgressiveRegisterScreen> createState() =>
      _ProgressiveRegisterScreenState();
}

class _ProgressiveRegisterScreenState
    extends ConsumerState<ProgressiveRegisterScreen> {
  static const int _stepCount = 8;
  static const int _emailStep = 0;
  static const int _passwordStep = 1;
  static const int _confirmStep = 2;
  static const int _nameStep = 3;
  static const int _usernameStep = 4;
  static const int _photoStep = 5;
  static const int _birthStep = 6;
  static const int _countryStep = 7;

  int _step = 0;
  int _stepDirection = 1;
  bool _busy = false;
  bool _obscure = true;
  bool _googleMode = false;
  bool _accountCreated = false;
  bool _consent = false;
  bool _consentMissing = false;

  String _email = '';
  String? _emailError;
  String _password = '';
  String _displayName = '';
  String _username = '';
  String? _avatarDataUrl;
  String? _remoteAvatarUrl;
  int? _birthYear;
  int? _birthMonth;
  int? _birthDay;
  String? _countryCode;

  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _usernameCtrl = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _confirmFocus = FocusNode();
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _usernameFocus = FocusNode();
  final GlobalKey _activeKey = GlobalKey();
  final GlobalKey<UsernameFieldState> _usernameFieldKey =
      GlobalKey<UsernameFieldState>();
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // The register route belongs to this flow only while it is being filled
    // in. When the account completes, the central guard sends it to the app.
    RegistrationFlow.begin();
    _googleMode = widget.googleMode;
    final AppUser? user = ref.read(authControllerProvider).asData?.value;
    final bool signedIn = user != null && !user.isGuest;
    if (signedIn) {
      _email = user.email ?? '';
      _emailCtrl.text = _email;
      _displayName = user.displayName;
      _nameCtrl.text = _displayName;
      _username = user.username ?? '';
      _usernameCtrl.text = _username;
      if (user.avatarUrl != null && user.avatarUrl!.startsWith('data:image')) {
        _avatarDataUrl = user.avatarUrl;
      } else if (user.avatarUrl != null && user.avatarUrl!.startsWith('http')) {
        _remoteAvatarUrl = user.avatarUrl;
      }
      _countryCode = user.countryCode;
      _accountCreated = true;
      if (user.providers.contains('google')) _googleMode = true;
      _step = _firstMissingStep(user);
    } else {
      _step = _googleMode ? _nameStep : _emailStep;
    }
  }

  /// Google arrives with its account already made, so its flow counts only the
  /// profile steps it still has to fill.
  int get _visibleStepCount =>
      _googleMode ? _stepCount - _nameStep : _stepCount;

  int get _visibleStep => (_googleMode ? _step - _nameStep : _step) + 1;

  /// The first step the account is missing: the flow resumes there instead
  /// of restarting at the password.
  int _firstMissingStep(AppUser user) {
    int start = _nameStep;
    if (user.displayName.trim().length >= 2) start = _usernameStep;
    if ((user.username ?? '').trim().isNotEmpty) start = _photoStep;
    if (user.avatarUrl != null || user.age != null) start = _birthStep;
    if (user.age != null) start = _countryStep;
    // Every field is already there: stay on the last step instead of an
    // out-of-range step number.
    if (user.age != null && user.countryCode != null) return _countryStep;
    return start;
  }

  @override
  void dispose() {
    Future<void>.microtask(RegistrationFlow.end);
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    _nameFocus.dispose();
    _usernameFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _showError(ToastMessage message) {
    if (!mounted) return;
    showAuthMessage(context, message);
  }

  bool get _hasEntries =>
      _emailCtrl.text.isNotEmpty ||
      _passwordCtrl.text.isNotEmpty ||
      _confirmCtrl.text.isNotEmpty ||
      _nameCtrl.text.isNotEmpty ||
      _usernameCtrl.text.isNotEmpty ||
      _avatarDataUrl != null ||
      _birthYear != null ||
      _birthMonth != null ||
      _birthDay != null ||
      _countryCode != null;

  void _scrollToActive() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? active = _activeKey.currentContext;
      if (active == null) return;
      Scrollable.ensureVisible(
        active,
        duration: AppDurations.normal,
        curve: AppCurves.standard,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  void _goTo(int step) {
    if (step == _step) return;
    _stepDirection = step > _step ? 1 : -1;
    setState(() => _step = step);
    _scrollToActive();
    // Focus moves only after the step transition ends, so the keyboard stays
    // put while the new field fades and slides in.
    final int target = step;
    Future<void>.delayed(AppDurations.normal, () {
      if (!mounted || _step != target) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _step != target) return;
        _focusForStep(target)?.requestFocus();
      });
    });
  }

  FocusNode? _focusForStep(int step) {
    switch (step) {
      case _emailStep:
        return _emailFocus;
      case _passwordStep:
        return _passwordFocus;
      case _confirmStep:
        return _confirmFocus;
      case _nameStep:
        return _nameFocus;
      case _usernameStep:
        return _usernameFocus;
      default:
        return null;
    }
  }

  Future<void> _advance() async {
    if (_busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);

    switch (_step) {
      case _emailStep:
        final String? error = validateEmail(l10n, _emailCtrl.text);
        if (error != null) {
          _showError(const ToastMessage(ToastKey.fieldInvalidEmail));
          return;
        }
        _email = normalizeEmailAddress(_emailCtrl.text);
        _emailError = null;
        _goTo(_passwordStep);
      case _passwordStep:
        final String? error = validateStrongPassword(l10n, _passwordCtrl.text);
        if (error != null) {
          _showError(const ToastMessage(ToastKey.authWeakPassword));
          return;
        }
        _goTo(_confirmStep);
      case _confirmStep:
        final String password = _passwordCtrl.text;
        final String? error = validateStrongPassword(l10n, password);
        if (error != null) {
          _showError(const ToastMessage(ToastKey.authWeakPassword));
          return;
        }
        if (_confirmCtrl.text != password) {
          _showError(const ToastMessage(ToastKey.fieldPasswordMismatch));
          return;
        }
        _password = password;
        if (!_googleMode) {
          if (!_consent) {
            setState(() => _consentMissing = true);
            return;
          }
          await _createAccount(l10n);
          return;
        }
        _goTo(_nameStep);
      case _nameStep:
        final String? error = validateDisplayName(l10n, _nameCtrl.text);
        if (error != null) {
          _showError(const ToastMessage(ToastKey.fieldDisplayName));
          return;
        }
        _displayName = _nameCtrl.text.trim();
        _goTo(_usernameStep);
      case _usernameStep:
        final String typed = normalizeUsername(_usernameCtrl.text);
        if (!isValidUsername(typed) || _username != typed) {
          _showError(const ToastMessage(ToastKey.fieldUsername));
          return;
        }
        _username = typed;
        _goTo(_photoStep);
      case _photoStep:
        _goTo(_birthStep);
      case _birthStep:
        if (_birthYear == null) {
          _showError(const ToastMessage(ToastKey.fieldBirthDate));
          return;
        }
        if (!isOldEnough(_computeAge())) {
          _showError(const ToastMessage(ToastKey.authAgeRestricted));
          return;
        }
        _goTo(_countryStep);
      case _countryStep:
        if (_countryCode == null) {
          _showError(const ToastMessage(ToastKey.fieldCountry));
          return;
        }
        await _commitProfile(l10n);
    }
  }

  Future<void> _createAccount(AppLocalizations l10n) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .registerWithEmail(email: _email, password: _password);
      _accountCreated = true;
      // The consent record is best effort here: when it cannot be written,
      // the consent gate asks again once the profile is complete.
      try {
        final String? uid = ref.read(authControllerProvider).asData?.value?.id;
        if (uid != null) {
          await ref.read(consentRepositoryProvider).accept(uid);
        }
      } on Object {
        // Asked again by the consent gate.
      }
      // Send the verification email and wait for the real answer. A success
      // records the cooldown marker that the verify screen reads as «sent»;
      // a failure leaves no marker, so that screen sends it again once.
      try {
        await ref
            .read(authControllerProvider.notifier)
            .sendEmailVerification();
      } on AuthFailure catch (failure) {
        DiagnosticsLog.instance.event(
          'auth',
          'verification email failed: ${failure.runtimeType}',
        );
      } catch (error) {
        DiagnosticsLog.instance.error('auth', error);
      }
      if (!mounted) return;
      _goTo(_nameStep);
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      if (failure is AuthEmailInUseFailure) {
        // The address has an account: say so under the field, not in a toast.
        setState(() => _emailError = l10n.authEmailInUseSignIn);
        _goTo(_emailStep);
        return;
      }
      _showError(authFailureToast(failure, numbers: appNumbersOf(context)));
    } catch (_) {
      _showError(const ToastMessage(ToastKey.errorUnknown));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _commitProfile(AppLocalizations l10n) async {
    // The date and the country are written once and never again: ask first.
    if (!await confirmPermanentProfileFields(context) || !mounted) return;
    setState(() => _busy = true);
    final DateTime? birthDate = _birthDate();
    try {
      await ref
          .read(authControllerProvider.notifier)
          .completeProfile(
            displayName: _displayName,
            username: _username,
            birthDate: birthDate!,
            countryCode: _countryCode!,
            avatarUrl:
                _avatarDataUrl != null &&
                    _avatarDataUrl!.startsWith('data:image')
                ? _avatarDataUrl
                : null,
          );
      if (!mounted) return;
      if (widget.onCompleted != null) {
        widget.onCompleted!.call();
        return;
      }
      // The flow is done: clear the register route and hand the session to
      // the central redirect, so auth screens never stay in the back stack.
      RegistrationFlow.end();
      final AccountState next = accountStateOf(
        ref.read(authControllerProvider).asData?.value,
      );
      switch (next) {
        case AccountState.complete:
        case AccountState.guest:
          context.go(AppRoutes.latest);
        case AccountState.deletionPending:
          context.go(AppRoutes.deleting);
        case AccountState.profileUnknown:
          context.go(AppRoutes.profileUnknown);
        case AccountState.authenticatedUnverified:
          context.go(AppRoutes.verifyEmail);
        case AccountState.verifiedProfileIncomplete:
          context.go(AppRoutes.complete);
        case AccountState.signedOut:
          context.go(AppRoutes.signIn);
      }
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      _showError(authFailureToast(failure, numbers: appNumbersOf(context)));
      if (failure is AuthUsernameTakenFailure) {
        // Keep the other data; return to the handle step with «مأخوذ».
        _username = '';
        _goTo(_usernameStep);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _usernameFieldKey.currentState?.markTaken();
        });
      } else if (failure is AuthUsernameCooldownFailure) {
        _goTo(_usernameStep);
      }
      // A transient failure stays on this step; the button is the retry.
    } catch (_) {
      _showError(const ToastMessage(ToastKey.errorUnknown));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  DateTime? _birthDate() {
    if (_birthYear == null || _birthMonth == null || _birthDay == null) {
      return null;
    }
    return DateTime(_birthYear!, _birthMonth!, _birthDay!);
  }

  int _computeAge() {
    final DateTime? birthDate = _birthDate();
    if (birthDate == null) return 0;
    return ageFromBirthDate(birthDate);
  }

  Future<void> _pickPhoto() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final String? dataUrl = await pickProfilePhoto(context, l10n: l10n);
      if (dataUrl == null || !mounted) return;
      setState(() {
        _avatarDataUrl = dataUrl;
        _remoteAvatarUrl = null;
      });
    } on PhotoTooLargeException {
      _showError(const ToastMessage(ToastKey.photoTooLarge));
    } on Object {
      if (mounted) _showError(const ToastMessage(ToastKey.avatarPickFailed));
    }
  }

  Future<void> _pickBirthDate() async {
    final DateTime? chosen = await pickBirthDate(
      context,
      current: _birthDate(),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _birthYear = chosen.year;
      _birthMonth = chosen.month;
      _birthDay = chosen.day;
    });
  }

  Future<void> _pickCountry() async {
    final AppCountry? country = await pickCountry(
      context,
      current: _countryCode,
    );
    if (country == null || !mounted) return;
    setState(() => _countryCode = country.code);
  }

  Future<void> _signOut() async {
    await ref.read(authControllerProvider.notifier).signOut();
    if (!mounted) return;
    if (widget.inSheet) {
      Navigator.of(context).pop();
    } else {
      context.go(AppRoutes.signIn);
    }
  }

  /// Leaves the screen: a half-finished registration asks first.
  Future<void> _leave() async {
    if (widget.inSheet) {
      // The only exit inside the sheet is the small sign-out action.
      return;
    }
    if (!_accountCreated && !_hasEntries) {
      _goBackDestination();
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool? leave = await AppSheets.dialog<bool>(
      context,
      title: l10n.registerDiscardTitle,
      message: l10n.registerDiscardBody,
      secondaryLabel: l10n.cancel,
      secondaryValue: false,
      primaryLabel: l10n.discardAction,
      primaryValue: true,
      destructive: true,
    );
    if (leave != true || !mounted) return;
    _goBackDestination();
  }

  void _goBackDestination() {
    final AccountState state = accountStateOf(
      ref.read(authControllerProvider).asData?.value,
    );
    switch (state) {
      case AccountState.deletionPending:
        context.go(AppRoutes.deleting);
      case AccountState.profileUnknown:
        context.go(AppRoutes.profileUnknown);
      case AccountState.complete:
        context.go(AppRoutes.latest);
      case AccountState.authenticatedUnverified:
        context.go(AppRoutes.verifyEmail);
      case AccountState.verifiedProfileIncomplete:
        context.go(AppRoutes.complete);
      case AccountState.guest:
        // A guest opened this screen on purpose: go back to the page it came
        // from instead of dropping them on the first tab.
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.latest);
        }
      case AccountState.signedOut:
        context.go(AppRoutes.signIn);
    }
  }

  void _back() {
    final int floor = _googleMode && !_accountCreated ? _nameStep : _nameStep;
    if (_step > floor) {
      _goTo(_step - 1);
      return;
    }
    _leave();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool offline = ref.watch(offlineProvider);

    final List<Widget> content = <Widget>[
      if (widget.inSheet)
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: _busy ? null : _signOut,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              textStyle: theme.textTheme.labelSmall,
            ),
            child: Text(l10n.signOutAction),
          ),
        )
      else
        const SizedBox(height: AppSpacing.md),
      Text(
        widget.resumeMode || _accountCreated
            ? l10n.completeProfileTitle
            : l10n.registerTitle,
        style: theme.textTheme.headlineMedium,
      ),
      if (offline && !_accountCreated)
        Padding(
          padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
          child: Text(
            l10n.authOfflineNotice,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Row(
          children: <Widget>[
            Expanded(
              child: ClipRRect(
                borderRadius: AppRadii.pillShape,
                child: LinearProgressIndicator(
                  value: _visibleStep / _visibleStepCount,
                  minHeight: 3,
                  backgroundColor: scheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              appNumbersOf(context)
                  .text(l10n.stepOf(_visibleStep, _visibleStepCount)),
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      ..._completedRows(theme, scheme, l10n),
      KeyedSubtree(
        key: _activeKey,
        child: AnimatedSize(
          duration: AppDurations.normal,
          curve: AppCurves.standard,
          alignment: AlignmentDirectional.topCenter,
          child: AnimatedSwitcher(
            duration: AppDurations.normal,
            switchInCurve: AppCurves.standard,
            switchOutCurve: AppCurves.standard,
            layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
              alignment: AlignmentDirectional.topCenter,
              children: <Widget>[...previous, ?current],
            ),
            transitionBuilder: (Widget child, Animation<double> animation) {
              final bool rtl = Directionality.of(context) == TextDirection.rtl;
              final double dx =
                  _stepDirection * (rtl ? -1 : 1) * AppMotion.tabShift;
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: Offset(dx / 160, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              );
            },
            child: KeyedSubtree(
              key: ValueKey<int>(_step),
              child: _activeStep(theme, scheme, l10n),
            ),
          ),
        ),
      ),
      if (!widget.inSheet) ...<Widget>[
        const SizedBox(height: AppSpacing.xl),
        _primaryButton(l10n, offline),
        const SizedBox(height: AppSpacing.lg),
      ] else
        const SizedBox(height: AppSpacing.sm),
    ];

    final Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: content,
    );

    if (widget.inSheet) {
      // The sheet keeps its action pinned: the steps scroll behind it, so the
      // next button never leaves the screen while a field is being edited.
      return PopScope(
        canPop: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Flexible(
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: AutofillGroup(child: body),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppSheets.surfaceColor(theme),
                border: Border(
                  top: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.18),
                  ),
                ),
              ),
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: _primaryButton(l10n, offline),
              ),
            ),
          ],
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _leave();
      },
      child: AuthScaffold(
        showBack: true,
        onBack: _back,
        children: <Widget>[AutofillGroup(child: body)],
      ),
    );
  }

  Widget _primaryButton(AppLocalizations l10n, bool offline) {
    return AuthPrimaryButton(
      label: _step == _countryStep ? l10n.registerAction : l10n.authNext,
      loading: _busy,
      onPressed: _busy || (offline && !_accountCreated) ? null : _advance,
    );
  }

  List<Widget> _completedRows(
    ThemeData theme,
    ColorScheme scheme,
    AppLocalizations l10n,
  ) {
    final List<Widget> rows = <Widget>[];
    if (_step > _emailStep && !_googleMode) {
      rows.add(
        _row(theme, scheme, l10n.labelEmail, _email, () => _goTo(_emailStep)),
      );
    }
    if (_step > _passwordStep && !_googleMode) {
      rows.add(
        _row(
          theme,
          scheme,
          l10n.labelPassword,
          '••••••••',
          () => _goTo(_passwordStep),
        ),
      );
    }
    if (_step > _nameStep) {
      rows.add(
        _row(
          theme,
          scheme,
          l10n.labelDisplayName,
          _displayName,
          () => _goTo(_nameStep),
        ),
      );
    }
    if (_step > _usernameStep) {
      rows.add(
        _row(
          theme,
          scheme,
          l10n.labelUsername,
          '@$_username',
          () => _goTo(_usernameStep),
        ),
      );
    }
    if (_step > _photoStep) {
      rows.add(
        _row(
          theme,
          scheme,
          l10n.photoLabel,
          _avatarDataUrl == null && _remoteAvatarUrl != null
              ? '✓'
              : l10n.photoLabel,
          () => _goTo(_photoStep),
          trailing: _avatarDataUrl == null && _remoteAvatarUrl == null
              ? l10n.skipAction
              : null,
        ),
      );
    }
    if (_step > _birthStep) {
      rows.add(
        _row(
          theme,
          scheme,
          l10n.ageLabel,
          _birthDate() == null
              ? ''
              : appNumbersOf(context).text(formatBirthDate(l10n, _birthDate()!)),
          () => _goTo(_birthStep),
        ),
      );
    }
    if (rows.isNotEmpty) rows.add(const SizedBox(height: AppSpacing.sm));
    return rows;
  }

  Widget _row(
    ThemeData theme,
    ColorScheme scheme,
    String label,
    String value,
    VoidCallback onTap, {
    String? trailing,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.largeShape,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: <Widget>[
            Icon(AppIcons.checkCircle, size: 16, color: scheme.primary),
            const SizedBox(width: AppSpacing.xs),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            if (trailing != null)
              Text(
                trailing,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            Icon(
              AppIcons.pencilSimple,
              size: 14,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Widget _activeStep(
    ThemeData theme,
    ColorScheme scheme,
    AppLocalizations l10n,
  ) {
    switch (_step) {
      case _emailStep:
        return AuthTextField(
          controller: _emailCtrl,
          focusNode: _emailFocus,
          label: l10n.labelEmail,
          icon: AppIcons.envelopeSimple,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const <String>[AutofillHints.email],
          enabled: !_busy,
          nextFocus: _passwordFocus,
          errorText: _emailError,
          validator: (String? value) => validateEmail(l10n, value),
          onChanged: (_) {
            if (_emailError == null) {
              setState(() {});
            } else {
              setState(() => _emailError = null);
            }
          },
        );
      case _passwordStep:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AuthTextField(
              controller: _passwordCtrl,
              focusNode: _passwordFocus,
              label: l10n.labelPassword,
              icon: AppIcons.lockSimple,
              obscureText: _obscure,
              textInputAction: TextInputAction.next,
              autofillHints: const <String>[AutofillHints.newPassword],
              enabled: !_busy,
              nextFocus: _confirmFocus,
              visibilityLabel: l10n.passwordVisibility,
              onToggleVisibility: () => setState(() => _obscure = !_obscure),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            _passwordChecklist(theme, scheme, l10n, _passwordCtrl.text),
          ],
        );
      case _confirmStep:
        final bool consent = _consent;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AuthTextField(
              controller: _confirmCtrl,
              focusNode: _confirmFocus,
              label: l10n.labelConfirmPassword,
              icon: AppIcons.lockSimple,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              enabled: !_busy,
              visibilityLabel: l10n.passwordVisibility,
              onToggleVisibility: () => setState(() => _obscure = !_obscure),
              onFieldSubmitted: (_) => _advance(),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            ConsentAgreement(
              value: consent,
              enabled: !_busy,
              onChanged: (bool next) => setState(() {
                _consent = next;
                if (next) _consentMissing = false;
              }),
            ),
            if (_consentMissing)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
                child: Text(
                  l10n.consentRequiredMessage,
                  key: const ValueKey<String>('register-consent-error'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.error,
                  ),
                ),
              ),
          ],
        );
      case _nameStep:
        return AuthTextField(
          controller: _nameCtrl,
          focusNode: _nameFocus,
          label: l10n.labelDisplayName,
          icon: AppIcons.user,
          textInputAction: TextInputAction.next,
          autofillHints: const <String>[AutofillHints.name],
          enabled: !_busy,
          nextFocus: _usernameFocus,
          validator: (String? value) => validateDisplayName(l10n, value),
          onChanged: (_) => setState(() {}),
        );
      case _usernameStep:
        return UsernameField(
          key: _usernameFieldKey,
          controller: _usernameCtrl,
          focusNode: _usernameFocus,
          initialUsername: _username,
          displayNameHint: _displayName,
          enabled: !_busy,
          label: l10n.labelUsername,
          onStatusChanged: (String available) {
            if (available != _username) setState(() => _username = available);
          },
        );
      case _photoStep:
        final String? preview = _avatarDataUrl ?? _remoteAvatarUrl;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(child: AppAvatar(avatarUrl: preview, size: 96)),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pickPhoto,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadii.pillShape,
                ),
              ),
              icon: const Icon(AppIcons.imageSquare, size: 18),
              label: Text(l10n.photoChooseOptional),
            ),
            TextButton(
              onPressed: _busy ? null : () => _advance(),
              child: Text(l10n.skipAction),
            ),
          ],
        );
      case _birthStep:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            OutlinedButton(
              onPressed: _busy ? null : _pickBirthDate,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadii.pillShape,
                ),
              ),
              child: Text(
                _birthDate() == null
                    ? l10n.birthDateChoose
                    : appNumbersOf(context)
                          .text(formatBirthDate(l10n, _birthDate()!)),
              ),
            ),
            if (_birthYear != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  appNumbersOf(context).text(l10n.ageYears(_computeAge())),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        );
      case _countryStep:
      default:
        final AppCountry? country = countryByCode(_countryCode);
        final bool arabic =
            Localizations.localeOf(context).languageCode == 'ar';
        return OutlinedButton(
          onPressed: _busy ? null : _pickCountry,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadii.pillShape,
            ),
          ),
          child: Text(
            country == null
                ? l10n.labelCountry
                : '${country.flag}  ${country.name(arabic)}',
          ),
        );
    }
  }

  Widget _passwordChecklist(
    ThemeData theme,
    ColorScheme scheme,
    AppLocalizations l10n,
    String password,
  ) {
    final List<MapEntry<String, bool>> items = <MapEntry<String, bool>>[
      MapEntry<String, bool>(l10n.passwordRuleLength, password.length >= 8),
      MapEntry<String, bool>(
        l10n.passwordRuleLetter,
        RegExp('[A-Za-z]').hasMatch(password),
      ),
      MapEntry<String, bool>(
        l10n.passwordRuleNumber,
        RegExp('[0-9]').hasMatch(password),
      ),
      MapEntry<String, bool>(
        l10n.passwordRuleSymbol,
        RegExp('[^A-Za-z0-9]').hasMatch(password),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final MapEntry<String, bool> item in items)
          Row(
            children: <Widget>[
              Icon(
                item.value ? AppIcons.checkFill : AppIcons.circle,
                size: 14,
                color: item.value ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                item.key,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: item.value ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
