import 'dart:async';

import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:anilord/features/admin/presentation/admin_min_version_card.dart';
import 'package:anilord/features/admin/presentation/admin_posts_tab.dart';
import 'package:anilord/features/admin/presentation/my_reports_screen.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:flutter/services.dart';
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

/// The admin control panel, reachable only when admins/{uid} exists. The
/// panels are also protected by firestore.rules, so hiding the entry is not
/// the security boundary.
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<bool> isAdmin = ref.watch(isAdminProvider);
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          leading: AppBackButton(
            onPressed: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.settings),
          ),
          title: Text(l10n.adminPanelTitle),
          bottom: isAdmin.value == true
              ? TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: <Widget>[
                    Tab(
                      icon: const Icon(AppIcons.chartBar, size: 18),
                      text: l10n.adminTabOverview,
                    ),
                    Tab(
                      icon: const Icon(AppIcons.fileText, size: 18),
                      text: l10n.adminTabPosts,
                    ),
                    Tab(
                      icon: const Icon(AppIcons.flag, size: 18),
                      text: l10n.adminTabReports,
                    ),
                    Tab(
                      icon: const Icon(AppIcons.user, size: 18),
                      text: l10n.adminTabUsers,
                    ),
                    Tab(
                      icon: const Icon(AppIcons.listChecks, size: 18),
                      text: l10n.adminTabAudit,
                    ),
                  ],
                )
              : null,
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
            return const TabBarView(
              children: <Widget>[
                _OverviewTab(),
                AdminPostsTab(),
                _ReportsTab(),
                _UsersTab(),
                _AuditTab(),
              ],
            );
          },
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- overview

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<AdminOverview> overview = ref.watch(
      adminOverviewProvider,
    );
    return overview.when(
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
          onRetry: () => ref.invalidate(adminOverviewProvider),
        ),
      ),
      data: (AdminOverview data) {
        final List<Widget> cards = <Widget>[
          _StatCard(
            icon: AppIcons.user,
            label: l10n.adminOverviewUsers,
            value: appNumbersOf(context).count(data.users),
          ),
          _StatCard(
            icon: AppIcons.user,
            label: l10n.adminOverviewNewUsers,
            value: appNumbersOf(context).count(data.newUsersThisWeek),
          ),
          _StatCard(
            icon: AppIcons.flag,
            label: l10n.adminOverviewOpenReports,
            value: appNumbersOf(context).count(data.openReports),
          ),
        ];
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(adminOverviewProvider),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool narrow = constraints.maxWidth < 620;
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Align(
                  alignment: AlignmentDirectional.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSizes.maxContentWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (narrow)
                          Column(
                            children: <Widget>[
                              for (final Widget card in cards)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    bottom: AppSpacing.sm,
                                  ),
                                  child: card,
                                ),
                            ],
                          )
                        else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              for (int i = 0; i < cards.length; i++) ...<Widget>[
                                if (i > 0)
                                  const SizedBox(width: AppSpacing.sm),
                                Expanded(child: cards[i]),
                              ],
                            ],
                          ),
                        const SizedBox(height: AppSpacing.sm),
                        const AdminMinVersionCard(),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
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

// ---------------------------------------------------------------- reports

class _ReportsTab extends ConsumerStatefulWidget {
  const _ReportsTab();

  @override
  ConsumerState<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends ConsumerState<_ReportsTab> {
  UserReportStatus _status = UserReportStatus.incoming;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<UserReport>> reports = ref.watch(
      adminReportsProvider(_status),
    );
    final Set<String> adminUids =
        ref.watch(adminUidSetProvider).asData?.value ?? const <String>{};
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final UserReportStatus status in UserReportStatus.values)
                  ChoiceChip(
                    label: Text(reportStatusLabel(l10n, status)),
                    selected: _status == status,
                    onSelected: (_) => setState(() => _status = status),
                  ),
              ],
            ),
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
                onRetry: () =>
                    ref.invalidate(adminReportsProvider(_status)),
              ),
            ),
            data: (List<UserReport> list) {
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
                    ref.invalidate(adminReportsProvider(_status)),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xxl,
                  ),
                  itemCount: list.length,
                  separatorBuilder: (BuildContext context, int index) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (BuildContext context, int index) =>
                      _ReportAdminCard(
                        report: list[index],
                        adminUids: adminUids,
                      ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ReportAdminCard extends ConsumerWidget {
  const _ReportAdminCard({required this.report, required this.adminUids});

  final UserReport report;
  final Set<String> adminUids;

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    UserReportStatus status,
  ) async {
    final AppUser? actor = _actor(ref);
    if (actor == null) return;
    try {
      await ref
          .read(adminServiceProvider)
          .updateReport(
            actor: actor,
            report: report,
            status: status,
            reply: report.adminReply,
          );
    } on Object {
      if (context.mounted) _errorToast(context);
    }
  }

  Future<void> _openReply(BuildContext context, WidgetRef ref) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController controller = TextEditingController(
      text: report.adminReply,
    );
    bool busy = false;
    await AppSheets.show<void>(
      context,
      title: l10n.adminReplyTitle,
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
                TextField(
                  controller: controller,
                  maxLines: 5,
                  minLines: 3,
                  maxLength: kReportReplyMaxLength,
                  inputFormatters: <TextInputFormatter>[
                    LengthLimitingTextInputFormatter(kReportReplyMaxLength),
                  ],
                  decoration: InputDecoration(
                    hintText: l10n.adminReplyHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: l10n.adminReplySend,
                  loading: busy,
                  onPressed: busy
                      ? null
                      : () async {
                          final AppUser? actor = _actor(ref);
                          if (actor == null) return;
                          setSheetState(() => busy = true);
                          try {
                            final UserReportStatus status =
                                report.status == UserReportStatus.incoming
                                ? UserReportStatus.reviewing
                                : report.status;
                            await ref
                                .read(adminServiceProvider)
                                .updateReport(
                                  actor: actor,
                                  report: report,
                                  status: status,
                                  reply: controller.text,
                                );
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                          } on Object {
                            if (sheetContext.mounted) {
                              setSheetState(() => busy = false);
                              _errorToast(sheetContext);
                            }
                          }
                        },
                ),
              ],
            ),
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _openReported(BuildContext context, WidgetRef ref) async {
    String uid = report.reportedUid;
    if (uid.isEmpty && report.reportedUsername.isNotEmpty) {
      try {
        uid =
            await ref
                .read(adminServiceProvider)
                .findProfileUidByUsername(report.reportedUsername) ??
            '';
      } on Object {
        uid = '';
      }
    }
    if (!context.mounted) return;
    if (uid.isNotEmpty) {
      await context.push('/u/$uid');
    } else {
      _errorToast(context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool dark = theme.brightness == Brightness.dark;
    final String created = report.createdAt == null
        ? ''
        : appNumbersOf(context).date(report.createdAt!.toLocal());
    final String started = switch (report.startedSince) {
      ReportStartedSince.firstUse => l10n.reportStartedFirstUse,
      ReportStartedSince.shortTime => l10n.reportStartedShort,
      ReportStartedSince.other =>
        report.startedDetails.trim().isEmpty
            ? l10n.reportStartedOther
            : '${l10n.reportStartedOther}: ${report.startedDetails.trim()}',
    };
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
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                InkWell(
                  borderRadius: AppRadii.pillShape,
                  onTap: report.reporterUid.isEmpty
                      ? null
                      : () => context.push('/u/${report.reporterUid}'),
                  child: AdminAvatar(
                    avatarUrl: report.reporterAvatar.isEmpty
                        ? null
                        : report.reporterAvatar,
                    displayName: report.reporterDisplayName.isNotEmpty
                        ? report.reporterDisplayName
                        : report.reporterUsername,
                    isAdmin: adminUids.contains(report.reporterUid),
                    size: 42,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      InkWell(
                        borderRadius: AppRadii.pillShape,
                        onTap: report.reporterUid.isEmpty
                            ? null
                            : () => context.push('/u/${report.reporterUid}'),
                        child: AdminUsername(
                          username: report.reporterUsername,
                          isAdmin: adminUids.contains(report.reporterUid),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      if (report.reporterDisplayName.isNotEmpty)
                        Text(
                          report.reporterDisplayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (created.isNotEmpty)
                  Text(
                    created,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                _Pill(label: reportTypeLabel(l10n, report.type)),
                _Pill(label: started),
                _Pill(label: 'v${report.appVersion}'),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(report.text, style: theme.textTheme.bodyMedium),
            if (report.reportedUsername.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: <Widget>[
                  Icon(AppIcons.user, size: 16, color: scheme.onSurfaceVariant),
                  const SizedBox(width: AppSpacing.xxs),
                  Text(
                    '${l10n.reportReportedUserLabel}: ',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  InkWell(
                    borderRadius: AppRadii.pillShape,
                    onTap: () => unawaited(_openReported(context, ref)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: AdminUsername(
                        username: report.reportedUsername,
                        isAdmin: adminUids.contains(report.reportedUid),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (report.hasReply) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: AppRadii.mediumShape,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.reportReplyLabel,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        report.adminReply,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                AppButton(
                  label: l10n.adminReplyAction,
                  icon: AppIcons.flag,
                  compact: true,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => _openReply(context, ref),
                ),
                for (final UserReportStatus status in UserReportStatus.values)
                  ChoiceChip(
                    label: Text(reportStatusLabel(l10n, status)),
                    selected: report.status == status,
                    onSelected: (bool selected) {
                      if (!selected || report.status == status) return;
                      unawaited(_setStatus(context, ref, status));
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label});

  final String label;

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
          vertical: 4,
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ users

class _UsersTab extends ConsumerStatefulWidget {
  const _UsersTab();

  @override
  ConsumerState<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends ConsumerState<_UsersTab> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  List<AdminUserRow> _rows = const <AdminUserRow>[];
  bool _searching = false;
  bool _queried = false;
  String? _busyUid;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final String query = value.trim();
    if (query.isEmpty) {
      setState(() {
      _rows = const <AdminUserRow>[];
      _queried = false;
      _searching = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () {
      unawaited(_load(query));
    });
  }

  Future<void> _load(String query) async {
    if (query.isEmpty) return;
    if (mounted) {
      setState(() {
        _searching = true;
        _queried = true;
      });
    }
    try {
      final List<AdminUserRow> rows = await ref
          .read(adminServiceProvider)
          .searchUsers(query);
      if (!mounted || _controller.text.trim() != query) return;
      setState(() {
        _rows = rows;
        _searching = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _rows = const <AdminUserRow>[];
        _searching = false;
      });
      _errorToast(context);
    }
  }

  Future<void> _run(String uid, Future<void> Function() action) async {
    if (_busyUid != null) return;
    setState(() => _busyUid = uid);
    try {
      await action();
      final String query = _controller.text.trim();
      if (query.isNotEmpty) await _load(query);
    } on Object {
      if (mounted) _errorToast(context);
    } finally {
      if (mounted) setState(() => _busyUid = null);
    }
  }

  Future<void> _banDialog(AdminUserRow row) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController reasonController = TextEditingController();
    int? days = 7; // null means permanent.
    bool busy = false;
    await AppSheets.show<void>(
      context,
      title: l10n.adminActionBanTitle,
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
                TextField(
                  controller: reasonController,
                  maxLength: kBanReasonMaxLength,
                  inputFormatters: <TextInputFormatter>[
                    LengthLimitingTextInputFormatter(kBanReasonMaxLength),
                  ],
                  onChanged: (_) => setSheetState(() {}),
                  decoration: InputDecoration(
                    labelText: l10n.adminActionBanReason,
                    hintText: l10n.adminActionBanReasonHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.adminActionBanDuration,
                  style: Theme.of(sheetContext).textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final (String label, int? value) option
                        in <(String, int?)>[
                          (l10n.adminBan1Day, 1),
                          (l10n.adminBan7Days, 7),
                          (l10n.adminBan30Days, 30),
                          (l10n.adminBanPermanent, null),
                        ])
                      ChoiceChip(
                        label: Text(option.$1),
                        selected: days == option.$2,
                        onSelected: (_) =>
                            setSheetState(() => days = option.$2),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: l10n.adminActionBan,
                  variant: AppButtonVariant.destructive,
                  loading: busy,
                  onPressed:
                      busy || reasonController.text.trim().isEmpty
                      ? null
                      : () async {
                          final AppUser? actor = _actor(ref);
                          if (actor == null) return;
                          final String reason = reasonController.text.trim();
                          setSheetState(() => busy = true);
                          try {
                            await ref
                                .read(adminServiceProvider)
                                .banUser(
                                  actor: actor,
                                  targetUid: row.uid,
                                  targetUsername: row.username,
                                  reason: reason,
                                  duration: days == null
                                      ? null
                                      : Duration(days: days!),
                                );
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                            final String query = _controller.text.trim();
                            if (query.isNotEmpty) unawaited(_load(query));
                          } on Object {
                            if (sheetContext.mounted) {
                              setSheetState(() => busy = false);
                              _errorToast(sheetContext);
                            }
                          }
                        },
                ),
              ],
            ),
          );
        },
      ),
    );
    reasonController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: TextField(
            controller: _controller,
            textDirection: TextDirection.ltr,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(21),
              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9._@]')),
            ],
            onChanged: _onChanged,
            decoration: InputDecoration(
              hintText: l10n.adminUserSearchHint,
              prefixIcon: const Icon(AppIcons.magnifyingGlass, size: 18),
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: _searching
              ? const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                )
              : !_queried
              ? Center(
                  child: AppEmptyState(
                    icon: AppIcons.magnifyingGlass,
                    message: l10n.adminUserSearchEmpty,
                  ),
                )
              : _rows.isEmpty
              ? Center(
                  child: AppEmptyState(
                    icon: AppIcons.user,
                    message: l10n.adminUserNoResults,
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xxl,
                  ),
                  itemCount: _rows.length,
                  separatorBuilder: (BuildContext context, int index) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (BuildContext context, int index) {
                    final AdminUserRow row = _rows[index];
                    return _UserCard(
                      row: row,
                      busy: _busyUid == row.uid,
                      onTapProfile: () => context.push('/u/${row.uid}'),
                      onHideToggle: () => _run(
                        row.uid,
                        () async {
                          final AppUser? actor = _actor(ref);
                          if (actor == null) return;
                          await ref
                              .read(adminServiceProvider)
                              .setHidden(
                                actor: actor,
                                targetUid: row.uid,
                                targetUsername: row.username,
                                hidden: !row.moderation.hidden,
                              );
                        },
                      ),
                      onClearAvatar: () => _run(
                        row.uid,
                        () async {
                          final AppUser? actor = _actor(ref);
                          if (actor == null) return;
                          await ref
                              .read(adminServiceProvider)
                              .clearAvatar(
                                actor: actor,
                                targetUid: row.uid,
                                targetUsername: row.username,
                              );
                        },
                      ),
                      onClearCover: () => _run(
                        row.uid,
                        () async {
                          final AppUser? actor = _actor(ref);
                          if (actor == null) return;
                          await ref
                              .read(adminServiceProvider)
                              .clearCover(
                                actor: actor,
                                targetUid: row.uid,
                                targetUsername: row.username,
                              );
                        },
                      ),
                      onClearBio: () => _run(
                        row.uid,
                        () async {
                          final AppUser? actor = _actor(ref);
                          if (actor == null) return;
                          await ref
                              .read(adminServiceProvider)
                              .clearBio(
                                actor: actor,
                                targetUid: row.uid,
                                targetUsername: row.username,
                              );
                        },
                      ),
                      onBan: () => _banDialog(row),
                      onUnban: () => _run(
                        row.uid,
                        () async {
                          final AppUser? actor = _actor(ref);
                          if (actor == null) return;
                          await ref
                              .read(adminServiceProvider)
                              .unbanUser(
                                actor: actor,
                                targetUid: row.uid,
                                targetUsername: row.username,
                              );
                        },
                      ),
                      onBlockComments: () => _run(
                        row.uid,
                        () async {
                          final AppUser? actor = _actor(ref);
                          if (actor == null) return;
                          await ref
                              .read(adminServiceProvider)
                              .setCommentsBlocked(
                                actor: actor,
                                targetUid: row.uid,
                                targetUsername: row.username,
                                blocked: true,
                              );
                        },
                      ),
                      onUnblockComments: () => _run(
                        row.uid,
                        () async {
                          final AppUser? actor = _actor(ref);
                          if (actor == null) return;
                          await ref
                              .read(adminServiceProvider)
                              .setCommentsBlocked(
                                actor: actor,
                                targetUid: row.uid,
                                targetUsername: row.username,
                                blocked: false,
                              );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.row,
    required this.busy,
    required this.onTapProfile,
    required this.onHideToggle,
    required this.onClearAvatar,
    required this.onClearCover,
    required this.onClearBio,
    required this.onBan,
    required this.onUnban,
    required this.onBlockComments,
    required this.onUnblockComments,
  });

  final AdminUserRow row;
  final bool busy;
  final VoidCallback onTapProfile;
  final VoidCallback onHideToggle;
  final VoidCallback onClearAvatar;
  final VoidCallback onClearCover;
  final VoidCallback onClearBio;
  final VoidCallback onBan;
  final VoidCallback onUnban;
  final VoidCallback onBlockComments;
  final VoidCallback onUnblockComments;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool dark = theme.brightness == Brightness.dark;
    final ModerationState moderation = row.moderation;
    final bool banned = moderation.isBannedAt(DateTime.now().toUtc());
    final bool commentsBlocked = moderation.isCommentsBlockedAt(
      DateTime.now().toUtc(),
    );
    final String joined = row.joinedAt == null
        ? ''
        : appNumbersOf(context).date(row.joinedAt!.toLocal());
    final List<String> flags = <String>[
      if (banned) l10n.adminUserBanned,
      if (moderation.hidden) l10n.adminUserHidden,
      if (moderation.avatarCleared) l10n.adminUserAvatarCleared,
      if (moderation.bioCleared) l10n.adminUserBioCleared,
      if (moderation.coverCleared) l10n.adminUserCoverCleared,
      if (commentsBlocked) l10n.adminUserCommentsBlocked,
    ];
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
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            InkWell(
              borderRadius: AppRadii.mediumShape,
              onTap: onTapProfile,
              child: Row(
                children: <Widget>[
                  AdminAvatar(
                    avatarUrl: row.avatar.isEmpty ? null : row.avatar,
                    displayName: row.displayName.isNotEmpty
                        ? row.displayName
                        : row.username,
                    isAdmin: row.isAdmin,
                    size: 44,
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
                          style: theme.textTheme.bodyMedium,
                        ),
                        if (row.displayName.isNotEmpty)
                          Text(
                            row.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        if (joined.isNotEmpty)
                          Text(
                            joined,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    AppIcons.caretRight,
                    size: 16,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                ],
              ),
            ),
            if (flags.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final String flag in flags) _Pill(label: flag),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            if (row.isAdmin)
              Text(
                l10n.adminUserAdminCannotModerate,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            else
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  AppButton(
                    label: moderation.hidden
                        ? l10n.adminActionShow
                        : l10n.adminActionHide,
                    icon: moderation.hidden ? AppIcons.eye : AppIcons.eyeSlash,
                    compact: true,
                    variant: AppButtonVariant.secondary,
                    onPressed: busy ? null : onHideToggle,
                  ),
                  if (!moderation.avatarCleared)
                    AppButton(
                      label: l10n.adminActionClearAvatar,
                      icon: AppIcons.trash,
                      compact: true,
                      variant: AppButtonVariant.secondary,
                      onPressed: busy ? null : onClearAvatar,
                    ),
                  if (!moderation.coverCleared)
                    AppButton(
                      label: l10n.adminActionClearCover,
                      icon: AppIcons.trash,
                      compact: true,
                      variant: AppButtonVariant.secondary,
                      onPressed: busy ? null : onClearCover,
                    ),
                  if (!moderation.bioCleared)
                    AppButton(
                      label: l10n.adminActionClearBio,
                      icon: AppIcons.trash,
                      compact: true,
                      variant: AppButtonVariant.secondary,
                      onPressed: busy ? null : onClearBio,
                    ),
                  AppButton(
                    label: commentsBlocked
                        ? l10n.adminActionUnblockComments
                        : l10n.adminActionBlockComments,
                    icon: AppIcons.envelopeSimple,
                    compact: true,
                    variant: AppButtonVariant.secondary,
                    onPressed: busy
                        ? null
                        : (commentsBlocked
                              ? onUnblockComments
                              : onBlockComments),
                  ),
                  if (banned)
                    AppButton(
                      label: l10n.adminActionUnban,
                      icon: AppIcons.checkCircle,
                      compact: true,
                      variant: AppButtonVariant.secondary,
                      onPressed: busy ? null : onUnban,
                    )
                  else
                    AppButton(
                      label: l10n.adminActionBan,
                      icon: AppIcons.lockSimple,
                      compact: true,
                      variant: AppButtonVariant.destructive,
                      onPressed: busy ? null : onBan,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ audit

class _AuditTab extends ConsumerWidget {
  const _AuditTab();

  String _actionLabel(AppLocalizations l10n, AdminActionType? action) =>
      switch (action) {
        AdminActionType.hideUser => l10n.adminAuditHide,
        AdminActionType.unhideUser => l10n.adminAuditUnhide,
        AdminActionType.clearAvatar => l10n.adminAuditClearAvatar,
        AdminActionType.clearBio => l10n.adminAuditClearBio,
        AdminActionType.clearCover => l10n.adminAuditClearCover,
        AdminActionType.banUser => l10n.adminAuditBan,
        AdminActionType.unbanUser => l10n.adminAuditUnban,
        AdminActionType.reportStatus => l10n.adminAuditReportStatus,
        AdminActionType.reportReply => l10n.adminAuditReportReply,
        AdminActionType.createPost => l10n.adminAuditCreatePost,
        AdminActionType.updatePost => l10n.adminAuditUpdatePost,
        AdminActionType.deletePost => l10n.adminAuditDeletePost,
        AdminActionType.pinPost => l10n.adminAuditPinPost,
        AdminActionType.unpinPost => l10n.adminAuditUnpinPost,
        AdminActionType.deleteComment => l10n.adminAuditDeleteComment,
        AdminActionType.blockComments => l10n.adminAuditBlockComments,
        AdminActionType.unblockComments => l10n.adminAuditUnblockComments,
        AdminActionType.setMinVersion => l10n.adminAuditSetMinVersion,
        null => '',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AsyncValue<List<AdminActionEntry>> audit = ref.watch(
      adminAuditProvider,
    );
    return audit.when(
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
        if (entries.isEmpty) {
          return Center(
            child: AppEmptyState(
              icon: AppIcons.listChecks,
              message: l10n.adminAuditEmpty,
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(adminAuditProvider),
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: entries.length,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: AppSpacing.sm),
            itemBuilder: (BuildContext context, int index) {
              final AdminActionEntry entry = entries[index];
              final bool dark = theme.brightness == Brightness.dark;
              final String date = entry.createdAt == null
                  ? ''
                  : appNumbersOf(context).date(
                      entry.createdAt!.toLocal(),
                      pattern: 'yMMMd Hm',
                    );
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: dark
                      ? scheme.surfaceContainerHigh
                      : scheme.surfaceContainerLow,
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
                          Expanded(
                            child: Text(
                              _actionLabel(l10n, entry.action),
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
            },
          ),
        );
      },
    );
  }
}
