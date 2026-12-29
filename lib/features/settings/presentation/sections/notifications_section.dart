import 'dart:async';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/notifications/data/notification_settings_controller.dart';
import 'package:anilord/features/notifications/data/notification_settings_shortcut.dart';
import 'package:anilord/features/notifications/domain/notification_preferences.dart';
import 'package:anilord/features/settings/presentation/widgets/settings_group.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class NotificationsSection extends ConsumerWidget {
  const NotificationsSection({super.key});

  Future<void> _toggle(
    BuildContext context,
    Future<bool> Function() action,
  ) async {
    final bool applied = await action();
    if (applied || !context.mounted) return;
    AppToast.warning(
      context,
      const ToastMessage(ToastKey.notificationsBlocked),
      actionLabel: ToastAction.openSettings,
      onAction: () => unawaited(openNotificationSettings()),
    );
  }

  String _time(BuildContext context, int minutes) {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
  }

  Future<void> _pickTime(
    BuildContext context,
    NotificationSettingsController controller,
    NotificationPreferences preferences, {
    required bool from,
  }) async {
    final int current = from
        ? preferences.quietFromMinutes
        : preferences.quietToMinutes;
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    final int minutes = picked.hour * 60 + picked.minute;
    if (from) {
      await controller.setQuietFrom(minutes);
    } else {
      await controller.setQuietTo(minutes);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final NotificationPreferences prefs = ref.watch(
      notificationSettingsProvider,
    );
    final NotificationSettingsController controller = ref.read(
      notificationSettingsProvider.notifier,
    );

    return SettingsSection(
      title: l10n.settingsSectionNotifications,
      children: <Widget>[
        SettingsSwitchRow(
          icon: AppIcons.bell,
          title: l10n.settingsNewEpisodes,
          value: prefs.newEpisodes,
          onChanged: (bool value) =>
              _toggle(context, () => controller.setNewEpisodes(value)),
        ),
        SettingsSwitchRow(
          icon: AppIcons.bellRinging,
          title: l10n.settingsLibraryAlerts,
          value: prefs.libraryAlerts,
          onChanged: (bool value) =>
              _toggle(context, () => controller.setLibraryAlerts(value)),
        ),
        SettingsSwitchRow(
          icon: AppIcons.arrowCircleDown,
          title: l10n.updateRemindersToggle,
          value: prefs.updateReminders,
          onChanged: (bool value) =>
              _toggle(context, () => controller.setUpdateReminders(value)),
        ),
        SettingsSwitchRow(
          icon: AppIcons.moon,
          title: l10n.settingsQuietHours,
          value: prefs.quietHours,
          onChanged: (bool value) =>
              _toggle(context, () => controller.setQuietHours(value)),
        ),
        if (prefs.quietHours) ...<Widget>[
          SettingsRow(
            icon: AppIcons.clock,
            title: l10n.settingsQuietFrom,
            value: _time(context, prefs.quietFromMinutes),
            onTap: () => _pickTime(context, controller, prefs, from: true),
          ),
          SettingsRow(
            icon: AppIcons.clock,
            title: l10n.settingsQuietTo,
            value: _time(context, prefs.quietToMinutes),
            onTap: () => _pickTime(context, controller, prefs, from: false),
          ),
        ],
      ],
    );
  }
}
