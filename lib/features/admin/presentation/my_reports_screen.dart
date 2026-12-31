import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/admin/domain/admin_models.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

String reportTypeLabel(AppLocalizations l10n, UserReportType type) =>
    switch (type) {
      UserReportType.account => l10n.reportTypeAccount,
      UserReportType.sync => l10n.reportTypeSync,
      UserReportType.unethicalUser => l10n.reportTypeUnethical,
      UserReportType.other => l10n.reportTypeOther,
    };

String reportStatusLabel(AppLocalizations l10n, UserReportStatus status) =>
    switch (status) {
      UserReportStatus.incoming => l10n.reportStatusNew,
      UserReportStatus.reviewing => l10n.reportStatusReviewing,
      UserReportStatus.resolved => l10n.reportStatusResolved,
    };

/// «بلاغاتي»: the signed-in user's reports with their status and admin reply.
class MyReportsScreen extends ConsumerWidget {
  const MyReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppUser user =
        ref.watch(authControllerProvider).asData?.value ?? const AppUser.guest();
    final AsyncValue<List<UserReport>> reports = ref.watch(myReportsProvider);

    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.settings),
        ),
        title: Text(l10n.myReportsTitle),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: user.isGuest
            ? Center(
                child: AppEmptyState(
                  icon: AppIcons.lockSimple,
                  message: l10n.myReportsSignInRequired,
                  actionLabel: l10n.signInAction,
                  onAction: () => context.push(AppRoutes.signIn),
                ),
              )
            : reports.when(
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
                    onRetry: () => ref.invalidate(myReportsProvider),
                  ),
                ),
                data: (List<UserReport> list) {
                  if (list.isEmpty) {
                    return Center(
                      child: AppEmptyState(
                        icon: AppIcons.flag,
                        message: l10n.myReportsEmpty,
                      ),
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async => ref.invalidate(myReportsProvider),
                    child: Align(
                      alignment: AlignmentDirectional.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AppSizes.maxContentWidth,
                        ),
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            AppSpacing.md,
                            AppSpacing.md,
                            AppSpacing.md,
                            AppSpacing.xxl,
                          ),
                          itemCount: list.length,
                          separatorBuilder:
                              (BuildContext context, int index) =>
                                  const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (BuildContext context, int index) =>
                              _ReportCard(report: list[index], l10n: l10n),
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.l10n});

  final UserReport report;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool dark = theme.brightness == Brightness.dark;
    final String date = report.createdAt == null
        ? ''
        : appNumbersOf(context).date(report.createdAt!.toLocal());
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
                DecoratedBox(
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
                      reportStatusLabel(l10n, report.status),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: report.status == UserReportStatus.resolved
                            ? scheme.onSurfaceVariant
                            : scheme.primary,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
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
              reportTypeLabel(l10n, report.type),
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(report.text, style: theme.textTheme.bodyMedium),
            if (report.reportedUsername.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Icon(AppIcons.user, size: 15, color: scheme.onSurfaceVariant),
                  const SizedBox(width: AppSpacing.xxs),
                  AdminUsername(
                    username: report.reportedUsername,
                    isAdmin: false,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ],
            if (report.targetAdminUid.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Icon(
                    AppIcons.shieldCheck,
                    size: 15,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  InkWell(
                    borderRadius: AppRadii.pillShape,
                    onTap: () => context.push('/u/${report.targetAdminUid}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: AdminUsername(
                        username: report.targetAdminUsername,
                        isAdmin: true,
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
                      Row(
                        children: <Widget>[
                          Icon(
                            AppIcons.shieldCheck,
                            size: 16,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: AppSpacing.xxs),
                          Text(
                            l10n.reportReplyLabel,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        report.adminReply,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
