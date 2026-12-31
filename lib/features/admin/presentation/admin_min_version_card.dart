import 'dart:async';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:anilord/core/updates/update_logic.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/settings/data/app_update_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Overview card for the forced-update floor stored in config/app.
class AdminMinVersionCard extends ConsumerStatefulWidget {
  const AdminMinVersionCard({super.key});

  @override
  ConsumerState<AdminMinVersionCard> createState() =>
      _AdminMinVersionCardState();
}

class _AdminMinVersionCardState extends ConsumerState<AdminMinVersionCard> {
  bool _loading = false;

  Future<List<AppRelease>> _loadReleases() async {
    final List<AppRelease> cached = UpdateCenter.instance.state.value.releases;
    List<AppRelease> fetched = const <AppRelease>[];
    try {
      fetched = await AppUpdateService.instance.releases();
    } on Object {
      fetched = const <AppRelease>[];
    }
    return mergeReleaseCache(cached, fetched);
  }

  Future<void> _choose() async {
    if (_loading) return;
    final AppUser? actor = ref.read(authControllerProvider).asData?.value;
    if (actor == null || actor.isGuest) return;
    setState(() => _loading = true);
    final List<AppRelease> releases = await _loadReleases();
    if (!mounted) return;
    setState(() => _loading = false);
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (releases.isEmpty) {
      AppToast.error(context, const ToastMessage(ToastKey.actionFailed));
      return;
    }
    // mergeReleaseCache sorts newest first, so this is the latest published
    // release; no floor newer than it can be chosen.
    final String latest = releases.first.version;
    String selected =
        ref.read(adminMinimumVersionProvider).asData?.value ?? '';
    if (selected.isNotEmpty &&
        compareAppVersions(selected, latest) > 0) {
      selected = '';
    }
    final bool? confirmed = await AppSheets.show<bool>(
      context,
      title: l10n.adminMinVersionChooseTitle,
      body: StatefulBuilder(
        builder: (BuildContext sheetContext, StateSetter setSheetState) {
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
                Text(
                  l10n.adminMinVersionLatestHint,
                  style: Theme.of(sheetContext).textTheme.bodySmall?.copyWith(
                    color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    ChoiceChip(
                      label: Text(l10n.adminMinVersionNone),
                      selected: selected.isEmpty,
                      onSelected: (_) => setSheetState(() => selected = ''),
                    ),
                    for (final AppRelease release in releases)
                      ChoiceChip(
                        label: Text(displayVersion(release.version)),
                        selected: selected == release.version,
                        onSelected:
                            compareAppVersions(release.version, latest) <= 0
                            ? (_) => setSheetState(
                                () => selected = release.version,
                              )
                            : null,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: l10n.confirmAction,
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (confirmed != true || !mounted) return;
    final bool? finalConfirm = await AppSheets.dialog<bool>(
      context,
      title: l10n.adminMinVersionConfirmTitle,
      message: selected.isEmpty
          ? l10n.adminMinVersionConfirmBodyNone
          : l10n.adminMinVersionConfirmBody(displayVersion(selected)),
      secondaryLabel: l10n.cancel,
      secondaryValue: false,
      primaryLabel: l10n.confirmAction,
      primaryValue: true,
      destructive: true,
    );
    if (finalConfirm != true || !mounted) return;
    try {
      await ref
          .read(adminServiceProvider)
          .setMinimumVersion(
            actor: actor,
            version: selected,
            latestPublishedVersion: latest,
          );
      ref.invalidate(adminMinimumVersionProvider);
      if (mounted) {
        AppToast.success(
          context,
          const ToastMessage(ToastKey.actionDone),
        );
      }
    } on Object {
      if (mounted) {
        AppToast.error(context, const ToastMessage(ToastKey.actionFailed));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool dark = theme.brightness == Brightness.dark;
    final AsyncValue<String> minimum = ref.watch(adminMinimumVersionProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow,
        borderRadius: AppRadii.largeShape,
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.16),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: AppRadii.mediumShape,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Icon(
                      AppIcons.arrowCircleDown,
                      size: 20,
                      color: scheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        l10n.adminMinVersionTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.adminMinVersionCurrent,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                minimum.when(
                  loading: () => const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  error: (Object error, StackTrace stack) => IconButton(
                    tooltip: l10n.retry,
                    onPressed: () => ref.invalidate(adminMinimumVersionProvider),
                    icon: const Icon(AppIcons.refresh),
                  ),
                  data: (String value) => Text(
                    value.isEmpty
                        ? l10n.adminMinVersionNone
                        : displayVersion(value),
                    textDirection: value.isEmpty ? null : TextDirection.ltr,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: l10n.adminMinVersionChoose,
              icon: AppIcons.arrowCircleDown,
              compact: true,
              variant: AppButtonVariant.secondary,
              loading: _loading,
              onPressed: minimum.isLoading || _loading
                  ? null
                  : () => unawaited(_choose()),
            ),
          ],
        ),
      ),
    );
  }
}
