import 'dart:math' as math;

import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/utils/motion.dart';
import 'package:anilord/features/admin/presentation/widgets/admin_identity.dart';
import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:anilord/features/game/presentation/game_art.dart';
import 'package:material_ui/material_ui.dart';

/// The text colour of an equipped name colour item, or null when none is set.
Color? cosmeticNameColor(String itemId) {
  final ShopItemDef? item = kShopItemsById[itemId];
  if (item == null || item.kind != ShopKind.nameColor) return null;
  return Color(item.colors.first);
}

/// The store title of an equipped title item, or null when none is set.
String? cosmeticTitle(ShopItemDef? item, bool ar) {
  if (item == null || item.kind != ShopKind.title) return null;
  return itemName(item, ar);
}

/// A short chip with the equipped title, drawn with the item's own colour.
class CosmeticTitleBadge extends StatelessWidget {
  const CosmeticTitleBadge({
    required this.item,
    this.ar = true,
    this.compact = true,
    this.textAlign,
    super.key,
  });

  final ShopItemDef item;
  final bool ar;
  final bool compact;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color color = Color(item.colors.first);
    return Container(
      key: ValueKey<String>('title-${item.id}'),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.pillShape,
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        itemName(item, ar),
        textAlign: textAlign,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: (compact
                ? theme.textTheme.labelSmall
                : theme.textTheme.labelMedium)
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A granted admin badge or an earned game badge pinned next to the name.
class CosmeticPinnedBadge extends StatelessWidget {
  const CosmeticPinnedBadge({
    required this.badgeId,
    this.size = 18,
    super.key,
  });

  final String badgeId;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (badgeId.isEmpty) return const SizedBox.shrink();
    final GameBadgeDef? game = kGameBadgesById[badgeId];
    if (game != null) {
      return KeyedSubtree(
        key: ValueKey<String>('pinned-badge-$badgeId'),
        child: GameBadgeMedal(badge: game, size: size),
      );
    }
    if (badgeId == 'featured' || badgeId == 'supporter') {
      return KeyedSubtree(
        key: ValueKey<String>('pinned-badge-$badgeId'),
        child: UserBadgeChip(badgeId: badgeId, compact: true),
      );
    }
    return const SizedBox.shrink();
  }
}

/// The username with an equipped title, name colour and pinned badge: the
/// same row used on the settings header, profile, public page, leaderboard
/// and comments so one equipped item looks the same everywhere.
class CosmeticNameRow extends StatelessWidget {
  const CosmeticNameRow({
    required this.username,
    required this.isAdmin,
    this.nameColor = '',
    this.title = '',
    this.pinnedBadge = '',
    this.style,
    this.textAlign,
    this.mainAxisAlignment = MainAxisAlignment.center,
    this.maxLines,
    this.overflow,
    this.compact = true,
    super.key,
  });

  final String username;
  final bool isAdmin;
  final String nameColor;
  final String title;
  final String pinnedBadge;
  final TextStyle? style;
  final TextAlign? textAlign;
  final MainAxisAlignment mainAxisAlignment;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bool ar = Localizations.localeOf(context).languageCode == 'ar';
    final ShopItemDef? titleItem = kShopItemsById[title];
    final bool hasTitle = titleItem != null && titleItem.kind == ShopKind.title;
    final bool hasPinned = pinnedBadge.isNotEmpty;
    final Widget name = AdminUsername(
      username: username,
      isAdmin: isAdmin,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      nameColor: nameColor,
    );
    if (!hasTitle && !hasPinned) return name;
    final WrapAlignment wrapAlignment = switch (mainAxisAlignment) {
      MainAxisAlignment.start => WrapAlignment.start,
      MainAxisAlignment.end => WrapAlignment.end,
      _ => WrapAlignment.center,
    };
    return Wrap(
      alignment: wrapAlignment,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.xs,
      runSpacing: 2,
      children: <Widget>[
        if (hasTitle)
          CosmeticTitleBadge(item: titleItem, ar: ar, compact: compact),
        name,
        if (hasPinned) CosmeticPinnedBadge(badgeId: pinnedBadge, size: 18),
      ],
    );
  }
}

/// Plays the equipped entry effect once when a public page opens. With
/// reduced motion, or without an effect item, it draws nothing.
class CosmeticEntryEffect extends StatefulWidget {
  const CosmeticEntryEffect({required this.effectId, super.key});

  final String effectId;

  @override
  State<CosmeticEntryEffect> createState() => _CosmeticEntryEffectState();
}

class _CosmeticEntryEffectState extends State<CosmeticEntryEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ShopItemDef? item = kShopItemsById[widget.effectId];
    if (item == null ||
        item.kind != ShopKind.entryEffect ||
        prefersReducedMotion(context)) {
      _controller.stop();
      return;
    }
    if (_controller.isDismissed) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ShopItemDef? item = kShopItemsById[widget.effectId];
    if (item == null || item.kind != ShopKind.entryEffect) {
      return const SizedBox.shrink();
    }
    final Color primary = Color(item.colors.first);
    final Color secondary = item.colors.length > 1
        ? Color(item.colors[1])
        : primary;
    return IgnorePointer(
      key: ValueKey<String>('entry-effect-${item.id}'),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? _) {
          final double t = Curves.easeOutCubic.transform(_controller.value);
          final double fade = _controller.value >= 1
              ? 0
              : math.sin(math.pi * _controller.value);
          return Opacity(
            opacity: fade.clamp(0.0, 1.0),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                for (int i = 0; i < 10; i++)
                  Transform.translate(
                    offset: Offset(
                      math.cos(item.art + i * 0.9) * 90 * t,
                      math.sin(item.art + i * 0.9) * 46 * t,
                    ),
                    child: Icon(
                      i.isEven ? AppIcons.sparkle : AppIcons.star,
                      size: i.isEven ? 18 : 12,
                      color: (i.isEven ? primary : secondary).withValues(
                        alpha: 0.9,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Wraps a leaderboard card with the equipped card frame colours.
class LeaderboardCardFrame extends StatelessWidget {
  const LeaderboardCardFrame({
    required this.frameId,
    required this.child,
    super.key,
  });

  final String frameId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ShopItemDef? item = kShopItemsById[frameId];
    if (item == null || item.kind != ShopKind.leaderboardFrame) return child;
    final Color primary = Color(item.colors.first);
    final Color secondary = item.colors.length > 1
        ? Color(item.colors[1])
        : primary;
    return DecoratedBox(
      key: ValueKey<String>('leaderboard-frame-${item.id}'),
      decoration: BoxDecoration(
        borderRadius: AppRadii.largeShape,
        gradient: LinearGradient(
          colors: <Color>[
            primary.withValues(alpha: 0.16),
            secondary.withValues(alpha: 0.08),
          ],
        ),
        border: Border.all(color: primary.withValues(alpha: 0.85), width: 1.8),
      ),
      child: child,
    );
  }
}

/// Wraps a comment text with the equipped sticker colours and bubble shape.
class CosmeticCommentBubble extends StatelessWidget {
  const CosmeticCommentBubble({
    required this.stickerId,
    required this.child,
    super.key,
  });

  final String stickerId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ShopItemDef? item = kShopItemsById[stickerId];
    if (item == null || item.kind != ShopKind.commentSticker) {
      final ThemeData theme = Theme.of(context);
      final ColorScheme scheme = theme.colorScheme;
      return DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
          borderRadius: AppRadii.mediumShape,
        ),
        child: child,
      );
    }
    final Color primary = Color(item.colors.first);
    final Color secondary = item.colors.length > 1
        ? Color(item.colors[1])
        : primary;
    final BorderRadiusGeometry radius = switch (item.art) {
      0 => AppRadii.smallShape,
      1 => AppRadii.pillShape,
      2 => AppRadii.mediumShape,
      3 => const BorderRadiusDirectional.only(
        topStart: Radius.circular(14),
        topEnd: Radius.circular(14),
        bottomEnd: Radius.circular(14),
      ),
      _ => AppRadii.mediumShape,
    };
    return DecoratedBox(
      key: ValueKey<String>('comment-sticker-${item.id}'),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          primary.withValues(alpha: 0.14),
          Theme.of(context).colorScheme.surface,
        ),
        borderRadius: radius,
        border: Border.all(color: secondary.withValues(alpha: 0.55)),
      ),
      child: Stack(
        children: <Widget>[
          child,
          if (item.glyph.isNotEmpty)
            PositionedDirectional(
              top: 2,
              end: 6,
              child: Text(
                item.glyph,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The backdrop of a public page: an equipped page background scene behind
/// the content, or nothing when none is equipped.
class CosmeticPageBackground extends StatelessWidget {
  const CosmeticPageBackground({
    required this.backgroundId,
    required this.child,
    super.key,
  });

  final String backgroundId;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ShopItemDef? item = kShopItemsById[backgroundId];
    if (item == null || item.kind != ShopKind.profileBackground) return child;
    return Stack(
      key: ValueKey<String>('page-background-${item.id}'),
      children: <Widget>[
        Positioned.fill(
          child: IgnorePointer(
            child: Opacity(
              opacity: 0.28,
              child: GameSceneArt(item: item),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Keeps the fallback background colour import used by callers that build
/// comments outside a themed surface.
const Color kCosmeticInkFallback = AppColors.mediaWhite;
