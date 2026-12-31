import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// One badge an admin can grant to an account. Colours stay away from the
/// admin blue and the weekly gold so the three marks are easy to tell apart.
class UserBadgeDef {
  const UserBadgeDef({
    required this.id,
    required this.light,
    required this.dark,
  });

  final String id;
  final Color light;
  final Color dark;
}

const List<UserBadgeDef> kUserBadgeDefs = <UserBadgeDef>[
  UserBadgeDef(
    id: 'featured',
    light: AppColors.badgeFeaturedOnLight,
    dark: AppColors.badgeFeaturedOnDark,
  ),
  UserBadgeDef(
    id: 'supporter',
    light: AppColors.badgeSupporterOnLight,
    dark: AppColors.badgeSupporterOnDark,
  ),
];

UserBadgeDef? userBadgeDef(String id) {
  for (final UserBadgeDef def in kUserBadgeDefs) {
    if (def.id == id) return def;
  }
  return null;
}

String userBadgeLabel(AppLocalizations l10n, String id) => switch (id) {
  'featured' => l10n.badgeFeatured,
  'supporter' => l10n.badgeSupporter,
  _ => id,
};

String userBadgeDescription(AppLocalizations l10n, String id) => switch (id) {
  'featured' => l10n.badgeFeaturedDesc,
  'supporter' => l10n.badgeSupporterDesc,
  _ => '',
};

Color userBadgeColor(BuildContext context, String id) {
  final bool dark = Theme.of(context).brightness == Brightness.dark;
  final UserBadgeDef? def = userBadgeDef(id);
  if (def == null) return Theme.of(context).colorScheme.primary;
  return dark ? def.dark : def.light;
}
