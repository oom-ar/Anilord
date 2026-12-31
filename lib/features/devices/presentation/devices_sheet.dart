import 'dart:async';

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/core/utils/relative_time.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/domain/auth_failure.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/auth/presentation/auth_failure_text.dart';
import 'package:anilord/features/devices/data/device_identity_store.dart';
import 'package:anilord/features/devices/data/devices_repository.dart';
import 'package:anilord/features/devices/domain/account_device.dart';
import 'package:anilord/features/profile/presentation/reauth_password_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum _DeviceAction { rename, details, signOut }

/// The floating «أجهزتي» sheet: the account's devices, with rename, details
/// and sign-out per device, and one action for all other devices.
class DevicesSheet extends ConsumerStatefulWidget {
  const DevicesSheet({super.key});

  @override
  ConsumerState<DevicesSheet> createState() => _DevicesSheetState();
}

class _DevicesSheetState extends ConsumerState<DevicesSheet> {
  bool _busy = false;
  int _retry = 0;

  String? get _uid =>
      ref.read(authControllerProvider).asData?.value?.id;

  String? get _thisDeviceId =>
      ref.read(sharedPreferencesProvider).getString(kDeviceIdKey);

  void _toast(ToastMessage message, {AppToastKind kind = AppToastKind.success}) {
    if (!mounted) return;
    AppToast.show(context, message, kind: kind);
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

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      _toast(
        authFailureToast(failure, numbers: appNumbersOf(context)),
        kind: AppToastKind.error,
      );
    } on Object {
      if (!mounted) return;
      _toast(
        const ToastMessage(ToastKey.errorUnknown),
        kind: AppToastKind.error,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openDevice(AccountDevice device, bool isThis) async {
    if (_busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _DeviceAction? action = await AppSheets.show<_DeviceAction>(
      context,
      title: device.name,
      body: Builder(
        builder: (BuildContext sheetContext) => Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _ActionRow(
              icon: AppIcons.pencilSimple,
              label: l10n.deviceRenameTitle,
              onTap: () => Navigator.of(sheetContext).pop(_DeviceAction.rename),
            ),
            _ActionRow(
              icon: AppIcons.info,
              label: l10n.deviceOptionsDetails,
              onTap: () =>
                  Navigator.of(sheetContext).pop(_DeviceAction.details),
            ),
            if (!device.signedOut)
              _ActionRow(
                icon: AppIcons.signOut,
                label: l10n.signOutAction,
                destructive: true,
                onTap: () =>
                    Navigator.of(sheetContext).pop(_DeviceAction.signOut),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _DeviceAction.rename:
        await _rename(device);
      case _DeviceAction.details:
        await _details(device);
      case _DeviceAction.signOut:
        if (isThis) {
          await _signOutThis();
        } else {
          await _signOutOther(device);
        }
    }
  }

  Future<void> _rename(AccountDevice device) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? name = await AppSheets.show<String>(
      context,
      title: l10n.deviceRenameTitle,
      body: _RenameDeviceForm(initial: device.name, l10n: l10n),
    );
    if (name == null || !mounted) return;
    final String? uid = _uid;
    if (uid == null) return;
    await _guard(() async {
      await ref
          .read(devicesRepositoryProvider)
          .rename(uid, device.id, name);
      if (device.id == _thisDeviceId) {
        await saveLocalDeviceName(ref.read(sharedPreferencesProvider), name);
      }
      _toast(const ToastMessage(ToastKey.deviceRenamed));
    });
  }

  Future<void> _details(AccountDevice device) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppNumbers numbers = appNumbersOf(context);
    final MaterialLocalizations material = MaterialLocalizations.of(context);
    String lastActive = l10n.deviceStatusSignedOut;
    if (!device.signedOut && device.lastActiveAt != null) {
      final DateTime local = device.lastActiveAt!.toLocal();
      lastActive = numbers.text(
        '${material.formatMediumDate(local)} • '
        '${material.formatTimeOfDay(TimeOfDay.fromDateTime(local))}',
      );
    }
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
    await AppSheets.show<void>(
      context,
      title: l10n.deviceDetailsTitle,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          row(l10n.deviceLabelName, device.name),
          row(l10n.deviceLabelPlatform, _platformLabel(l10n, device.platform)),
          row(l10n.deviceLabelVersion, device.appVersion),
          row(l10n.deviceLabelLastActive, lastActive),
          row(
            l10n.deviceLabelStatus,
            device.signedOut ? l10n.deviceStatusSignedOut : l10n.deviceStatusActive,
          ),
        ],
      ),
    );
  }

  Future<void> _signOutThis() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool? confirmed = await AppSheets.dialog<bool>(
      context,
      title: l10n.deviceSignOutTitle,
      message: l10n.deviceSignOutThisBody,
      secondaryLabel: l10n.cancel,
      secondaryValue: false,
      primaryLabel: l10n.signOutAction,
      primaryValue: true,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    final AuthController auth = ref.read(authControllerProvider.notifier);
    // Close the sheet before the router leaves the profile page.
    Navigator.of(context, rootNavigator: true).pop();
    await auth.signOut();
  }

  Future<void> _signOutOther(AccountDevice device) async {
    if (_busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool? confirmed = await AppSheets.dialog<bool>(
      context,
      title: l10n.deviceSignOutTitle,
      message: l10n.deviceSignOutOtherBody,
      secondaryLabel: l10n.cancel,
      secondaryValue: false,
      primaryLabel: l10n.signOutAction,
      primaryValue: true,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    final String? uid = _uid;
    if (uid == null) return;
    await _guard(() async {
      if (!await _reauth() || !mounted) return;
      await ref
          .read(devicesRepositoryProvider)
          .signOutDevice(uid, device.id);
      _toast(const ToastMessage(ToastKey.deviceSignedOut));
    });
  }

  Future<void> _signOutOthers() async {
    if (_busy) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool? confirmed = await AppSheets.dialog<bool>(
      context,
      title: l10n.deviceSignOutOthersTitle,
      message: l10n.deviceSignOutOthersBody,
      secondaryLabel: l10n.cancel,
      secondaryValue: false,
      primaryLabel: l10n.signOutAction,
      primaryValue: true,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    final String? uid = _uid;
    final String? thisId = _thisDeviceId;
    if (uid == null || thisId == null) return;
    await _guard(() async {
      if (!await _reauth() || !mounted) return;
      final int count = await ref
          .read(devicesRepositoryProvider)
          .signOutOtherDevices(uid, thisId);
      if (count == 0) {
        _toast(const ToastMessage(ToastKey.deviceSignedOut), kind: AppToastKind.info);
        return;
      }
      _toast(const ToastMessage(ToastKey.deviceSignOutRequested));
    });
  }

  String _platformLabel(AppLocalizations l10n, String platform) =>
      switch (platform) {
        'android' => l10n.devicePlatformAndroid,
        'ios' => l10n.devicePlatformIos,
        _ => l10n.devicePlatformOther,
      };

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? uid = ref.watch(authControllerProvider).asData?.value?.id;
    if (uid == null) return const SizedBox.shrink();
    final String? thisId = _thisDeviceId;
    final DateTime now = ref.watch(minuteTickProvider).asData?.value ?? DateTime.now();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        StreamBuilder<List<AccountDevice>>(
          key: ValueKey<int>(_retry),
          stream: ref.watch(devicesRepositoryProvider).watchAll(uid),
          builder: (
            BuildContext context,
            AsyncSnapshot<List<AccountDevice>> snapshot,
          ) {
            if (snapshot.hasError) {
              return Column(
                children: <Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    l10n.devicesLoadFailed,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _retry++),
                    child: Text(l10n.retry),
                  ),
                ],
              );
            }
            final List<AccountDevice>? devices = snapshot.data;
            if (devices == null) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (devices.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Text(
                  l10n.devicesEmpty,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final AccountDevice device in devices)
                  _DeviceRow(
                    device: device,
                    isThis: device.id == thisId,
                    platformLabel: _platformLabel(l10n, device.platform),
                    l10n: l10n,
                    now: now,
                    onTap: _busy
                        ? null
                        : () => unawaited(
                            _openDevice(device, device.id == thisId),
                          ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: _busy ? null : _signOutOthers,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            foregroundColor: scheme.error,
            side: BorderSide(color: scheme.error.withValues(alpha: 0.4)),
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadii.pillShape,
            ),
          ),
          icon: _busy
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.error,
                  ),
                )
              : const Icon(AppIcons.signOut, size: 18),
          label: Text(
            l10n.deviceSignOutOthers,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({
    required this.device,
    required this.isThis,
    required this.platformLabel,
    required this.l10n,
    required this.now,
    required this.onTap,
  });

  final AccountDevice device;
  final bool isThis;
  final String platformLabel;
  final AppLocalizations l10n;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String activity = device.signedOut
        ? l10n.deviceStatusSignedOut
        : device.lastActiveAt == null
        ? ''
        : relativeReleaseTime(
            context,
            l10n,
            device.lastActiveAt!.toLocal(),
            now,
            appNumbersOf(context),
          );
    final String subtitle = <String>[
      platformLabel,
      device.appVersion,
      if (activity.isNotEmpty) activity,
    ].join(' • ');
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.largeShape,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: <Widget>[
            Icon(
              AppIcons.devices,
              size: 22,
              color: device.signedOut ? scheme.onSurfaceVariant : scheme.primary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          device.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: device.signedOut
                                ? scheme.onSurfaceVariant
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                      if (isThis) ...<Widget>[
                        const SizedBox(width: AppSpacing.xs),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.14),
                            borderRadius: AppRadii.pillShape,
                          ),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: 2,
                            ),
                            child: Text(
                              l10n.deviceThisDevice,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(AppIcons.caretRight, size: 16, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Color color = destructive ? scheme.error : scheme.onSurface;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.largeShape,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: color),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(label, style: theme.textTheme.bodyLarge?.copyWith(color: color))),
          ],
        ),
      ),
    );
  }
}

class _RenameDeviceForm extends StatefulWidget {
  const _RenameDeviceForm({required this.initial, required this.l10n});

  final String initial;
  final AppLocalizations l10n;

  @override
  State<_RenameDeviceForm> createState() => _RenameDeviceFormState();
}

class _RenameDeviceFormState extends State<_RenameDeviceForm> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial,
  );
  final GlobalKey<FormState> _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final FormState? form = _form.currentState;
    if (form == null || !form.validate()) return;
    Navigator.of(context).pop(_name.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = widget.l10n;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextFormField(
              controller: _name,
              autofocus: true,
              maxLength: 60,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(labelText: l10n.deviceNameLabel),
              validator: (String? value) =>
                  (value == null || value.trim().isEmpty)
                  ? l10n.deviceRenameEmpty
                  : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadii.pillShape,
                ),
              ),
              child: Text(l10n.saveAction),
            ),
          ],
        ),
      ),
    );
  }
}
