import 'dart:async';

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/utils/relative_time.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:anilord/features/admin/presentation/admin_labels.dart';
import 'package:anilord/features/admin/presentation/admin_min_version_card.dart';
import 'package:anilord/features/admin/presentation/admin_posts_tab.dart';
import 'package:anilord/features/admin/presentation/my_reports_screen.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

AppUser? _actor(WidgetRef ref) {
  final AppUser? user = ref.read(authControllerProvider).asData?.value;
  if (user == null || user.isGuest) return null;
  return user;
}

void _errorToast(BuildContext context) {
  AppToast.error(context, const ToastMessage(ToastKey.errorUnknown));
}

void _successToast(BuildContext context, ToastKey key) {
  AppToast.show(context, ToastMessage(key), kind: AppToastKind.success);
}

/// The admin control panel, reachable only when admins/{uid} exists. Each
/// section is its own screen: overview, reports, users, posts, canned replies
/// and the audit log. On a tablet the sections sit in a side rail. The rules
/// protect every action, so hiding the entry is only a convenience.
class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  int _index = 0;

  List<_AdminSection> _sections(AppLocalizations l10n, int newReports) =>
      <_AdminSection>[
        _AdminSection(
          icon: AppIcons.chartBar,
          label: l10n.adminTabOverview,
          page: _OverviewPage(
            onOpenSection: (int index) => setState(() => _index = index),
          ),
        ),
        _AdminSection(
          icon: AppIcons.flag,
          label: l10n.adminTabReports,
          count: newReports,
          page: const _ReportsPage(),
        ),
        _AdminSection(
          icon: AppIcons.user,
          label: l10n.adminTabUsers,
          page: const _UsersPage(),
        ),
        _AdminSection(
          icon: AppIcons.fileText,
          label: l10n.adminTabPosts,
          page: const AdminPostsTab(),
        ),
        _AdminSection(
          icon: AppIcons.rows,
          label: l10n.adminTabReplies,
          page: const CannedRepliesScreen(embedded: true),
        ),
        _AdminSection(
          icon: AppIcons.listChecks,
          label: l10n.adminTabAudit,
          page: const _AuditPage(),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<bool> isAdmin = ref.watch(isAdminProvider);
    final int newReports = ref.watch(adminNewReportsCountProvider);
    final List<_AdminSection> sections = _sections(l10n, newReports);
    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.settings),
        ),
        title: Text(l10n.adminPanelTitle),
      ),
      body: isAdmin.when(
        loading: () => const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
        ),
        error: (Object error, StackTrace stack) => Center(
          child: AppEmptyState(
            icon: AppIcons.shieldCheck,
            message: l10n.adminOnlyMessage,
            actionLabel: l10n.retry,
            onAction: () => ref.invalidate(isAdminProvider),
          ),
        ),
        data: (bool allowed) {
          if (!allowed) {
            return Center(
              child: AppEmptyState(
                icon: AppIcons.lockSimple,
                message: l10n.adminOnlyMessage,
              ),
            );
          }
          return SafeArea(
            top: false,
            bottom: false,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool wide =
                    constraints.maxWidth >= 840 && constraints.maxHeight >= 560;
                if (wide) {
                  return Row(
                    children: <Widget>[
                      NavigationRail(
                        selectedIndex: _index,
                        onDestinationSelected: (int value) =>
                            setState(() => _index = value),
                        labelType: NavigationRailLabelType.all,
                        destinations: <NavigationRailDestination>[
                          for (final _AdminSection section in sections)
                            NavigationRailDestination(
                              icon: section.count > 0
                                  ? Badge.count(
                                      count: section.count,
                                      child: Icon(section.icon),
                                    )
                                  : Icon(section.icon),
                              label: Text(section.label),
                            ),
                        ],
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: sections[_index].page),
                    ],
                  );
                }
                return Column(
                  children: <Widget>[
                    SizedBox(
                      height: 52,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          AppSpacing.md,
                          AppSpacing.xs,
                          AppSpacing.md,
                          AppSpacing.xs,
                        ),
                        itemCount: sections.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppSpacing.xs),
                        itemBuilder: (BuildContext context, int i) {
                          final _AdminSection section = sections[i];
                          return ChoiceChip(
                            avatar: Icon(section.icon, size: 16),
                            label: Text(
                              section.count > 0
                                  ? '${section.label} (${section.count})'
                                  : section.label,
                            ),
                            selected: _index == i,
                            onSelected: (_) => setState(() => _index = i),
                          );
                        },
                      ),
                    ),
                    Expanded(child: sections[_index].page),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _AdminSection {
  const _AdminSection({
    required this.icon,
    required this.label,
    required this.page,
    this.count = 0,
  });

  final IconData icon;
  final String label;
  final Widget page;
  final int count;
}

// --------------------------------------------------------------- overview

class _OverviewPage extends ConsumerWidget {
  const _OverviewPage({required this.onOpenSection});

  final ValueChanged<int> onOpenSection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppNumbers numbers = appNumbersOf(context);
    final AsyncValue<AdminOverview> overview = ref.watch(
      adminOverviewProvider,
    );
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminOverviewProvider),
      child: overview.when(
        loading: () => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.md),
          children: const <Widget>[
            Center(
              child: Padding(
                padding: EdgeInsets.only(top: AppSpacing.xxl),
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            ),
          ],
        ),
        error: (Object error, StackTrace stack) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: <Widget>[
            AppErrorState(
              icon: AppIcons.warningCircle,
              message: l10n.errorLoad,
              retryLabel: l10n.retry,
              onRetry: () => ref.invalidate(adminOverviewProvider),
            ),
          ],
        ),
        data: (AdminOverview data) {
          final ThemeData theme = Theme.of(context);
          final ColorScheme scheme = theme.colorScheme;
          final List<MapEntry<DateTime, int>> series = data.newUsersSeries
              .entries
              .toList()
            ..sort(
              (MapEntry<DateTime, int> a, MapEntry<DateTime, int> b) =>
                  a.key.compareTo(b.key),
            );
          int maxCount = 0;
          for (final MapEntry<DateTime, int> entry in series) {
            if (entry.value > maxCount) maxCount = entry.value;
          }
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xxl,
            ),
            children: <Widget>[
              _OverviewCardGrid(
                children: <Widget>[
                  _StatCard(
                    icon: AppIcons.user,
                    label: l10n.adminOverviewUsers,
                    value: numbers.count(data.users),
                  ),
                  _StatCard(
                    icon: AppIcons.user,
                    label: l10n.adminOverviewNewToday,
                    value: numbers.count(data.newUsersToday),
                  ),
                  _StatCard(
                    icon: AppIcons.user,
                    label: l10n.adminOverviewNewUsers,
                    value: numbers.count(data.newUsersThisWeek),
                  ),
                  _StatCard(
                    icon: AppIcons.clock,
                    label: l10n.adminOverviewActive,
                    value: numbers.count(data.activeUsers),
                  ),
                  _StatCard(
                    icon: AppIcons.lockSimple,
                    label: l10n.adminOverviewBanned,
                    value: numbers.count(data.bannedUsers),
                  ),
                  _StatCard(
                    icon: AppIcons.eyeSlash,
                    label: l10n.adminOverviewHidden,
                    value: numbers.count(data.hiddenUsers),
                  ),
                  _StatCard(
                    icon: AppIcons.flag,
                    label: l10n.adminOverviewOpenReports,
                    value: numbers.count(data.openReports),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const AdminMinVersionCard(),
              const SizedBox(height: AppSpacing.md),
              _SectionCard(
                title: l10n.adminOverviewReportsByStatus,
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final UserReportStatus status
                        in UserReportStatus.values)
                      _CountPill(
                        label: reportStatusLabel(l10n, status),
                        count: data.reportsByStatus[status.wireValue] ?? 0,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _SectionCard(
                title: l10n.adminOverviewReportsByType,
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final UserReportType type in UserReportType.values)
                      _CountPill(
                        label: reportTypeLabel(l10n, type),
                        count: data.reportsByType[type.wireValue] ?? 0,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _SectionCard(
                title: l10n.adminOverviewNewUsersChart,
                child: SizedBox(
                  height: 150,
                  child: series.isEmpty
                      ? Center(
                          child: Text(
                            l10n.publicFavoritesEmpty,
                            style: theme.textTheme.bodySmall,
                          ),
                        )
                      : BarChart(
                          BarChartData(
                            maxY: (maxCount + 1).toDouble(),
                            minY: 0,
                            gridData: const FlGridData(show: false),
                            borderData: FlBorderData(show: false),
                            titlesData: const FlTitlesData(show: false),
                            barTouchData: const BarTouchData(enabled: false),
                            barGroups: <BarChartGroupData>[
                              for (int i = 0; i < series.length; i++)
                                BarChartGroupData(
                                  x: i,
                                  barRods: <BarChartRodData>[
                                    BarChartRodData(
                                      toY: series[i].value.toDouble(),
                                      width: 9,
                                      color: scheme.primary,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _SectionCard(
                title: l10n.adminOverviewQuickActions,
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    _QuickAction(
                      icon: AppIcons.flag,
                      label: l10n.adminTabReports,
                      count: data.openReports,
                      onTap: () => onOpenSection(1),
                    ),
                    _QuickAction(
                      icon: AppIcons.user,
                      label: l10n.adminTabUsers,
                      count: data.users,
                      onTap: () => onOpenSection(2),
                    ),
                    _QuickAction(
                      icon: AppIcons.fileText,
                      label: l10n.adminTabPosts,
                      onTap: () => onOpenSection(3),
                    ),
                    _QuickAction(
                      icon: AppIcons.rows,
                      label: l10n.adminTabReplies,
                      onTap: () => onOpenSection(4),
                    ),
                    _QuickAction(
                      icon: AppIcons.listChecks,
                      label: l10n.adminTabAudit,
                      onTap: () => onOpenSection(5),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OverviewCardGrid extends StatelessWidget {
  const _OverviewCardGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth >= 720
            ? 4
            : (constraints.maxWidth >= 480 ? 3 : 2);
        const double spacing = AppSpacing.sm;
        final double width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: <Widget>[
            for (final Widget child in children)
              SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool dark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow,
        borderRadius: AppRadii.largeShape,
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.16)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                borderRadius: AppRadii.mediumShape,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Icon(icon, size: 20, color: scheme.primary),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool dark = theme.brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow,
        borderRadius: AppRadii.largeShape,
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.16)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            child,
          ],
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: AppRadii.pillShape,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 6,
        ),
        child: Text(
          '$label · ${appNumbersOf(context).integer(count)}',
          style: theme.textTheme.labelSmall,
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: AppRadii.mediumShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 16, color: scheme.primary),
              const SizedBox(width: AppSpacing.xs),
              Text(label, style: theme.textTheme.labelMedium),
              if (count != null) ...<Widget>[
                const SizedBox(width: AppSpacing.xs),
                Text(
                  appNumbersOf(context).integer(count!),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- reports

class _ReportsPage extends ConsumerStatefulWidget {
  const _ReportsPage();

  @override
  ConsumerState<_ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<_ReportsPage> {
  UserReportStatus? _status;
  UserReportType? _type;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matches(UserReport report, String query) {
    if (_status != null && report.status != _status) return false;
    if (_type != null && report.type != _type) return false;
    if (query.isEmpty) return true;
    final String q = query.toLowerCase();
    return report.text.toLowerCase().contains(q) ||
        report.reporterUsername.toLowerCase().contains(q) ||
        report.reportedUsername.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<List<UserReport>> reports = ref.watch(
      adminAllReportsProvider,
    );
    final String query = _searchCtrl.text.trim();
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            0,
          ),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: l10n.adminReportsSearchHint,
                        prefixIcon: const Icon(
                          AppIcons.magnifyingGlass,
                          size: 18,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest,
                        border: const OutlineInputBorder(
                          borderRadius: AppRadii.pillShape,
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  IconButton(
                    tooltip: l10n.adminCannedRepliesTitle,
                    onPressed: () => context.push(AppRoutes.adminCannedReplies),
                    icon: const Icon(AppIcons.rows),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: AppSpacing.xs,
                      ),
                      child: ChoiceChip(
                        label: Text(l10n.adminReportsAll),
                        selected: _status == null,
                        onSelected: (_) => setState(() => _status = null),
                      ),
                    ),
                    for (final UserReportStatus status
                        in UserReportStatus.values)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: AppSpacing.xs,
                        ),
                        child: ChoiceChip(
                          label: Text(reportStatusLabel(l10n, status)),
                          selected: _status == status,
                          onSelected: (_) => setState(() => _status = status),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: AppSpacing.xs,
                      ),
                      child: ChoiceChip(
                        label: Text(l10n.adminReportsFilterType),
                        selected: _type == null,
                        onSelected: (_) => setState(() => _type = null),
                      ),
                    ),
                    for (final UserReportType type in UserReportType.values)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: AppSpacing.xs,
                        ),
                        child: ChoiceChip(
                          label: Text(reportTypeLabel(l10n, type)),
                          selected: _type == type,
                          onSelected: (_) => setState(() => _type = type),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: reports.when(
            loading: () => const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            ),
            error: (Object error, StackTrace stack) => Center(
              child: AppErrorState(
                icon: AppIcons.warningCircle,
                message: l10n.errorLoad,
                retryLabel: l10n.retry,
                onRetry: () => ref.invalidate(adminAllReportsProvider),
              ),
            ),
            data: (List<UserReport> all) {
              final List<UserReport> list = <UserReport>[
                for (final UserReport report in all)
                  if (_matches(report, query)) report,
              ];
              if (list.isEmpty) {
                return Center(
                  child: AppEmptyState(
                    icon: AppIcons.flag,
                    message: l10n.adminNoReports,
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async =>
                    ref.invalidate(adminAllReportsProvider),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.xxl,
                  ),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (BuildContext context, int index) =>
                      _ReportRow(report: list[index]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({required this.report});

  final UserReport report;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String date = report.createdAt == null
        ? ''
        : relativeReleaseTime(
            context,
            l10n,
            report.createdAt!.toLocal(),
            DateTime.now(),
            appNumbersOf(context),
          );
    return Material(
      color: theme.brightness == Brightness.dark
          ? scheme.surfaceContainerHigh
          : scheme.surfaceContainerLow,
      borderRadius: AppRadii.largeShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/admin/reports/${report.id}'),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _StatusChip(status: report.status),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      reportTypeLabel(l10n, report.type),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (date.isNotEmpty)
                    Text(
                      date,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                report.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Icon(AppIcons.user, size: 14, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  AdminUsername(
                    username: report.reporterUsername,
                    isAdmin: false,
                    style: theme.textTheme.bodySmall,
                  ),
                  if (report.reportedUsername.isNotEmpty) ...<Widget>[
                    const SizedBox(width: AppSpacing.xs),
                    Icon(
                      AppIcons.caretLeft,
                      size: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        '@${report.reportedUsername}',
                        textDirection: TextDirection.ltr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final UserReportStatus status;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: AppRadii.pillShape,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
        child: Text(
          reportStatusLabel(l10n, status),
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: status == UserReportStatus.resolved
                ? scheme.onSurfaceVariant
                : scheme.primary,
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ users

enum _UserFilter { all, banned, hidden, admin, isNew }

class _UsersPage extends ConsumerStatefulWidget {
  const _UsersPage();

  @override
  ConsumerState<_UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<_UsersPage> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  List<AdminUserRow> _rows = const <AdminUserRow>[];
  bool _loading = true;
  bool _loadingMore = false;
  bool _failed = false;
  bool _hasMore = false;
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  _UserFilter _filter = _UserFilter.all;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadPage(reset: true));
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadPage({bool reset = false}) async {
    if (_loadingMore) return;
    if (!reset && !_hasMore) return;
    if (mounted) {
      setState(() {
        if (reset) {
          _loading = true;
          _failed = false;
        } else {
          _loadingMore = true;
        }
      });
    }
    try {
      final AdminUsersPage page = await ref
          .read(adminServiceProvider)
          .loadUsersPage(after: reset ? null : _cursor);
      if (!mounted) return;
      setState(() {
        _rows = reset
            ? page.rows
            : <AdminUserRow>[..._rows, ...page.rows];
        _cursor = page.cursor as DocumentSnapshot<Map<String, dynamic>>?;
        _hasMore = page.hasMore;
        _loading = false;
        _loadingMore = false;
        _failed = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _failed = true;
      });
    }
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      unawaited(_search(value.trim()));
    });
  }

  Future<void> _search(String query) async {
    if (!mounted) return;
    setState(() {
      _query = query;
      if (query.isEmpty) {
        _loading = true;
        _failed = false;
      }
    });
    if (query.isEmpty) {
      await _loadPage(reset: true);
      return;
    }
    try {
      final List<AdminUserRow> rows = await ref
          .read(adminServiceProvider)
          .searchUsers(query);
      if (!mounted || _query != query) return;
      setState(() {
        _rows = rows;
        _hasMore = false;
        _loading = false;
        _failed = false;
      });
    } on Object {
      if (!mounted || _query != query) return;
      setState(() {
        _rows = const <AdminUserRow>[];
        _loading = false;
        _failed = true;
      });
    }
  }

  bool _matchesFilter(AdminUserRow row) {
    final DateTime now = DateTime.now();
    switch (_filter) {
      case _UserFilter.all:
        return true;
      case _UserFilter.banned:
        return row.moderation.isBannedAt(now.toUtc());
      case _UserFilter.hidden:
        return row.moderation.hidden;
      case _UserFilter.admin:
        return row.isAdmin;
      case _UserFilter.isNew:
        final DateTime? joined = row.joinedAt;
        if (joined == null) return false;
        return now.difference(joined.toLocal()).inDays < 7;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final List<AdminUserRow> visible = <AdminUserRow>[
      for (final AdminUserRow row in _rows)
        if (_matchesFilter(row)) row,
    ];
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            0,
          ),
          child: Column(
            children: <Widget>[
              TextField(
                controller: _controller,
                onChanged: _onChanged,
                decoration: InputDecoration(
                  hintText: l10n.adminUserSearchHint,
                  prefixIcon: const Icon(AppIcons.magnifyingGlass, size: 18),
                  isDense: true,
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest,
                  border: const OutlineInputBorder(
                    borderRadius: AppRadii.pillShape,
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: <Widget>[
                    for (final (_UserFilter value, String label) option
                        in <(_UserFilter, String)>[
                          (_UserFilter.all, l10n.adminReportsAll),
                          (_UserFilter.banned, l10n.adminUsersFilterBanned),
                          (_UserFilter.hidden, l10n.adminUsersFilterHidden),
                          (_UserFilter.admin, l10n.adminUsersFilterAdmin),
                          (_UserFilter.isNew, l10n.adminUsersNew),
                        ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: AppSpacing.xs,
                        ),
                        child: ChoiceChip(
                          label: Text(option.$2),
                          selected: _filter == option.$1,
                          onSelected: (_) =>
                              setState(() => _filter = option.$1),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                )
              : _failed
              ? Center(
                  child: AppErrorState(
                    icon: AppIcons.warningCircle,
                    message: l10n.errorLoad,
                    retryLabel: l10n.retry,
                    onRetry: () => _controller.text.trim().isEmpty
                        ? unawaited(_loadPage(reset: true))
                        : unawaited(_search(_controller.text.trim())),
                  ),
                )
              : visible.isEmpty
              ? Center(
                  child: AppEmptyState(
                    icon: AppIcons.user,
                    message: l10n.adminUserNoResults,
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _controller.text.trim().isEmpty
                      ? _loadPage(reset: true)
                      : _search(_controller.text.trim()),
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.xxl,
                    ),
                    itemCount: visible.length + (_hasMore ? 1 : 0),
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (BuildContext context, int index) {
                      if (index >= visible.length) {
                        return Padding(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Center(
                            child: _loadingMore
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : TextButton(
                                    onPressed: () =>
                                        unawaited(_loadPage()),
                                    child: Text(l10n.adminUsersLoadMore),
                                  ),
                          ),
                        );
                      }
                      return _UserRowCard(row: visible[index]);
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _UserRowCard extends StatelessWidget {
  const _UserRowCard({required this.row});

  final AdminUserRow row;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool banned = row.moderation.isBannedAt(DateTime.now().toUtc());
    final String joined = row.joinedAt == null
        ? ''
        : appNumbersOf(context).date(row.joinedAt!.toLocal());
    return Material(
      color: theme.brightness == Brightness.dark
          ? scheme.surfaceContainerHigh
          : scheme.surfaceContainerLow,
      borderRadius: AppRadii.largeShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/admin/users/${row.uid}'),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: <Widget>[
              AdminAvatar(
                avatarUrl: row.avatar.isEmpty ? null : row.avatar,
                displayName: row.displayName,
                isAdmin: row.isAdmin,
                size: 42,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AdminUsername(
                      username: row.username,
                      isAdmin: row.isAdmin,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      row.displayName.isEmpty
                          ? joined
                          : '${row.displayName}${joined.isEmpty ? '' : ' · $joined'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (banned || row.moderation.hidden) ...<Widget>[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: <Widget>[
                          if (banned)
                            _TagChip(
                              label: l10n.adminUsersFilterBanned,
                              color: scheme.error,
                            ),
                          if (row.moderation.hidden)
                            _TagChip(
                              label: l10n.adminUsersFilterHidden,
                              color: scheme.onSurfaceVariant,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Icon(AppIcons.caretRight, size: 16, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadii.pillShape,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------- canned replies

class CannedRepliesScreen extends ConsumerWidget {
  const CannedRepliesScreen({this.embedded = false, super.key});

  final bool embedded;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    CannedReply? reply,
  }) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    String text = reply?.text ?? '';
    await AppSheets.show<void>(
      context,
      title: reply == null
          ? l10n.adminCannedReplyAdd
          : l10n.adminCannedReplyEdit,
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
                TextFormField(
                  initialValue: text,
                  maxLines: 4,
                  minLines: 2,
                  maxLength: kCannedReplyMaxLength,
                  onChanged: (String value) {
                    text = value;
                    setSheetState(() {});
                  },
                  decoration: InputDecoration(
                    hintText: l10n.adminCannedReplyHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: l10n.saveAction,
                  onPressed: text.trim().isEmpty
                      ? null
                      : () async {
                          if (!context.mounted) return;
                          final AppUser? actor = _actor(ref);
                          if (actor == null) return;
                          try {
                            await ref
                                .read(adminServiceProvider)
                                .saveCannedReply(
                                  actor: actor,
                                  id: reply?.id,
                                  text: text,
                                );
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                            if (context.mounted) {
                              _successToast(context, ToastKey.cannedReplySaved);
                            }
                          } on Object {
                            if (context.mounted) _errorToast(context);
                          }
                        },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    CannedReply reply,
  ) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool ok = await confirmAdminAction(
      context,
      title: l10n.adminCannedReplyDeleteTitle,
      message: l10n.adminCannedReplyDeleteBody,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(adminServiceProvider).deleteCannedReply(reply.id);
      if (context.mounted) {
        _successToast(context, ToastKey.cannedReplyDeleted);
      }
    } on Object {
      if (context.mounted) _errorToast(context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AsyncValue<List<CannedReply>> replies = ref.watch(
      cannedRepliesProvider,
    );
    final Widget content = Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.adminCannedRepliesTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AppButton(
                label: l10n.adminCannedReplyAdd,
                icon: AppIcons.plus,
                compact: true,
                onPressed: () => _edit(context, ref),
              ),
            ],
          ),
        ),
        Expanded(
          child: replies.when(
            loading: () => const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            ),
            error: (Object error, StackTrace stack) => Center(
              child: AppErrorState(
                icon: AppIcons.warningCircle,
                message: l10n.errorLoad,
                retryLabel: l10n.retry,
                onRetry: () => ref.invalidate(cannedRepliesProvider),
              ),
            ),
            data: (List<CannedReply> list) {
              if (list.isEmpty) {
                return Center(
                  child: AppEmptyState(
                    icon: AppIcons.rows,
                    message: l10n.adminCannedRepliesEmpty,
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(cannedRepliesProvider),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xxl,
                  ),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (BuildContext context, int index) {
                    final CannedReply reply = list[index];
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHigh,
                        borderRadius: AppRadii.largeShape,
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          AppSpacing.md,
                          AppSpacing.xs,
                          AppSpacing.xs,
                          AppSpacing.xs,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                reply.text,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.adminCannedReplyEdit,
                              onPressed: () =>
                                  _edit(context, ref, reply: reply),
                              icon: const Icon(AppIcons.pencilSimple, size: 18),
                            ),
                            IconButton(
                              tooltip: l10n.deleteAction,
                              onPressed: () => _delete(context, ref, reply),
                              icon: Icon(
                                AppIcons.trash,
                                size: 18,
                                color: scheme.error,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
    if (embedded) return content;
    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.adminPanel),
        ),
        title: Text(l10n.adminCannedRepliesTitle),
      ),
      body: SafeArea(top: false, bottom: false, child: content),
    );
  }
}

// ------------------------------------------------------------------ audit

class _AuditPage extends ConsumerStatefulWidget {
  const _AuditPage();

  @override
  ConsumerState<_AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends ConsumerState<_AuditPage> {
  String? _actorUid;
  AdminActionType? _action;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<AdminActionEntry>> log = ref.watch(adminAuditProvider);

    return log.when(
      loading: () => const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.4),
        ),
      ),
      error: (Object error, StackTrace stack) => Center(
        child: AppErrorState(
          icon: AppIcons.warningCircle,
          message: l10n.errorLoad,
          retryLabel: l10n.retry,
          onRetry: () => ref.invalidate(adminAuditProvider),
        ),
      ),
      data: (List<AdminActionEntry> entries) {
        final Map<String, String> actors = <String, String>{};
        for (final AdminActionEntry entry in entries) {
          actors.putIfAbsent(
            entry.actorUid,
            () => entry.actorUsername.isEmpty
                ? entry.actorUid
                : entry.actorUsername,
          );
        }
        final List<AdminActionEntry> visible = <AdminActionEntry>[
          for (final AdminActionEntry entry in entries)
            if ((_actorUid == null || entry.actorUid == _actorUid) &&
                (_action == null || entry.action == _action))
              entry,
        ];
        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      initialValue: _actorUid,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.adminAuditFilterAdmin,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      items: <DropdownMenuItem<String?>>[
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(l10n.adminAuditFilterAdmin),
                        ),
                        for (final MapEntry<String, String> actor
                            in actors.entries)
                          DropdownMenuItem<String?>(
                            value: actor.key,
                            child: Text(
                              '@${actor.value}',
                              textDirection: TextDirection.ltr,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (String? value) =>
                          setState(() => _actorUid = value),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: DropdownButtonFormField<AdminActionType?>(
                      initialValue: _action,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.adminAuditFilterType,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      items: <DropdownMenuItem<AdminActionType?>>[
                        DropdownMenuItem<AdminActionType?>(
                          value: null,
                          child: Text(l10n.adminAuditFilterType),
                        ),
                        for (final AdminActionType action
                            in AdminActionType.values)
                          DropdownMenuItem<AdminActionType?>(
                            value: action,
                            child: Text(
                              adminActionLabel(l10n, action),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (AdminActionType? value) =>
                          setState(() => _action = value),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? Center(
                      child: AppEmptyState(
                        icon: AppIcons.listChecks,
                        message: l10n.adminAuditEmpty,
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.md,
                        AppSpacing.xs,
                        AppSpacing.md,
                        AppSpacing.xxl,
                      ),
                      itemCount: visible.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (BuildContext context, int index) =>
                          AdminAuditCard(entry: visible[index]),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class AdminAuditCard extends StatelessWidget {
  const AdminAuditCard({required this.entry, super.key});

  final AdminActionEntry entry;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String date = entry.createdAt == null
        ? ''
        : appNumbersOf(context).date(entry.createdAt!.toLocal());
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.brightness == Brightness.dark
            ? scheme.surfaceContainerHigh
            : scheme.surfaceContainerLow,
        borderRadius: AppRadii.largeShape,
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.16)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    adminActionLabel(l10n, entry.action),
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (date.isNotEmpty)
                  Text(
                    date,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                AdminUsername(
                  username: entry.actorUsername,
                  isAdmin: true,
                  style: theme.textTheme.bodySmall,
                ),
                if (entry.targetUsername.isNotEmpty) ...<Widget>[
                  Icon(
                    AppIcons.caretLeft,
                    size: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                  InkWell(
                    borderRadius: AppRadii.pillShape,
                    onTap: entry.targetUid.isEmpty
                        ? null
                        : () => context.push('/u/${entry.targetUid}'),
                    child: Text(
                      '@${entry.targetUsername}',
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (entry.details.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                entry.details,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
