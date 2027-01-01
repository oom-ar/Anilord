import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/features/admin/data/admin_providers.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/game/data/game_service.dart';
import 'package:anilord/features/game/presentation/game_cosmetics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class ProfileHeader extends ConsumerWidget {
  const ProfileHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppUser? user = ref.watch(authControllerProvider).asData?.value;
    if (user == null) return const SizedBox.shrink();

    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isGuest = user.isGuest;
    final String displayName = isGuest ? l10n.guestName : user.displayName;
    final String? username = isGuest ? null : user.username;
    final bool isAdmin = !isGuest && ref.watch(isAdminProvider).value == true;
    final GameEquipped equipped = isGuest
        ? const GameEquipped()
        : ref.watch(gameEquippedProvider).asData?.value ??
              const GameEquipped();

    return Column(
      children: <Widget>[
        Semantics(
          label: l10n.profilePhoto,
          button: !isGuest,
          child: InkWell(
            onTap: isGuest ? null : () => context.push(AppRoutes.profile),
            customBorder: const CircleBorder(),
            child: AdminAvatar(
              avatarUrl: user.avatarUrl,
              displayName: user.displayName,
              isAdmin: isAdmin,
              avatarFrame: equipped.avatarFrame,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (username != null) ...<Widget>[
          CosmeticNameRow(
            username: username,
            isAdmin: isAdmin,
            nameColor: equipped.nameColor,
            title: equipped.title,
            pinnedBadge: equipped.pinnedBadge,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
        ],
        Text(
          displayName,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: cosmeticNameColor(equipped.nameColor),
          ),
        ),
        if (isGuest)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpacing.md),
            child: FilledButton(
              onPressed: () => context.push(AppRoutes.signIn),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadii.pillShape,
                ),
                textStyle: theme.textTheme.labelLarge,
              ),
              child: Text(l10n.signInAction),
            ),
          ),
      ],
    );
  }
}
