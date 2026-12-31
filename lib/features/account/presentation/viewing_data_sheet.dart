import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/account/data/viewing_data_wipe_repository.dart';
import 'package:anilord/features/account/domain/viewing_data.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/domain/auth_failure.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/auth/presentation/auth_failure_text.dart';
import 'package:anilord/features/profile/presentation/reauth_password_sheet.dart';
import 'package:anilord/features/sync/data/sync_providers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// «إدارة البيانات»: pick viewing-data kinds, confirm, re-authenticate, and
/// clear them from the cloud, this device and every other device.
class ViewingDataSheet extends ConsumerStatefulWidget {
  const ViewingDataSheet({super.key});

  @override
  ConsumerState<ViewingDataSheet> createState() => _ViewingDataSheetState();
}

class _ViewingDataSheetState extends ConsumerState<ViewingDataSheet> {
  final Set<ViewingDataKind> _selected = <ViewingDataKind>{};
  bool _busy = false;

  String _label(AppLocalizations l10n, ViewingDataKind kind) => switch (kind) {
    ViewingDataKind.progress => l10n.wipeProgressLabel,
    ViewingDataKind.library => l10n.wipeLibraryLabel,
    ViewingDataKind.stats => l10n.wipeStatsLabel,
  };

  ToastMessage _failure(Object error) {
    if (error is FirebaseException &&
        (error.code == 'unavailable' ||
            error.code == 'network-request-failed' ||
            error.code == 'deadline-exceeded')) {
      return const ToastMessage(ToastKey.errorOffline);
    }
    return const ToastMessage(ToastKey.errorUnknown);
  }

  Future<bool> _reauth() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppUser? user = ref.read(authControllerProvider).asData?.value;
    if (user == null || user.isGuest) return false;
    if (user.hasProvider('google')) {
      await ref
          .read(authControllerProvider.notifier)
          .reauthenticate(google: true);
      return true;
    }
    final String? password = await AppSheets.raw<String>(
      context,
      builder: (BuildContext sheetContext) => ReauthPasswordSheet(l10n: l10n),
    );
    if (password == null || password.isEmpty) return false;
    await ref
        .read(authControllerProvider.notifier)
        .reauthenticate(password: password);
    return true;
  }

  Future<void> _confirm() async {
    if (_busy || _selected.isEmpty) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String what = <String>[
      for (final ViewingDataKind kind in ViewingDataKind.values)
        if (_selected.contains(kind)) _label(l10n, kind),
    ].join(l10n.wipeListSeparator);
    final bool? confirmed = await AppSheets.dialog<bool>(
      context,
      title: l10n.wipeConfirmTitle,
      message: l10n.wipeConfirmBody(what),
      secondaryLabel: l10n.cancel,
      secondaryValue: false,
      primaryLabel: l10n.wipeConfirmAction,
      primaryValue: true,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    final String? uid = ref.read(authControllerProvider).asData?.value?.id;
    if (uid == null) return;
    setState(() => _busy = true);
    try {
      if (!await _reauth() || !mounted) return;
      await ref
          .read(viewingDataWipeRepositoryProvider)
          .wipe(uid, Set<ViewingDataKind>.of(_selected));
      // Clears this device's local copy and sync bookkeeping now; if this read
      // fails, the same marker is applied at the next sync run.
      try {
        await ref.read(syncServiceProvider).applyWipesNow(uid);
      } on Object {
        // Applied at the next sync run.
      }
      if (!mounted) return;
      AppToast.afterDismiss(
        const ToastMessage(ToastKey.wipeDone),
        kind: AppToastKind.success,
      );
      Navigator.of(context).pop();
    } on AuthFailure catch (failure) {
      if (mounted) {
        AppToast.show(
          context,
          authFailureToast(failure, numbers: appNumbersOf(context)),
          kind: AppToastKind.error,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        AppToast.show(context, _failure(error), kind: AppToastKind.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final ViewingDataKind kind in <ViewingDataKind>[
          ViewingDataKind.progress,
          ViewingDataKind.library,
          ViewingDataKind.stats,
        ])
          InkWell(
            onTap: _busy
                ? null
                : () => setState(() {
                    if (!_selected.remove(kind)) _selected.add(kind);
                  }),
            borderRadius: AppRadii.largeShape,
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                vertical: AppSpacing.xxs,
              ),
              child: Row(
                children: <Widget>[
                  Checkbox.adaptive(
                    value: _selected.contains(kind),
                    onChanged: _busy
                        ? null
                        : (bool? next) => setState(() {
                            if (next ?? false) {
                              _selected.add(kind);
                            } else {
                              _selected.remove(kind);
                            }
                          }),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      _label(l10n, kind),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        FilledButton(
          onPressed: _busy || _selected.isEmpty ? null : _confirm,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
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
                    color: scheme.onError,
                  ),
                )
              : Text(l10n.wipeConfirmAction),
        ),
      ],
    );
  }
}
