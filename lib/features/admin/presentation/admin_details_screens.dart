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
import 'package:anilord/features/admin/domain/user_badges.dart';
import 'package:anilord/features/admin/presentation/admin_labels.dart';
import 'package:anilord/features/admin/presentation/my_reports_screen.dart';
import 'package:anilord/features/admin/presentation/report_problem_sheet.dart';
import 'package:anilord/features/admin/presentation/user_report_action.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/public_profile/domain/public_profile_models.dart';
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

void _doneToast(BuildContext context) {
  AppToast.show(
    context,
    const ToastMessage(ToastKey.actionDone),
    kind: AppToastKind.success,
  );
}

// ----------------------------------------------------------- report details

class AdminReportDetailScreen extends ConsumerWidget {
  const AdminReportDetailScreen({required this.reportId, super.key});

  final String reportId;

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    UserReport report,
    UserReportStatus status,
  ) async {
    if (report.status == status) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool ok = await confirmAdminAction(
      context,
      message: reportStatusLabel(l10n, status),
    );
    if (!ok || !context.mounted) return;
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
      if (context.mounted) _doneToast(context);
    } on Object {
      if (context.mounted) _errorToast(context);
    }
  }

  Future<bool> _replyWith(
    BuildContext context,
    WidgetRef ref,
    UserReport report,
    String text, {
    UserReportStatus? status,
  }) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    final AppUser? actor = _actor(ref);
    if (actor == null) return false;
    try {
      await ref
          .read(adminServiceProvider)
          .updateReport(
            actor: actor,
            report: report,
            status: status ?? report.status,
            reply: trimmed,
          );
      if (context.mounted) _doneToast(context);
      return true;
    } on Object {
      if (context.mounted) _errorToast(context);
      return false;
    }
  }

  Future<void> _openReplySheet(
    BuildContext context,
    WidgetRef ref,
    UserReport report, {
    String initial = '',
  }) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController controller = TextEditingController(
      text: initial.isEmpty ? report.adminReply : initial,
    );
    final List<CannedReply> canned =
        ref.read(cannedRepliesProvider).asData?.value ??
        const <CannedReply>[];
    bool sending = false;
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
                if (canned.isNotEmpty) ...<Widget>[
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      for (final CannedReply reply in canned)
                        ActionChip(
                          label: Text(
                            reply.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPressed: () {
                            controller.text = reply.text;
                            controller.selection = TextSelection.collapsed(
                              offset: reply.text.length,
                            );
                            setSheetState(() {});
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                TextField(
                  controller: controller,
                  maxLines: 4,
                  minLines: 2,
                  maxLength: kReportReplyMaxLength,
                  onChanged: (_) => setSheetState(() {}),
                  decoration: InputDecoration(
                    hintText: l10n.adminReplyHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: l10n.adminReplySend,
                  loading: sending,
                  onPressed:
                      sending || controller.text.trim().isEmpty
                      ? null
                      : () async {
                          if (sending) return;
                          setSheetState(() => sending = true);
                          final String text = controller.text;
                          final bool ok = await _replyWith(
                            context,
                            ref,
                            report,
                            text,
                          );
                          if (!sheetContext.mounted) return;
                          if (ok) {
                            Navigator.of(sheetContext).pop();
                          } else {
                            setSheetState(() => sending = false);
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

  Future<void> _openReportedUser(
    BuildContext context,
    WidgetRef ref,
    String username,
  ) async {
    try {
      final String? uid = await ref
          .read(adminServiceProvider)
          .findProfileUidByUsername(username);
      if (!context.mounted) return;
      if (uid == null || uid.isEmpty) {
        _errorToast(context);
        return;
      }
      unawaited(context.push('/u/$uid'));
    } on Object {
      if (context.mounted) _errorToast(context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<UserReport>> reports = ref.watch(
      adminAllReportsProvider,
    );
    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.adminPanel),
        ),
        title: Text(l10n.adminReportDetailsTitle),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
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
            UserReport? report;
            for (final UserReport item in all) {
              if (item.id == reportId) {
                report = item;
                break;
              }
            }
            final UserReport? found = report;
            if (found == null) {
              return Center(
                child: AppEmptyState(
                  icon: AppIcons.flag,
                  message: l10n.adminNoReports,
                ),
              );
            }
            return _ReportDetailBody(
              report: found,
              onSetStatus: (UserReportStatus status) =>
                  _setStatus(context, ref, found, status),
              onReply: () => _openReplySheet(context, ref, found),
              onCannedTap: (CannedReply reply) =>
                  _replyWith(context, ref, found, reply.text),
              onCannedEdit: (CannedReply reply) =>
                  _openReplySheet(context, ref, found, initial: reply.text),
              onOpenReported: () => _openReportedUser(
                context,
                ref,
                found.reportedUsername,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ReportDetailBody extends ConsumerWidget {
  const _ReportDetailBody({
    required this.report,
    required this.onSetStatus,
    required this.onReply,
    required this.onCannedTap,
    required this.onCannedEdit,
    required this.onOpenReported,
  });

  final UserReport report;
  final ValueChanged<UserReportStatus> onSetStatus;
  final VoidCallback onReply;
  final ValueChanged<CannedReply> onCannedTap;
  final ValueChanged<CannedReply> onCannedEdit;
  final VoidCallback onOpenReported;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppNumbers numbers = appNumbersOf(context);
    final AsyncValue<List<CannedReply>> canned = ref.watch(
      cannedRepliesProvider,
    );
    final String age = report.createdAt == null
        ? ''
        : relativeReleaseTime(
            context,
            l10n,
            report.createdAt!.toLocal(),
            DateTime.now(),
            numbers,
          );
    final String date = report.createdAt == null
        ? ''
        : numbers.date(report.createdAt!.toLocal());

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xxl,
          ),
          children: <Widget>[
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final UserReportStatus status in UserReportStatus.values)
                  ChoiceChip(
                    label: Text(reportStatusLabel(l10n, status)),
                    selected: report.status == status,
                    onSelected: (bool selected) {
                      if (selected && report.status != status) {
                        onSetStatus(status);
                      }
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailCard(
              title: l10n.adminReportFrom,
              child: Row(
                children: <Widget>[
                  AdminAvatar(
                    avatarUrl: report.reporterAvatar.isEmpty
                        ? null
                        : report.reporterAvatar,
                    displayName: report.reporterDisplayName,
                    isAdmin: false,
                    size: 40,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        AdminUsername(
                          username: report.reporterUsername,
                          isAdmin: false,
                          style: theme.textTheme.bodyMedium,
                        ),
                        if (report.reporterDisplayName.isNotEmpty)
                          Text(
                            report.reporterDisplayName,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (report.reporterUid.isNotEmpty)
                    IconButton(
                      tooltip: l10n.adminUserLink,
                      onPressed: () =>
                          context.push('/u/${report.reporterUid}'),
                      icon: const Icon(AppIcons.user, size: 18),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailCard(
              title: l10n.adminReportAbout,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (report.reportedUsername.isNotEmpty)
                    ActionChip(
                      label: Text('@${report.reportedUsername}'),
                      onPressed: onOpenReported,
                    )
                  else
                    Text(
                      '—',
                      style: theme.textTheme.bodyMedium,
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      _InfoChip(label: reportTypeLabel(l10n, report.type)),
                      if (report.reason != null)
                        _InfoChip(
                          label:
                              '${l10n.adminReportReason}: ${reportReasonLabel(l10n, report.reason!)}',
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailCard(
              title: l10n.adminReportText,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SelectableText(
                    report.text,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '${l10n.adminReportAppVersion}: ${report.appVersion}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${l10n.adminReportStartedSince}: '
                    '${switch (report.startedSince) {
                      ReportStartedSince.firstUse => l10n.reportStartedFirstUse,
                      ReportStartedSince.shortTime => l10n.reportStartedShort,
                      ReportStartedSince.other => report.startedDetails.isEmpty
                          ? l10n.reportStartedOther
                          : report.startedDetails,
                    }}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${l10n.adminReportAge}: $age · ${l10n.adminReportDate}: $date',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailCard(
              title: l10n.reportReplyLabel,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (report.hasReply) ...<Widget>[
                    Text(
                      report.adminReply,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  AppButton(
                    label: l10n.adminReplyAction,
                    icon: AppIcons.pencilSimple,
                    compact: true,
                    variant: AppButtonVariant.secondary,
                    onPressed: onReply,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailCard(
              title: l10n.adminCannedRepliesTitle,
              trailing: IconButton(
                tooltip: l10n.adminCannedRepliesTitle,
                onPressed: () => context.push(AppRoutes.adminCannedReplies),
                icon: const Icon(AppIcons.rows, size: 18),
              ),
              child: canned.when(
                loading: () => const LinearProgressIndicator(minHeight: 2),
                error: (Object error, StackTrace stack) => Text(
                  l10n.errorLoad,
                  style: theme.textTheme.bodySmall,
                ),
                data: (List<CannedReply> list) {
                  if (list.isEmpty) {
                    return Text(
                      l10n.adminCannedRepliesEmpty,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final CannedReply reply in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Material(
                                  color: scheme.surfaceContainerHighest,
                                  borderRadius: AppRadii.mediumShape,
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () => onCannedTap(reply),
                                    child: Padding(
                                      padding: const EdgeInsets.all(
                                        AppSpacing.sm,
                                      ),
                                      child: Text(
                                        reply.text,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: l10n.adminCannedReplyEdit,
                                onPressed: () => onCannedEdit(reply),
                                icon: const Icon(
                                  AppIcons.pencilSimple,
                                  size: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailCard(
              title: l10n.adminReportHistory,
              child: StreamBuilder<List<ReportHistoryEntry>>(
                stream: ref
                    .read(adminServiceProvider)
                    .watchReportHistory(report.id),
                builder: (
                  BuildContext context,
                  AsyncSnapshot<List<ReportHistoryEntry>> snapshot,
                ) {
                  if (snapshot.hasError) {
                    return Text(
                      l10n.errorLoad,
                      style: theme.textTheme.bodySmall,
                    );
                  }
                  if (!snapshot.hasData) {
                    return const LinearProgressIndicator(minHeight: 2);
                  }
                  final List<ReportHistoryEntry> history = snapshot.data!;
                  if (history.isEmpty) {
                    return Text(
                      l10n.adminUserNoAudit,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (final ReportHistoryEntry entry in history)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                AppIcons.clock,
                                size: 14,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  reportStatusLabel(
                                    l10n,
                                    UserReportStatus.fromWire(entry.status),
                                  ),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              if (entry.at != null)
                                Text(
                                  numbers.date(entry.at!.toLocal()),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  const _DetailCard({
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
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
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            child,
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: AppRadii.pillShape,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(label, style: theme.textTheme.labelSmall),
      ),
    );
  }
}

// ------------------------------------------------------------- user details

class AdminUserDetailScreen extends ConsumerStatefulWidget {
  const AdminUserDetailScreen({required this.uid, super.key});

  final String uid;

  @override
  ConsumerState<AdminUserDetailScreen> createState() =>
      _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState
    extends ConsumerState<AdminUserDetailScreen> {
  bool _loading = true;
  bool _failed = false;
  bool _busy = false;
  AdminUserDetail? _detail;
  List<UserReport> _reports = const <UserReport>[];
  List<AdminActionEntry> _audit = const <AdminActionEntry>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_load());
    });
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = _detail == null;
        _failed = false;
      });
    }
    try {
      final AdminUserDetail detail = await ref
          .read(adminServiceProvider)
          .loadUserDetail(widget.uid);
      final AppUser? actor =
          ref.read(authControllerProvider).asData?.value;
      final dynamic profile = detail.profile;
      final String username = profile.username is String
          ? profile.username as String
          : '';
      final List<UserReport> reports = actor == null || actor.isGuest
          ? const <UserReport>[]
          : await ref
                .read(adminServiceProvider)
                .loadReportsAboutUser(
                  adminUid: actor.id,
                  username: username,
                );
      final List<AdminActionEntry> audit = await ref
          .read(adminServiceProvider)
          .loadAuditForUser(widget.uid);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _reports = reports;
        _audit = audit;
        _loading = false;
        _failed = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  String _username() {
    final dynamic profile = _detail?.profile;
    if (profile is PublicProfile) return profile.username;
    return '';
  }

  bool _canReportCurrentUser() {
    final AppUser? actor = ref.read(authControllerProvider).asData?.value;
    if (actor == null || actor.isGuest) return false;
    if (actor.id == widget.uid) return false;
    return _username().trim().isNotEmpty;
  }

  Future<void> _run(Future<void> Function(AppUser actor) action) async {
    if (_busy) return;
    final AppUser? actor = _actor(ref);
    if (actor == null) return;
    setState(() => _busy = true);
    try {
      await action(actor);
      if (mounted) _doneToast(context);
      await _load();
    } on Object {
      if (mounted) _errorToast(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmAndRun(
    Future<void> Function(AppUser actor) action,
  ) async {
    if (_busy) return;
    final bool ok = await confirmAdminAction(context);
    if (!ok || !mounted) return;
    await _run(action);
  }

  Future<void> _banDialog() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController reasonController = TextEditingController();
    int? days = 7;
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
                  onPressed: busy || reasonController.text.trim().isEmpty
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
                                  targetUid: widget.uid,
                                  targetUsername: _username(),
                                  reason: reason,
                                  duration: days == null
                                      ? null
                                      : Duration(days: days!),
                                );
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                            if (mounted) _doneToast(context);
                            await _load();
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
    final AdminUserDetail? detail = _detail;
    final dynamic rawProfile = detail?.profile;
    final PublicProfile? profile = rawProfile is PublicProfile
        ? rawProfile
        : null;
    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.adminPanel),
        ),
        title: Text(l10n.adminUserTitle),
        actions: <Widget>[
          if (_canReportCurrentUser())
            IconButton(
              key: const ValueKey<String>('report-user-flag'),
              tooltip: l10n.reportUserAction,
              onPressed: () => unawaited(
                showUserReportSheet(context, username: _username()),
              ),
              icon: const Icon(AppIcons.flag, size: 20),
            ),
          IconButton(
            tooltip: l10n.adminUserLink,
            onPressed: () => context.push('/u/${widget.uid}'),
            icon: const Icon(AppIcons.export, size: 20),
          ),
          IconButton(
            tooltip: l10n.retry,
            onPressed: () => unawaited(_load()),
            icon: const Icon(AppIcons.refresh, size: 20),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: _loading && detail == null
            ? const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
              )
            : _failed && detail == null
            ? Center(
                child: AppErrorState(
                  icon: AppIcons.warningCircle,
                  message: l10n.errorLoad,
                  retryLabel: l10n.retry,
                  onRetry: () => unawaited(_load()),
                ),
              )
            : profile == null || detail == null
            ? Center(
                child: AppEmptyState(
                  icon: AppIcons.user,
                  message: l10n.adminUserNoResults,
                ),
              )
            : _body(
                context,
                l10n,
                detail,
                profile,
              ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    AppLocalizations l10n,
    AdminUserDetail detail,
    PublicProfile profile,
  ) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppNumbers numbers = appNumbersOf(context);
    final ModerationState moderation = detail.moderation;
    final bool banned = moderation.isBannedAt(DateTime.now().toUtc());
    final bool commentsBlocked = moderation.isCommentsBlockedAt(DateTime.now());
    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xxl,
          ),
          children: <Widget>[
            _DetailCard(
              title: l10n.adminUserPublicData,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      AdminAvatar(
                        avatarUrl: profile.avatar.isEmpty
                            ? null
                            : profile.avatar,
                        displayName: profile.displayName,
                        isAdmin: detail.isAdmin,
                        size: 56,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            AdminUsername(
                              username: profile.username,
                              isAdmin: detail.isAdmin,
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              profile.displayName,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    profile.bio.isEmpty ? l10n.adminUserBioEmpty : profile.bio,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: profile.bio.isEmpty
                          ? scheme.onSurfaceVariant
                          : null,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${l10n.adminUserJoined}: '
                    '${profile.joinedAt == null ? '—' : numbers.date(profile.joinedAt!.toLocal())}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      if (detail.isAdmin)
                        _InfoChip(label: l10n.adminUsersFilterAdmin),
                      if (banned)
                        _InfoChip(label: l10n.adminUsersFilterBanned),
                      if (moderation.hidden)
                        _InfoChip(label: l10n.adminUsersFilterHidden),
                      if (commentsBlocked)
                        _InfoChip(label: l10n.adminCommentsBlocked),
                      for (final String badge in detail.badges.ids)
                        UserBadgeChip(badgeId: badge),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailCard(
              title: l10n.adminUserStats,
              child: Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  _Metric(
                    label: l10n.publicStatHours,
                    value: numbers.text(
                      l10n.durationHoursShort(profile.totalSeconds ~/ 3600),
                    ),
                  ),
                  _Metric(
                    label: l10n.publicStatEpisodes,
                    value: numbers.integer(profile.totalEpisodes),
                  ),
                  _Metric(
                    label: l10n.leaderboardWeekly,
                    value: numbers.text(
                      l10n.durationHoursShort(profile.weeklySeconds ~/ 3600),
                    ),
                  ),
                  _Metric(
                    label: l10n.leaderboardEpisodesTab,
                    value: numbers.integer(profile.weeklyEpisodes),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailCard(
              title: l10n.badgesManageTitle,
              child: Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final UserBadgeDef def in kUserBadgeDefs)
                    _BadgeAction(
                      def: def,
                      granted: detail.badges.ids.contains(def.id),
                      busy: _busy,
                      onGrant: () => _confirmAndRun((AppUser actor) async {
                        await ref
                            .read(adminServiceProvider)
                            .setBadge(
                              actor: actor,
                              targetUid: widget.uid,
                              targetUsername: profile.username,
                              badgeId: def.id,
                              grant: true,
                            );
                      }),
                      onRevoke: () => _confirmAndRun((AppUser actor) async {
                        await ref
                            .read(adminServiceProvider)
                            .setBadge(
                              actor: actor,
                              targetUid: widget.uid,
                              targetUsername: profile.username,
                              badgeId: def.id,
                              grant: false,
                            );
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailCard(
              title: l10n.adminUserActions,
              child: Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  AppButton(
                    label: moderation.hidden
                        ? l10n.adminActionShow
                        : l10n.adminActionHide,
                    icon: moderation.hidden
                        ? AppIcons.eye
                        : AppIcons.eyeSlash,
                    compact: true,
                    variant: AppButtonVariant.secondary,
                    onPressed: _busy || detail.isAdmin
                        ? null
                        : () => _confirmAndRun((AppUser actor) async {
                            await ref
                                .read(adminServiceProvider)
                                .setHidden(
                                  actor: actor,
                                  targetUid: widget.uid,
                                  targetUsername: profile.username,
                                  hidden: !moderation.hidden,
                                );
                          }),
                  ),
                  AppButton(
                    label: l10n.adminActionClearAvatar,
                    icon: AppIcons.image,
                    compact: true,
                    variant: AppButtonVariant.secondary,
                    onPressed: _busy || detail.isAdmin || moderation.avatarCleared
                        ? null
                        : () => _confirmAndRun((AppUser actor) async {
                            await ref
                                .read(adminServiceProvider)
                                .clearAvatar(
                                  actor: actor,
                                  targetUid: widget.uid,
                                  targetUsername: profile.username,
                                );
                          }),
                  ),
                  AppButton(
                    label: l10n.adminActionClearCover,
                    icon: AppIcons.imageSquare,
                    compact: true,
                    variant: AppButtonVariant.secondary,
                    onPressed: _busy || detail.isAdmin || moderation.coverCleared
                        ? null
                        : () => _confirmAndRun((AppUser actor) async {
                            await ref
                                .read(adminServiceProvider)
                                .clearCover(
                                  actor: actor,
                                  targetUid: widget.uid,
                                  targetUsername: profile.username,
                                );
                          }),
                  ),
                  AppButton(
                    label: l10n.adminActionClearBio,
                    icon: AppIcons.fileText,
                    compact: true,
                    variant: AppButtonVariant.secondary,
                    onPressed: _busy || detail.isAdmin || moderation.bioCleared
                        ? null
                        : () => _confirmAndRun((AppUser actor) async {
                            await ref
                                .read(adminServiceProvider)
                                .clearBio(
                                  actor: actor,
                                  targetUid: widget.uid,
                                  targetUsername: profile.username,
                                );
                          }),
                  ),
                  AppButton(
                    label: commentsBlocked
                        ? l10n.adminCommentsAllow
                        : l10n.adminActionBlockComments,
                    icon: AppIcons.fileText,
                    compact: true,
                    variant: AppButtonVariant.secondary,
                    onPressed: _busy || detail.isAdmin
                        ? null
                        : () => _confirmAndRun((AppUser actor) async {
                            await ref
                                .read(adminServiceProvider)
                                .setCommentsBlocked(
                                  actor: actor,
                                  targetUid: widget.uid,
                                  targetUsername: profile.username,
                                  blocked: !commentsBlocked,
                                );
                          }),
                  ),
                  if (banned)
                    AppButton(
                      label: l10n.adminActionUnban,
                      icon: AppIcons.checkCircle,
                      compact: true,
                      variant: AppButtonVariant.secondary,
                      onPressed: _busy || detail.isAdmin
                          ? null
                          : () => _confirmAndRun((AppUser actor) async {
                              await ref
                                  .read(adminServiceProvider)
                                  .unbanUser(
                                    actor: actor,
                                    targetUid: widget.uid,
                                    targetUsername: profile.username,
                                  );
                            }),
                    )
                  else
                    AppButton(
                      label: l10n.adminActionBan,
                      icon: AppIcons.lockSimple,
                      compact: true,
                      variant: AppButtonVariant.destructive,
                      onPressed: _busy || detail.isAdmin ? null : _banDialog,
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailCard(
              title: l10n.adminUserReports,
              child: _reports.isEmpty
                  ? Text(
                      l10n.adminUserNoReports,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  : Column(
                      children: <Widget>[
                        for (final UserReport report in _reports)
                          InkWell(
                            borderRadius: AppRadii.mediumShape,
                            onTap: () =>
                                context.push('/admin/reports/${report.id}'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          reportTypeLabel(l10n, report.type),
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        Text(
                                          report.text,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    reportStatusLabel(l10n, report.status),
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: AppSpacing.md),
            _DetailCard(
              title: l10n.adminUserAudit,
              child: _audit.isEmpty
                  ? Text(
                      l10n.adminUserNoAudit,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  : Column(
                      children: <Widget>[
                        for (final AdminActionEntry entry in _audit.reversed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    adminActionLabel(l10n, entry.action),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                                if (entry.createdAt != null)
                                  Text(
                                    numbers.date(entry.createdAt!.toLocal()),
                                    style: theme.textTheme.labelSmall
                                        ?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                  ),
                              ],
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

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _BadgeAction extends StatelessWidget {
  const _BadgeAction({
    required this.def,
    required this.granted,
    required this.busy,
    required this.onGrant,
    required this.onRevoke,
  });

  final UserBadgeDef def;
  final bool granted;
  final bool busy;
  final VoidCallback onGrant;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        UserBadgeChip(badgeId: def.id),
        const SizedBox(width: AppSpacing.xs),
        AppButton(
          label: granted ? l10n.badgeRevoke : l10n.badgeGrant,
          compact: true,
          variant: granted
              ? AppButtonVariant.destructive
              : AppButtonVariant.secondary,
          onPressed: busy ? null : (granted ? onRevoke : onGrant),
        ),
      ],
    );
  }
}
