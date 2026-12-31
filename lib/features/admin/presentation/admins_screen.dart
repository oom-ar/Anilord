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

/// The admins page: every account with an admins/{uid} document, live.
class AdminsScreen extends ConsumerWidget {
  const AdminsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppUser user =
        ref.watch(authControllerProvider).asData?.value ?? const AppUser.guest();
    final AsyncValue<List<AdminAccount>> admins = ref.watch(
      adminAccountsProvider,
    );

    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.settings),
        ),
        title: Text(l10n.adminsPageTitle),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: user.isGuest
            ? Center(
                child: AppEmptyState(
                  icon: AppIcons.lockSimple,
                  message: l10n.publicSignInRequired,
                  actionLabel: l10n.signInAction,
                  onAction: () => context.push(AppRoutes.signIn),
                ),
              )
            : admins.when(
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
                    onRetry: () => ref.invalidate(adminAccountsProvider),
                  ),
                ),
                data: (List<AdminAccount> list) => _body(
                  context,
                  ref,
                  list,
                  l10n,
                ),
              ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    List<AdminAccount> list,
    AppLocalizations l10n,
  ) {
    if (list.isEmpty) {
      return Center(
        child: AppEmptyState(
          icon: AppIcons.shieldCheck,
          message: l10n.adminsPageEmpty,
          actionLabel: l10n.retry,
          onAction: () => ref.invalidate(adminAccountsProvider),
        ),
      );
    }
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool dark = theme.brightness == Brightness.dark;
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(adminAccountsProvider),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) => Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xxl,
              ),
              itemCount: list.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (BuildContext context, int index) {
                final AdminAccount account = list[index];
                final bool hasName =
                    account.hasProfile && account.username.isNotEmpty;
                return Material(
                  color: dark
                      ? scheme.surfaceContainerHigh
                      : scheme.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.largeShape,
                    side: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: 0.16),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.push('/u/${account.uid}'),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.sm,
                        AppSpacing.sm,
                      ),
                      child: Row(
                        children: <Widget>[
                          AdminAvatar(
                            avatarUrl: account.avatar.isEmpty
                                ? null
                                : account.avatar,
                            displayName: hasName
                                ? account.displayName
                                : l10n.adminsPageFallbackName,
                            isAdmin: true,
                            size: 52,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                if (hasName)
                                  AdminUsername(
                                    username: account.username,
                                    isAdmin: true,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyLarge,
                                  )
                                else
                                  Text(
                                    l10n.adminsPageFallbackName,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                if (hasName && account.displayName.isNotEmpty)
                                  Text(
                                    account.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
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
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
