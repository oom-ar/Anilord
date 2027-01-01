import 'dart:async';
import 'dart:math' as math;

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/utils/motion.dart';
import 'package:anilord/core/widgets/app_avatar.dart';
import 'package:anilord/core/widgets/app_sheet.dart';
import 'package:anilord/features/admin/domain/user_badges.dart';
import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:anilord/features/game/presentation/game_art.dart';
import 'package:material_ui/material_ui.dart';

/// One shared shimmer driver for the admin gold handle. It sweeps for about a
/// second and then rests for several seconds, so long lists never repaint
/// continuously.
class _AdminShimmer extends StatefulWidget {
  const _AdminShimmer({
    required this.child,
    required this.base,
    required this.shine,
  });

  final Widget child;
  final Color base;
  final Color shine;

  @override
  State<_AdminShimmer> createState() => _AdminShimmerState();
}

class _AdminShimmerState extends State<_AdminShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (prefersReducedMotion(context)) {
      _timer?.cancel();
      _timer = null;
      _controller.stop();
      return;
    }
    _timer ??= Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted) return;
      _controller.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (prefersReducedMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final double t = _controller.value;
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (Rect bounds) => LinearGradient(
            colors: <Color>[widget.base, widget.shine, widget.base],
            stops: const <double>[0.28, 0.5, 0.72],
            begin: Alignment(-1.6 + 3.2 * t, 0),
            end: Alignment(-0.6 + 3.2 * t, 0),
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

/// Shows the name and the meaning of any badge in a calm dialog.
Future<void> showBadgeInfo(
  BuildContext context, {
  required String title,
  required String description,
}) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  return AppSheets.dialog<void>(
    context,
    title: title,
    message: description,
    primaryLabel: l10n.closeAction,
  );
}

/// Paints the admin seal: a scalloped blue seal with an inner ring, a white
/// check mark and a calm diagonal sheen. [progress] moves the sheen once per
/// cycle and stays at 0 when motion is reduced.
class _SealPainter extends CustomPainter {
  const _SealPainter({
    required this.light,
    required this.dark,
    required this.progress,
  });

  final Color light;
  final Color dark;
  final double progress;

  Path _sealPath(Offset center, double radius) {
    const int teeth = 12;
    final double outer = radius;
    final double innerRadius = radius * 0.9;
    final Path path = Path();
    const double step = (math.pi * 2) / teeth;
    const double startAngle = -math.pi / 2 - step / 2;
    for (int i = 0; i < teeth; i++) {
      final double a0 = startAngle + step * i;
      final double a1 = a0 + step;
      final Offset p0 =
          center + Offset(math.cos(a0) * innerRadius, math.sin(a0) * innerRadius);
      final Offset p1 =
          center + Offset(math.cos(a1) * innerRadius, math.sin(a1) * innerRadius);
      if (i == 0) {
        path.moveTo(p0.dx, p0.dy);
      }
      path.arcToPoint(
        p1,
        radius: Radius.circular(outer * 0.19),
        clockwise: true,
      );
    }
    path.close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.shortestSide / 2;
    final Path seal = _sealPath(center, radius);
    final Paint fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[light, dark],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawPath(seal, fill);

    // Thin inner ring keeps the seal crisp at small sizes.
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.055
      ..color = AppColors.mediaWhite.withValues(alpha: 0.28);
    canvas.drawCircle(center, radius * 0.74, ring);

    // Calm sheen clipped to the seal.
    if (progress > 0 && progress < 1) {
      canvas.save();
      canvas.clipPath(seal);
      final double x = size.width * (-1.2 + 2.4 * progress);
      final Paint sheen = Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            AppColors.mediaWhite.withValues(alpha: 0),
            AppColors.mediaWhite.withValues(alpha: 0.22),
            AppColors.mediaWhite.withValues(alpha: 0),
          ],
        ).createShader(
          Rect.fromLTWH(x - radius * 0.7, 0, radius * 1.4, size.height),
        );
      final Path band = Path()
        ..moveTo(x - radius * 0.35, 0)
        ..lineTo(x + radius * 0.3, 0)
        ..lineTo(x - radius * 0.1, size.height)
        ..lineTo(x - radius * 0.75, size.height)
        ..close();
      canvas.drawPath(band, sheen);
      canvas.restore();
    }

    // White check mark.
    final Paint check = Paint()
      ..color = AppColors.mediaWhite
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.19
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Path tick = Path()
      ..moveTo(center.dx - radius * 0.33, center.dy + radius * 0.02)
      ..lineTo(center.dx - radius * 0.08, center.dy + radius * 0.27)
      ..lineTo(center.dx + radius * 0.36, center.dy - radius * 0.24);
    canvas.drawPath(tick, check);
  }

  @override
  bool shouldRepaint(covariant _SealPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.light != light ||
      oldDelegate.dark != dark;
}

/// The shared verified admin seal. When [isAdmin] is false it renders
/// nothing, so every caller can place it without a branch. Long-pressing it
/// shows the badge name and its meaning.
class AdminVerifiedBadge extends StatefulWidget {
  const AdminVerifiedBadge({
    required this.isAdmin,
    this.size = 20,
    this.ringColor,
    super.key,
  });

  final bool isAdmin;
  final double size;

  /// A surface-coloured ring separates the seal from a photo behind it.
  final Color? ringColor;

  @override
  State<AdminVerifiedBadge> createState() => _AdminVerifiedBadgeState();
}

class _AdminVerifiedBadgeState extends State<AdminVerifiedBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.isAdmin || prefersReducedMotion(context)) {
      _timer?.cancel();
      _timer = null;
      _controller.stop();
      return;
    }
    _timer ??= Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted) return;
      _controller.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _showInfo() {
    final AppLocalizations l10n = AppLocalizations.of(context);
    showBadgeInfo(
      context,
      title: l10n.badgeAdminName,
      description: l10n.badgeAdminDesc,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isAdmin) return const SizedBox.shrink();
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color blue = dark
        ? AppColors.verifiedBlueOnDark
        : AppColors.verifiedBlueOnLight;
    final Color lightBlue = dark
        ? AppColors.verifiedBlueDeepOnDark
        : AppColors.verifiedBlueBrightOnLight;
    final Widget seal = AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return CustomPaint(
          size: Size.square(widget.size),
          painter: _SealPainter(
            light: lightBlue,
            dark: blue,
            progress: _controller.value,
          ),
        );
      },
    );
    final Widget tappable = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: _showInfo,
      child: seal,
    );
    final Color? ring = widget.ringColor;
    if (ring == null) return tappable;
    return DecoratedBox(
      decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
      child: Padding(padding: EdgeInsets.all(widget.size * 0.08), child: tappable),
    );
  }
}

/// The gold @username for admins and the ordinary handle for everyone else.
class AdminUsername extends StatelessWidget {
  const AdminUsername({
    required this.username,
    required this.isAdmin,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.nameColor = '',
    super.key,
  });

  final String username;
  final bool isAdmin;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  /// The equipped shop name colour item id, or empty for the default colour.
  final String nameColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextStyle base =
        style ??
        theme.textTheme.bodyMedium!.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );
    final bool dark = theme.brightness == Brightness.dark;
    final Color gold = dark
        ? AppColors.adminGoldOnDark
        : AppColors.adminGoldOnLight;
    final ShopItemDef? colorItem = kShopItemsById[nameColor];
    final TextStyle resolved = isAdmin
        ? base.copyWith(color: gold, fontWeight: FontWeight.w700)
        : (colorItem != null
              ? base.copyWith(
                  color: Color(colorItem.colors.first),
                  fontWeight: FontWeight.w700,
                )
              : base);
    final Widget text = KeyedSubtree(
      key: nameColor.isEmpty ? null : ValueKey<String>('name-color-$nameColor'),
      child: Text(
        '@$username',
        textDirection: TextDirection.ltr,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
        style: resolved,
      ),
    );
    if (!isAdmin) return text;
    return _AdminShimmer(
      base: gold,
      shine: dark ? AppColors.adminGoldShine : AppColors.adminGoldOnDark,
      child: text,
    );
  }
}

/// Avatar with the blue verified seal when the account is an admin.
class AdminAvatar extends StatelessWidget {
  const AdminAvatar({
    required this.avatarUrl,
    required this.displayName,
    required this.isAdmin,
    this.size = 88,
    this.cache,
    this.avatarFrame = '',
    super.key,
  });

  final String? avatarUrl;
  final String? displayName;
  final bool isAdmin;
  final double size;
  final AvatarImageCache? cache;

  /// The equipped shop photo frame item id, or empty for no frame.
  final String avatarFrame;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double badge = (size * 0.34).clamp(16.0, 30.0);
    return SizedBox(
      width: size + 4,
      height: size + 4,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          PositionedDirectional(
            top: 0,
            start: 0,
            child: AppAvatar(
              avatarUrl: avatarUrl,
              displayName: displayName,
              size: size,
              cache: cache,
            ),
          ),
          if (isAdmin)
            PositionedDirectional(
              end: -1,
              bottom: -1,
              child: AdminVerifiedBadge(
                isAdmin: true,
                size: badge,
                ringColor: scheme.surface,
              ),
            ),
          if (avatarFrame.isNotEmpty && kShopItemsById[avatarFrame] != null)
            Positioned.fill(
              child: IgnorePointer(
                child: FittedBox(
                  fit: BoxFit.fill,
                  child: KeyedSubtree(
                    key: ValueKey<String>('avatar-frame-$avatarFrame'),
                    child: GameItemArt(
                      item: kShopItemsById[avatarFrame]!,
                      size: 100,
                      onAvatar: true,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small granted badge. Long-pressing it shows its name and meaning.
class UserBadgeChip extends StatelessWidget {
  const UserBadgeChip({required this.badgeId, this.compact = false, super.key});

  final String badgeId;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final String label = userBadgeLabel(l10n, badgeId);
    final UserBadgeDef? def = userBadgeDef(badgeId);
    if (def == null) return const SizedBox.shrink();
    final Color color = userBadgeColor(context, badgeId);
    final Widget chip = DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 7 : 9,
          vertical: compact ? 2 : 4,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              badgeId == 'featured' ? AppIcons.starFilled : AppIcons.sparkle,
              size: compact ? 12 : 14,
              color: color,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: (compact ? theme.textTheme.labelSmall : theme.textTheme.labelMedium)
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => showBadgeInfo(
        context,
        title: label,
        description: userBadgeDescription(l10n, badgeId),
      ),
      child: chip,
    );
  }
}

/// The admin panel entry icon: a shield with a star, deliberately different
/// from the round verified seal, with a live count of new reports.
class AdminPanelIcon extends StatelessWidget {
  const AdminPanelIcon({this.count = 0, this.size = 26, super.key});

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppSemanticColors semantic = AppSemanticColors.of(context);
    return SizedBox(
      width: size + 8,
      height: size + 8,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: CustomPaint(
              painter: _ShieldStarPainter(
                fill: scheme.primary,
                star: scheme.onPrimary,
              ),
            ),
          ),
          if (count > 0)
            PositionedDirectional(
              end: -2,
              top: -2,
              child: Container(
                constraints: BoxConstraints(minWidth: size * 0.62),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: semantic.error,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: scheme.surface, width: 1.5),
                ),
                child: Text(
                  count > 99 ? '99+' : '$count',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.mediaWhite,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShieldStarPainter extends CustomPainter {
  const _ShieldStarPainter({required this.fill, required this.star});

  final Color fill;
  final Color star;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Path shield = Path()
      ..moveTo(w * 0.5, h * 0.04)
      ..lineTo(w * 0.9, h * 0.18)
      ..lineTo(w * 0.88, h * 0.56)
      ..quadraticBezierTo(w * 0.82, h * 0.85, w * 0.5, h * 0.97)
      ..quadraticBezierTo(w * 0.18, h * 0.85, w * 0.12, h * 0.56)
      ..lineTo(w * 0.1, h * 0.18)
      ..close();
    canvas.drawPath(shield, Paint()..color = fill);

    // Five-point star in the middle of the shield.
    final Path starPath = Path();
    final double cx = w * 0.5;
    final double cy = h * 0.47;
    final double outer = w * 0.24;
    final double inner = outer * 0.45;
    for (int i = 0; i < 10; i++) {
      final double r = i.isEven ? outer : inner;
      final double a = -math.pi / 2 + i * math.pi / 5;
      final Offset p = Offset(cx + math.cos(a) * r, cy + math.sin(a) * r);
      if (i == 0) {
        starPath.moveTo(p.dx, p.dy);
      } else {
        starPath.lineTo(p.dx, p.dy);
      }
    }
    starPath.close();
    canvas.drawPath(starPath, Paint()..color = star);
  }

  @override
  bool shouldRepaint(covariant _ShieldStarPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.star != star;
}
