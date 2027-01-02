import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/settings/adult_content.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/settings/presentation/widgets/settings_group.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// «المحتوى المعروض»: the +18 switch, in one group.
class ContentSection extends ConsumerWidget {
  const ContentSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool unlocked = ref.watch(adultUnlockedProvider);
    final bool enabled = ref.watch(adultContentEnabledProvider);

    return SettingsSection(
      title: l10n.settingsSectionContent,
      children: <Widget>[
        SettingsRow(
          icon: AppIcons.shieldChevron,
          title: l10n.adultContentTitle,
          subtitle: unlocked ? null : l10n.adultContentHint,
          trailing: unlocked
              ? Switch(
                  value: enabled,
                  onChanged: (bool value) => _toggleAdult(context, ref, value),
                )
              : Icon(
                  AppIcons.lockSimple,
                  size: 16,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
          onTap: unlocked
              ? () => _toggleAdult(context, ref, !enabled)
              : () =>
                    AppToast.info(context, const ToastMessage(ToastKey.adultLocked)),
        ),
      ],
    );
  }

  /// Turning it on asks once; turning it off is immediate.
  Future<void> _toggleAdult(
    BuildContext context,
    WidgetRef ref,
    bool value,
  ) async {
    if (!value) {
      await ref.read(adultContentPreferenceProvider.notifier).setEnabled(false);
      return;
    }
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool? confirmed = await AppSheets.dialog<bool>(
      context,
      title: l10n.adultConfirmTitle,
      message: l10n.adultConfirmBody,
      primaryLabel: l10n.confirmAction,
      primaryValue: true,
      secondaryLabel: l10n.cancel,
      secondaryValue: false,
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(adultContentPreferenceProvider.notifier).setEnabled(true);
  }
}
