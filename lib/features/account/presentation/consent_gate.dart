import 'dart:async';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/features/account/data/consent_repository.dart';
import 'package:anilord/features/account/presentation/consent_agreement.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Existing accounts that have no consent record see the agreement once per
/// account check. New accounts accept it while registering or completing the
/// Google profile, before this gate can run for them.
class ConsentGate extends ConsumerStatefulWidget {
  const ConsentGate({super.key});

  @override
  ConsumerState<ConsentGate> createState() => _ConsentGateState();
}

class _ConsentGateState extends ConsumerState<ConsentGate> {
  String? _checkedUid;
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final AppUser? user = ref.watch(authControllerProvider).asData?.value;
    if (user == null ||
        user.isGuest ||
        !user.emailVerified ||
        !user.profileComplete) {
      return const SizedBox.shrink();
    }
    if (_checkedUid != user.id && !_open) {
      _checkedUid = user.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_check(user.id));
      });
    }
    return const SizedBox.shrink();
  }

  Future<void> _check(String uid) async {
    if (_open || !mounted) return;
    bool accepted;
    try {
      accepted = await ref.read(consentRepositoryProvider).hasCurrentConsent(uid);
    } on Object {
      // Offline: no consent is asked without an answer from the server.
      return;
    }
    if (accepted || !mounted || _open) return;
    _open = true;
    try {
      await AppSheets.centered<void>(
        context,
        dismissible: false,
        builder: (BuildContext dialogContext) => _ConsentDialog(uid: uid),
      );
    } finally {
      _open = false;
    }
  }
}

class _ConsentDialog extends ConsumerStatefulWidget {
  const _ConsentDialog({required this.uid});

  final String uid;

  @override
  ConsumerState<_ConsentDialog> createState() => _ConsentDialogState();
}

class _ConsentDialogState extends ConsumerState<_ConsentDialog> {
  bool _agreed = false;
  bool _busy = false;
  bool _failed = false;

  Future<void> _accept() async {
    if (_busy || !_agreed) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref.read(consentRepositoryProvider).accept(widget.uid);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l10n.consentDialogTitle,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.consentDialogBody,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ConsentAgreement(
            value: _agreed,
            enabled: !_busy,
            onChanged: (bool next) => setState(() {
              _agreed = next;
              _failed = false;
            }),
          ),
          if (_failed) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.consentSaveFailed,
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _busy || !_agreed ? null : _accept,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              shape: const RoundedRectangleBorder(
                borderRadius: AppRadii.pillShape,
              ),
            ),
            child: _busy
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.onPrimary,
                    ),
                  )
                : Text(l10n.consentAction),
          ),
        ],
      ),
    );
  }
}
