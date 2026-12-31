import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_divider.dart';
import 'package:anilord/core/widgets/dock_inset.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/notifications/presentation/widgets/notification_bell.dart';
import 'package:anilord/features/settings/presentation/sections/about_section.dart';
import 'package:anilord/features/settings/presentation/sections/appearance_section.dart';
import 'package:anilord/features/settings/presentation/sections/content_section.dart';
import 'package:anilord/features/settings/presentation/sections/downloads_section.dart';
import 'package:anilord/features/settings/presentation/sections/help_section.dart';
import 'package:anilord/features/settings/presentation/sections/notifications_section.dart';
import 'package:anilord/features/settings/presentation/sections/player_section.dart';
import 'package:anilord/features/settings/presentation/sections/privacy_section.dart';
import 'package:anilord/features/settings/presentation/widgets/app_footer.dart';
import 'package:anilord/features/settings/presentation/widgets/profile_header.dart';
import 'package:anilord/features/watch_stats/presentation/watch_stats_quick_glance.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The settings tab: profile and stats first, then one list of sections —
/// appearance, player, downloads, content, notifications, help, privacy and
/// about. On a tablet the profile and stats become a left pane and the
/// sections scroll on the right.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isAdmin = ref.watch(isAdminProvider).value == true;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: <Widget>[
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool wide = constraints.maxWidth >= AppBreakpoints.tablet;
                return Align(
                  alignment: AlignmentDirectional.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppBreakpoints.desktop,
                    ),
                    child: wide
                        ? _TabletSettings(
                            availableHeight: constraints.maxHeight,
                          )
                        : _PhoneSettings(
                            availableHeight: constraints.maxHeight,
                          ),
                  ),
                );
              },
            ),
            const PositionedDirectional(
              top: 0,
              end: AppSpacing.sm,
              child: NotificationBell(),
            ),
            if (isAdmin)
              const PositionedDirectional(
                top: 0,
                start: AppSpacing.sm,
                child: _AdminBadgeButton(),
              ),
          ],
        ),
      ),
    );
  }
}

/// The sections in their fixed order, shared by both layouts. Each section
/// carries its own title, so there is no second heading above it.
const List<Widget> _sections = <Widget>[
  AppearanceSection(),
  PlayerSection(),
  DownloadsSection(),
  ContentSection(),
  NotificationsSection(),
  HelpSection(),
  PrivacySection(),
  AboutSection(),
  AppFooter(),
];

class _AdminBadgeButton extends ConsumerWidget {
  const _AdminBadgeButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int newReports = ref.watch(adminNewReportsCountProvider);
    return Tooltip(
      message: l10n.adminBadgeTooltip,
      child: Semantics(
        button: true,
        label: l10n.adminBadgeTooltip,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => context.push(AppRoutes.adminPanel),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: AdminPanelIcon(count: newReports, size: 26),
          ),
        ),
      ),
    );
  }
}

class _PhoneSettings extends StatelessWidget {
  const _PhoneSettings({required this.availableHeight});

  final double availableHeight;

  @override
  Widget build(BuildContext context) {
    return DockInsetBuilder(
      extra: AppSpacing.xl,
      builder: (BuildContext context, double bottom) {
        final List<Widget> children = <Widget>[
          ...const <Widget>[
            ProfileHeader(),
            SizedBox(height: AppSpacing.md),
            WatchStatsQuickGlance(),
            Padding(
              padding: EdgeInsetsDirectional.symmetric(vertical: AppSpacing.xl),
              child: AppDivider(),
            ),
          ],
          ..._sections,
        ];
        return ListView(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.xl,
            AppSpacing.md,
            bottom,
          ),
          children: children,
        );
      },
    );
  }
}

class _TabletSettings extends StatelessWidget {
  const _TabletSettings({required this.availableHeight});

  final double availableHeight;

  @override
  Widget build(BuildContext context) {
    return DockInsetBuilder(
      extra: AppSpacing.xl,
      builder: (BuildContext context, double bottom) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 300,
            child: ListView(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xl,
                AppSpacing.xl,
                AppSpacing.lg,
                bottom,
              ),
              children: const <Widget>[
                ProfileHeader(),
                SizedBox(height: AppSpacing.lg),
                WatchStatsQuickGlance(),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.lg,
                AppSpacing.xl + 40,
                AppSpacing.xl,
                bottom,
              ),
              children: _sections,
            ),
          ),
        ],
      ),
    );
  }
}
