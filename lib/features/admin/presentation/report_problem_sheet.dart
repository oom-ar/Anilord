import 'dart:async';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/admin/data/admin_service.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/auth/presentation/username_rules.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

String reportReasonLabel(AppLocalizations l10n, UserReportReason reason) =>
    switch (reason) {
      UserReportReason.photo => l10n.reportReasonPhoto,
      UserReportReason.cover => l10n.reportReasonCover,
      UserReportReason.bio => l10n.reportReasonBio,
      UserReportReason.name => l10n.reportReasonName,
      UserReportReason.other => l10n.reportReasonOther,
    };

/// Form sent to one chosen admin. The admin can be fixed by the page that
/// opened the sheet, or chosen here when [allowAdminChoice] is true and more
/// than one admin exists.
class ReportProblemSheet extends ConsumerStatefulWidget {
  const ReportProblemSheet({
    this.targetAdminUid = '',
    this.targetAdminUsername = '',
    this.allowAdminChoice = false,
    this.initialType = UserReportType.account,
    this.initialReportedUsername = '',
    super.key,
  });

  final String targetAdminUid;
  final String targetAdminUsername;
  final bool allowAdminChoice;
  final UserReportType initialType;
  final String initialReportedUsername;

  @override
  ConsumerState<ReportProblemSheet> createState() => _ReportProblemSheetState();
}

enum _UsernameState { idle, checking, found, notFound }

class _ReportProblemSheetState extends ConsumerState<ReportProblemSheet> {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _reportedController = TextEditingController();
  final TextEditingController _durationController = TextEditingController();

  late UserReportType _type;
  ReportStartedSince _startedSince = ReportStartedSince.firstUse;
  UserReportReason? _reason = UserReportReason.other;
  _UsernameState _usernameState = _UsernameState.idle;
  String? _reportedUid;
  String _appVersion = '';
  bool _busy = false;
  Timer? _lookupTimer;
  late String _targetAdminUid;
  late String _targetAdminUsername;
  String? _selectedAdminUid;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _targetAdminUid = widget.targetAdminUid;
    _targetAdminUsername = widget.targetAdminUsername;
    final String initialName = normalizeUsername(widget.initialReportedUsername);
    if (initialName.isNotEmpty) {
      _reportedController.text = initialName;
      _usernameState = _UsernameState.checking;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_lookup(initialName));
      });
    }
    unawaited(_loadVersion());
  }

  Future<void> _loadVersion() async {
    String version = 'unknown';
    try {
      final PackageInfo info = await PackageInfo.fromPlatform();
      final String value = info.version.trim();
      if (value.isNotEmpty) version = value;
    } on Object {
      // A missing platform channel still leaves a valid version string.
    }
    if (mounted) setState(() => _appVersion = version);
  }

  @override
  void dispose() {
    _lookupTimer?.cancel();
    _textController.dispose();
    _reportedController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _toast(ToastKey key, {AppToastKind kind = AppToastKind.success}) {
    if (!mounted) return;
    AppToast.show(context, ToastMessage(key), kind: kind);
  }

  void _onReportedChanged(String raw) {
    _lookupTimer?.cancel();
    _reportedUid = null;
    final String name = normalizeUsername(raw);
    final AppUser user =
        ref.read(authControllerProvider).asData?.value ?? const AppUser.guest();
    if (name.isEmpty) {
      setState(() => _usernameState = _UsernameState.idle);
      return;
    }
    if (!isValidUsernameFormat(name) || name == user.username) {
      setState(() => _usernameState = _UsernameState.notFound);
      return;
    }
    setState(() => _usernameState = _UsernameState.checking);
    _lookupTimer = Timer(const Duration(milliseconds: 450), () {
      unawaited(_lookup(name));
    });
  }

  Future<void> _lookup(String name) async {
    try {
      final UsernameLookup result = await ref
          .read(adminServiceProvider)
          .lookupUsername(name);
      if (!mounted || normalizeUsername(_reportedController.text) != name) {
        return;
      }
      setState(() {
        _usernameState = result.found
            ? _UsernameState.found
            : _UsernameState.notFound;
        _reportedUid = result.found ? (result.uid ?? '') : null;
      });
    } on Object {
      if (!mounted || normalizeUsername(_reportedController.text) != name) {
        return;
      }
      setState(() {
        _usernameState = _UsernameState.notFound;
        _reportedUid = null;
      });
    }
  }

  Future<void> _submit(List<AdminAccount> admins) async {
    if (_busy) return;
    final AppUser user =
        ref.read(authControllerProvider).asData?.value ?? const AppUser.guest();
    if (user.isGuest) {
      _toast(ToastKey.reportSignIn, kind: AppToastKind.warning);
      return;
    }
    if (widget.allowAdminChoice && admins.isNotEmpty) {
      AdminAccount selected = admins.first;
      for (final AdminAccount admin in admins) {
        if (admin.uid == _selectedAdminUid) {
          selected = admin;
          break;
        }
      }
      _targetAdminUid = selected.uid;
      _targetAdminUsername = selected.username;
    }
    if (_targetAdminUid.isEmpty) return;
    final String text = _textController.text.trim();
    if (text.isEmpty) return;
    final String reportedName = normalizeUsername(_reportedController.text);
    if (_type == UserReportType.unethicalUser &&
        (_usernameState != _UsernameState.found ||
            _reportedUid == null ||
            reportedName.isEmpty)) {
      return;
    }
    if (_type == UserReportType.unethicalUser && reportedName == user.username) {
      return;
    }
    final String duration = _durationController.text.trim();
    if (_startedSince == ReportStartedSince.other && duration.isEmpty) return;
    if (_appVersion.isEmpty) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(adminServiceProvider)
          .submitReport(
            user: user,
            targetAdminUid: _targetAdminUid,
            targetAdminUsername: _targetAdminUsername,
            type: _type,
            text: text,
            reportedUsername: _type == UserReportType.unethicalUser
                ? reportedName
                : '',
            reportedUid: '',
            reason: _type == UserReportType.unethicalUser
                ? (_reason ?? UserReportReason.other).wireValue
                : '',
            appVersion: _appVersion,
            startedSince: _startedSince,
            startedDetails: _startedSince == ReportStartedSince.other
                ? duration
                : '',
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      AppToast.afterDismiss(
        const ToastMessage(ToastKey.reportSent),
        kind: AppToastKind.success,
      );
    } on ReportLimitException {
      _toast(ToastKey.reportLimit, kind: AppToastKind.warning);
    } on Object {
      _toast(ToastKey.reportFailed, kind: AppToastKind.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _typeLabel(AppLocalizations l10n, UserReportType type) =>
      switch (type) {
        UserReportType.account => l10n.reportTypeAccount,
        UserReportType.sync => l10n.reportTypeSync,
        UserReportType.unethicalUser => l10n.reportTypeUnethical,
        UserReportType.other => l10n.reportTypeOther,
      };

  String _startedLabel(AppLocalizations l10n, ReportStartedSince item) =>
      switch (item) {
        ReportStartedSince.firstUse => l10n.reportStartedFirstUse,
        ReportStartedSince.shortTime => l10n.reportStartedShort,
        ReportStartedSince.other => l10n.reportStartedOther,
      };

  bool _canSubmit(List<AdminAccount> admins) {
    if (_busy || _appVersion.isEmpty) return false;
    if (_textController.text.trim().isEmpty) return false;
    if (widget.allowAdminChoice &&
        admins.isEmpty &&
        _targetAdminUid.isEmpty) {
      return false;
    }
    if (_type == UserReportType.unethicalUser &&
        (_usernameState != _UsernameState.found ||
            _reportedUid == null ||
            _reportedController.text.trim().isEmpty)) {
      return false;
    }
    if (_startedSince == ReportStartedSince.other &&
        _durationController.text.trim().isEmpty) {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final List<AdminAccount> admins = widget.allowAdminChoice
        ? (ref.watch(adminAccountsProvider).asData?.value ??
              const <AdminAccount>[])
        : const <AdminAccount>[];
    if (widget.allowAdminChoice && admins.isNotEmpty) {
      AdminAccount selected = admins.first;
      if (_selectedAdminUid != null) {
        for (final AdminAccount admin in admins) {
          if (admin.uid == _selectedAdminUid) {
            selected = admin;
            break;
          }
        }
      }
      _selectedAdminUid = selected.uid;
      _targetAdminUid = selected.uid;
      _targetAdminUsername = selected.username;
    }
    final AdminAccount? selectedAdmin = _selected();
    final bool showAdminChooser = widget.allowAdminChoice && admins.length > 1;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (showAdminChooser) ...<Widget>[
            Text(
              l10n.reportAdminLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final AdminAccount admin in admins)
                  ChoiceChip(
                    label: Text(
                      admin.username.isEmpty
                          ? admin.displayName
                          : '@${admin.username}',
                      textDirection: TextDirection.ltr,
                    ),
                    selected: selectedAdmin?.uid == admin.uid,
                    onSelected: (_) => setState(() {
                      _selectedAdminUid = admin.uid;
                      _targetAdminUid = admin.uid;
                      _targetAdminUsername = admin.username;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ] else if (widget.targetAdminUsername.isNotEmpty &&
              !widget.allowAdminChoice)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                l10n.reportTarget(widget.targetAdminUsername),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          Text(
            l10n.reportTypeLabel,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final UserReportType type in UserReportType.values)
                ChoiceChip(
                  label: Text(_typeLabel(l10n, type)),
                  selected: _type == type,
                  onSelected: (_) => setState(() => _type = type),
                ),
            ],
          ),
          if (_type == UserReportType.unethicalUser) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _reportedController,
              enabled: !_busy,
              textDirection: TextDirection.ltr,
              onChanged: _onReportedChanged,
              inputFormatters: <TextInputFormatter>[
                LengthLimitingTextInputFormatter(21),
              ],
              decoration: InputDecoration(
                labelText: l10n.reportReportedUserLabel,
                hintText: l10n.reportUsernameHint,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(AppIcons.at, size: 18),
                suffixIcon: switch (_usernameState) {
                  _UsernameState.checking => const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                  _UsernameState.found => Icon(
                    AppIcons.checkCircleFill,
                    size: 18,
                    color: scheme.primary,
                  ),
                  _UsernameState.notFound => Icon(
                    AppIcons.xCircleFill,
                    size: 18,
                    color: scheme.error,
                  ),
                  _UsernameState.idle => null,
                },
                helperText: switch (_usernameState) {
                  _UsernameState.checking => l10n.reportUsernameChecking,
                  _UsernameState.found => l10n.reportUsernameFound,
                  _UsernameState.notFound => l10n.reportUsernameNotFound,
                  _UsernameState.idle => null,
                },
                helperStyle: theme.textTheme.bodySmall?.copyWith(
                  color: _usernameState == _UsernameState.notFound
                      ? scheme.error
                      : _usernameState == _UsernameState.found
                      ? scheme.primary
                      : null,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.reportReasonLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final UserReportReason reason in UserReportReason.values)
                  ChoiceChip(
                    label: Text(reportReasonLabel(l10n, reason)),
                    selected: _reason == reason,
                    onSelected: (_) => setState(() => _reason = reason),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.reportStartedSinceLabel,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final ReportStartedSince item in ReportStartedSince.values)
                ChoiceChip(
                  label: Text(_startedLabel(l10n, item)),
                  selected: _startedSince == item,
                  onSelected: (_) => setState(() => _startedSince = item),
                ),
            ],
          ),
          if (_startedSince == ReportStartedSince.other) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _durationController,
              maxLength: kReportDurationMaxLength,
              inputFormatters: <TextInputFormatter>[
                LengthLimitingTextInputFormatter(kReportDurationMaxLength),
              ],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.reportStartedDetailsLabel,
                hintText: l10n.reportStartedDetailsHint,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.reportTextLabel,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextField(
            controller: _textController,
            maxLines: 5,
            minLines: 3,
            maxLength: kReportTextMaxLength,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(kReportTextMaxLength),
            ],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: l10n.reportTextHint,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: <Widget>[
              Icon(AppIcons.info, size: 16, color: scheme.onSurfaceVariant),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(
                  '${l10n.reportAppVersionLabel}: $_appVersion',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.reportProblemSubmit,
            loading: _busy,
            onPressed: _canSubmit(admins) ? () => _submit(admins) : null,
          ),
        ],
      ),
    );
  }

  AdminAccount? _selected() {
    final List<AdminAccount> admins = widget.allowAdminChoice
        ? (ref.read(adminAccountsProvider).asData?.value ??
              const <AdminAccount>[])
        : const <AdminAccount>[];
    if (admins.isEmpty) return null;
    if (_selectedAdminUid != null) {
      for (final AdminAccount admin in admins) {
        if (admin.uid == _selectedAdminUid) return admin;
      }
    }
    return admins.first;
  }
}
