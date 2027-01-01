import 'dart:math' as math;

import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:material_ui/material_ui.dart';

/// Maps the catalog's abstract icon names to the app's one icon set.
IconData gameIcon(GameIcon icon) => switch (icon) {
  GameIcon.login => AppIcons.user,
  GameIcon.play => AppIcons.playCircle,
  GameIcon.movie => AppIcons.images,
  GameIcon.library => AppIcons.library,
  GameIcon.clock => AppIcons.clock,
  GameIcon.moon => AppIcons.moonStars,
  GameIcon.genres => AppIcons.squaresFour,
  GameIcon.vote => AppIcons.chartBar,
  GameIcon.comment => AppIcons.pencilSimple,
  GameIcon.season => AppIcons.stack,
  GameIcon.check => AppIcons.checkCircle,
  GameIcon.account => AppIcons.user,
  GameIcon.avatar => AppIcons.user,
  GameIcon.cover => AppIcons.image,
  GameIcon.bio => AppIcons.pencilSimple,
  GameIcon.frame => AppIcons.imageSquare,
  GameIcon.rank => AppIcons.star,
  GameIcon.shop => AppIcons.sparkle,
  GameIcon.badge => AppIcons.identificationBadge,
  GameIcon.secret => AppIcons.sparkle,
  GameIcon.gift => AppIcons.starFilled,
  GameIcon.fire => AppIcons.fire,
  GameIcon.star => AppIcons.star,
  GameIcon.television => AppIcons.television,
};

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t) ?? a;

/// One of the ten game badges, drawn in code with its own silhouette. The
/// shapes never copy the round toothed admin verification seal.
class GameBadgeMedal extends StatelessWidget {
  const GameBadgeMedal({
    required this.badge,
    this.size = 72,
    this.locked = false,
    super.key,
  });

  final GameBadgeDef badge;
  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color base = Color(dark ? badge.darkArgb : badge.lightArgb);
    final Color color = locked
        ? Color.lerp(base, Theme.of(context).colorScheme.surface, 0.62) ?? base
        : base;
    return Semantics(
      label: badge.id,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _BadgePainter(color, badge.shape, locked)),
      ),
    );
  }
}

class _BadgePainter extends CustomPainter {
  const _BadgePainter(this.color, this.shape, this.locked);

  final Color color;
  final int shape;
  final bool locked;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double r = size.shortestSide / 2;
    final Paint fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          _mix(color, AppColors.mediaWhite, 0.4),
          color,
          _mix(color, AppColors.mediaScrim, 0.22),
        ],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    final Paint ink = Paint()..color = AppColors.mediaWhite.withValues(alpha: 0.92);
    final Path p = Path();
    switch (shape) {
      case 0: // Shield
        p
          ..moveTo(c.dx - r * 0.72, c.dy - r * 0.6)
          ..lineTo(c.dx, c.dy - r * 0.86)
          ..lineTo(c.dx + r * 0.72, c.dy - r * 0.6)
          ..quadraticBezierTo(c.dx + r * 0.64, c.dy + r * 0.4, c.dx, c.dy + r * 0.88)
          ..quadraticBezierTo(c.dx - r * 0.64, c.dy + r * 0.4, c.dx - r * 0.72, c.dy - r * 0.6)
          ..close();
      case 1: // Hexagon
        for (int i = 0; i < 6; i++) {
          final double a = math.pi / 3 * i - math.pi / 2;
          final Offset pt = c + Offset(math.cos(a), math.sin(a)) * r * 0.86;
          i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
        }
        p.close();
      case 2: // Diamond
        p
          ..moveTo(c.dx, c.dy - r * 0.92)
          ..lineTo(c.dx + r * 0.78, c.dy)
          ..lineTo(c.dx, c.dy + r * 0.92)
          ..lineTo(c.dx - r * 0.78, c.dy)
          ..close();
      case 3: // Rounded square
        p.addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: r * 1.5, height: r * 1.5),
            Radius.circular(r * 0.36),
          ),
        );
      case 4: // Crescent
        p.addOval(Rect.fromCircle(center: c, radius: r * 0.82));
        p.addOval(
          Rect.fromCircle(
            center: c + Offset(r * 0.34, -r * 0.16),
            radius: r * 0.62,
          ),
        );
        p.fillType = PathFillType.evenOdd;
      case 5: // Ring with top notch
        p.addOval(Rect.fromCircle(center: c, radius: r * 0.86));
        p.addOval(Rect.fromCircle(center: c, radius: r * 0.46));
        p.fillType = PathFillType.evenOdd;
      case 6: // Ticket
        p
          ..moveTo(c.dx - r * 0.8, c.dy - r * 0.5)
          ..lineTo(c.dx + r * 0.8, c.dy - r * 0.5)
          ..quadraticBezierTo(c.dx + r * 0.55, c.dy, c.dx + r * 0.8, c.dy + r * 0.5)
          ..lineTo(c.dx - r * 0.8, c.dy + r * 0.5)
          ..quadraticBezierTo(c.dx - r * 0.55, c.dy, c.dx - r * 0.8, c.dy - r * 0.5)
          ..close();
      case 7: // Pentagon
        for (int i = 0; i < 5; i++) {
          final double a = math.pi * 2 / 5 * i - math.pi / 2;
          final Offset pt = c + Offset(math.cos(a), math.sin(a)) * r * 0.88;
          i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
        }
        p.close();
      case 8: // Eight-point bloom
        for (int i = 0; i < 16; i++) {
          final double a = math.pi * 2 / 16 * i - math.pi / 2;
          final double rr = i.isEven ? r * 0.9 : r * 0.66;
          final Offset pt = c + Offset(math.cos(a), math.sin(a)) * rr;
          i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
        }
        p.close();
      default: // Black crest: peak with two wings.
        p
          ..moveTo(c.dx, c.dy - r * 0.9)
          ..lineTo(c.dx + r * 0.5, c.dy - r * 0.2)
          ..lineTo(c.dx + r * 0.82, c.dy + r * 0.66)
          ..lineTo(c.dx, c.dy + r * 0.32)
          ..lineTo(c.dx - r * 0.82, c.dy + r * 0.66)
          ..lineTo(c.dx - r * 0.5, c.dy - r * 0.2)
          ..close();
    }
    canvas.drawShadow(p, AppColors.mediaScrim.withValues(alpha: 0.35), 3, false);
    canvas.drawPath(p, fill);
    if (locked) {
      canvas.drawCircle(c, r * 0.3, Paint()..color = AppColors.mediaScrim.withValues(alpha: 0.3));
    } else {
      // One small inner mark, different per shape, so the medal reads clearly.
      canvas.drawCircle(c, r * 0.2, ink);
      final double a = shape * 0.7;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * r * 0.3,
        r * 0.07,
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_BadgePainter old) =>
      old.color != color || old.shape != shape || old.locked != locked;
}

/// Draws any shop item from its code specification: frames, covers, name
/// colours, page backgrounds, entry effects, leaderboard frames, stickers and
/// utility marks. Nothing is loaded from an image asset.
class GameItemArt extends StatelessWidget {
  const GameItemArt({
    required this.item,
    this.size = 84,
    this.onAvatar = false,
    super.key,
  });

  final ShopItemDef item;
  final double size;
  final bool onAvatar;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool dark = theme.brightness == Brightness.dark;
    final List<Color> colors = <Color>[
      for (final int value in item.colors) Color(value),
    ];
    final Color primary = colors.first;
    final Color secondary = colors.length > 1 ? colors[1] : colors.first;
    final Color ink = dark ? AppColors.mediaWhite : theme.colorScheme.onSurface;
    switch (item.kind) {
      case ShopKind.frame:
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _FramePainter(primary, secondary, item.art, ink),
            child: onAvatar
                ? Center(
                    child: Icon(
                      AppIcons.user,
                      size: size * 0.4,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                : null,
          ),
        );
      case ShopKind.cover:
      case ShopKind.profileBackground:
        return ClipRRect(
          borderRadius: AppRadii.mediumShape,
          child: SizedBox(
            width: size,
            height: item.kind == ShopKind.cover ? size * 0.55 : size * 0.62,
            child: CustomPaint(
              painter: _ScenePainter(primary, secondary, item.art, ink),
            ),
          ),
        );
      case ShopKind.title:
        return Container(
          width: size,
          height: size * 0.5,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: AppRadii.mediumShape,
            color: primary.withValues(alpha: 0.14),
            border: Border.all(color: primary.withValues(alpha: 0.5)),
          ),
          child: Text(
            item.titleAr,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.rtl,
            style: theme.textTheme.labelMedium?.copyWith(
              color: primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      case ShopKind.nameColor:
        return Container(
          width: size,
          height: size * 0.5,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: AppRadii.mediumShape,
            color: theme.colorScheme.surfaceContainerHighest,
            border: Border.all(color: primary.withValues(alpha: 0.5)),
          ),
          child: Text(
            'أحمد',
            style: theme.textTheme.titleMedium?.copyWith(
              color: primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      case ShopKind.entryEffect:
        return SizedBox(
          width: size,
          height: size * 0.55,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              for (int i = 0; i < 5; i++)
                Transform.translate(
                  offset: Offset(
                    math.cos(item.art + i * 1.3) * size * 0.24,
                    math.sin(item.art + i * 1.3) * size * 0.16,
                  ),
                  child: Icon(
                    i.isEven ? AppIcons.sparkle : AppIcons.star,
                    size: size * (i.isEven ? 0.22 : 0.14),
                    color: (i.isEven ? primary : secondary).withValues(
                      alpha: 0.7 + i * 0.05,
                    ),
                  ),
                ),
              Icon(AppIcons.sparkle, size: size * 0.3, color: primary),
            ],
          ),
        );
      case ShopKind.leaderboardFrame:
        return Container(
          width: size,
          height: size * 0.45,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: AppRadii.mediumShape,
            border: Border.all(color: primary, width: 2),
            gradient: LinearGradient(
              colors: <Color>[
                primary.withValues(alpha: 0.18),
                secondary.withValues(alpha: 0.1),
              ],
            ),
          ),
          child: Icon(AppIcons.star, color: primary, size: size * 0.24),
        );
      case ShopKind.commentSticker:
        final BorderRadiusGeometry radius = switch (item.art) {
          0 => AppRadii.smallShape,
          1 => AppRadii.pillShape,
          2 => AppRadii.mediumShape,
          3 => const BorderRadiusDirectional.only(
            topStart: Radius.circular(12),
            topEnd: Radius.circular(12),
            bottomEnd: Radius.circular(12),
          ),
          _ => AppRadii.smallShape,
        };
        return Container(
          width: size * 0.62,
          height: size * 0.42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: <Color>[primary, secondary]),
            borderRadius: radius,
          ),
          child: Text(
            item.glyph,
            style: theme.textTheme.labelMedium?.copyWith(
              color: AppColors.mediaWhite,
              fontWeight: FontWeight.w800,
            ),
          ),
        );
      case ShopKind.utility:
        return Container(
          width: size * 0.62,
          height: size * 0.62,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: primary.withValues(alpha: 0.16),
            border: Border.all(color: primary.withValues(alpha: 0.55)),
          ),
          child: Icon(
            item.art == 0 ? AppIcons.shieldCheck : AppIcons.shuffle,
            size: size * 0.32,
            color: primary,
          ),
        );
    }
  }
}

/// A full-bleed shop scene (cover or page background) that fills its box.
class GameSceneArt extends StatelessWidget {
  const GameSceneArt({required this.item, this.borderRadius, super.key});

  final ShopItemDef item;
  final BorderRadiusGeometry? borderRadius;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool dark = theme.brightness == Brightness.dark;
    final List<Color> colors = <Color>[
      for (final int value in item.colors) Color(value),
    ];
    final Color primary = colors.first;
    final Color secondary = colors.length > 1 ? colors[1] : colors.first;
    final Color ink = dark ? AppColors.mediaWhite : theme.colorScheme.onSurface;
    final Widget scene = SizedBox.expand(
      child: CustomPaint(
        painter: _ScenePainter(primary, secondary, item.art, ink),
      ),
    );
    final BorderRadiusGeometry? radius = borderRadius;
    return radius == null
        ? scene
        : ClipRRect(borderRadius: radius, child: scene);
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter(this.primary, this.secondary, this.style, this.ink);

  final Color primary;
  final Color secondary;
  final int style;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final RRect outer = RRect.fromRectAndRadius(
      rect,
      Radius.circular(style == 0 ? size.width / 2 : size.width * 0.24),
    );
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.085
      ..shader = SweepGradient(
        colors: <Color>[primary, secondary, primary],
      ).createShader(rect);
    canvas.drawRRect(outer.deflate(size.width * 0.05), stroke);
    if (style == 1 || style == 3) {
      canvas.drawRRect(
        outer.deflate(size.width * 0.16),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * 0.03
          ..color = secondary.withValues(alpha: 0.75),
      );
    }
    if (style == 2 || style == 4 || style == 5) {
      final int petals = style == 2 ? 8 : (style == 4 ? 12 : 6);
      for (int i = 0; i < petals; i++) {
        final double a = math.pi * 2 * i / petals;
        final Offset point =
            rect.center + Offset(math.cos(a), math.sin(a)) * size.width * 0.4;
        canvas.drawCircle(
          point,
          size.width * (style == 5 ? 0.075 : 0.045),
          Paint()..color = (i.isEven ? primary : secondary).withValues(alpha: 0.95),
        );
      }
    }
    if (style == 3) {
      final Path diamond = Path()
        ..moveTo(size.width * 0.5, size.height * 0.02)
        ..lineTo(size.width * 0.72, size.height * 0.12)
        ..lineTo(size.width * 0.5, size.height * 0.22)
        ..lineTo(size.width * 0.28, size.height * 0.12)
        ..close();
      canvas.drawPath(diamond, Paint()..color = secondary);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.primary != primary ||
      old.secondary != secondary ||
      old.style != style ||
      old.ink != ink;
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.primary, this.secondary, this.style, this.ink);

  final Color primary;
  final Color secondary;
  final int style;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            _mix(primary, AppColors.mediaScrim, 0.35),
            primary,
            _mix(secondary, AppColors.mediaScrim, 0.25),
          ],
        ).createShader(rect),
    );
    final Paint soft = Paint()..color = secondary.withValues(alpha: 0.5);
    final Paint glow = Paint()..color = AppColors.mediaWhite.withValues(alpha: 0.22);
    switch (style % 5) {
      case 0: // waves
        for (int i = 0; i < 3; i++) {
          final Path p = Path()..moveTo(0, size.height * (0.55 + i * 0.12));
          for (double x = 0; x <= size.width; x += size.width / 8) {
            p.quadraticBezierTo(
              x + size.width / 16,
              size.height * (0.5 + i * 0.12),
              x + size.width / 8,
              size.height * (0.55 + i * 0.12),
            );
          }
          p
            ..lineTo(size.width, size.height)
            ..lineTo(0, size.height)
            ..close();
          canvas.drawPath(
            p,
            Paint()
              ..color = AppColors.mediaWhite.withValues(
                alpha: 0.14 + i * 0.06,
              ),
          );
        }
      case 1: // dawn sun
        canvas.drawCircle(
          Offset(size.width * 0.5, size.height * 0.62),
          size.width * 0.22,
          Paint()..color = AppColors.mediaWhite.withValues(alpha: 0.4),
        );
        canvas.drawRect(
          Rect.fromLTWH(0, size.height * 0.72, size.width, size.height * 0.28),
          soft,
        );
      case 2: // peaks
        final Path m = Path()
          ..moveTo(0, size.height)
          ..lineTo(size.width * 0.28, size.height * 0.34)
          ..lineTo(size.width * 0.48, size.height * 0.66)
          ..lineTo(size.width * 0.72, size.height * 0.26)
          ..lineTo(size.width, size.height)
          ..close();
        canvas.drawPath(m, soft);
      case 3: // stars
        for (int i = 0; i < 14; i++) {
          final double x = (i * 37 % 100) / 100 * size.width;
          final double y = (i * 53 % 100) / 100 * size.height;
          canvas.drawCircle(
            Offset(x, y),
            i % 3 == 0 ? 1.8 : 1.1,
            glow,
          );
        }
      default: // petals
        for (int i = 0; i < 10; i++) {
          final double x = (i * 41 % 100) / 100 * size.width;
          final double y = (i * 67 % 100) / 100 * size.height;
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(i * 0.7);
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: 7, height: 3.5),
            i.isEven ? soft : glow,
          );
          canvas.restore();
        }
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.primary != primary ||
      old.secondary != secondary ||
      old.style != style;
}

String rarityLabel(ShopRarity rarity, bool ar) => switch (rarity) {
  ShopRarity.normal => ar ? 'عادي' : 'Normal',
  ShopRarity.featured => ar ? 'مميز' : 'Featured',
  ShopRarity.legendary => ar ? 'أسطوري' : 'Legendary',
};

String kindLabel(ShopKind kind, bool ar) => switch (kind) {
  ShopKind.frame => ar ? 'إطارات الصورة' : 'Photo frames',
  ShopKind.title => ar ? 'الألقاب' : 'Titles',
  ShopKind.cover => ar ? 'الأغلفة' : 'Covers',
  ShopKind.nameColor => ar ? 'ألوان الاسم' : 'Name colours',
  ShopKind.profileBackground => ar ? 'خلفيات الصفحة' : 'Page backgrounds',
  ShopKind.entryEffect => ar ? 'تأثيرات الدخول' : 'Entry effects',
  ShopKind.leaderboardFrame => ar ? 'إطارات المتصدرين' : 'Leaderboard frames',
  ShopKind.commentSticker => ar ? 'ملصقات التعليقات' : 'Comment stickers',
  ShopKind.utility => ar ? 'أدوات مفيدة' : 'Utilities',
};

String itemName(ShopItemDef item, bool ar) => ar ? item.titleAr : item.titleEn;

String taskName(TaskDef task, bool ar) => ar ? task.titleAr : task.titleEn;
String taskDescription(TaskDef task, bool ar) => ar ? task.descAr : task.descEn;
String badgeName(GameBadgeDef badge, bool ar) => ar ? badge.titleAr : badge.titleEn;
String badgeDescription(GameBadgeDef badge, bool ar) =>
    ar ? badge.descAr : badge.descEn;

String sectionLabel(TaskSection section, bool ar) => switch (section) {
  TaskSection.daily => ar ? 'يومية' : 'Daily',
  TaskSection.weekly => ar ? 'أسبوعية' : 'Weekly',
  TaskSection.monthly => ar ? 'شهرية' : 'Monthly',
  TaskSection.yearly => ar ? 'سنوية' : 'Yearly',
  TaskSection.once => ar ? 'مرة واحدة' : 'One-time',
};

String difficultyLabel(TaskDifficulty d, bool ar) => switch (d) {
  TaskDifficulty.easy => ar ? 'سهلة' : 'Easy',
  TaskDifficulty.medium => ar ? 'متوسطة' : 'Medium',
  TaskDifficulty.hard => ar ? 'صعبة' : 'Hard',
};

String formatDuration(Duration d, bool ar) {
  if (d.inDays > 0) return ar ? '${d.inDays} ي' : '${d.inDays}d';
  if (d.inHours > 0) return ar ? '${d.inHours} س' : '${d.inHours}h';
  if (d.inMinutes > 0) return ar ? '${d.inMinutes} د' : '${d.inMinutes}m';
  return ar ? 'أقل من دقيقة' : '<1m';
}

String _arCount(int n, String one, String two, String few, String many) {
  if (n == 1) return one;
  if (n == 2) return two;
  if (n >= 3 && n <= 10) return '$n $few';
  return '$n $many';
}

/// Full Arabic/English duration for the period renewal line, e.g.
/// «يوم و4 ساعات» or «4 ساعات».
String formatPeriodDuration(Duration d, bool ar) {
  int days = d.inDays;
  int hours = d.inHours % 24;
  int minutes = d.inMinutes % 60;
  if (d.isNegative) {
    days = 0;
    hours = 0;
    minutes = 0;
  }
  if (ar) {
    final List<String> parts = <String>[];
    if (days > 0) {
      parts.add(_arCount(days, 'يوم', 'يومان', 'أيام', 'يوماً'));
    }
    if (hours > 0) {
      parts.add(_arCount(hours, 'ساعة', 'ساعتان', 'ساعات', 'ساعة'));
    }
    if (parts.isEmpty) {
      if (minutes > 0) {
        parts.add(_arCount(minutes, 'دقيقة', 'دقيقتان', 'دقائق', 'دقيقة'));
      } else {
        return 'أقل من دقيقة';
      }
    }
    return parts.join(' و');
  }
  final List<String> parts = <String>[];
  if (days > 0) parts.add('$days ${days == 1 ? 'day' : 'days'}');
  if (hours > 0) parts.add('$hours ${hours == 1 ? 'hour' : 'hours'}');
  if (parts.isEmpty) {
    if (minutes <= 0) return 'less than a minute';
    parts.add('$minutes ${minutes == 1 ? 'minute' : 'minutes'}');
  }
  return parts.join(' ');
}

/// One renewal line per task section instead of repeating it on every card.
/// Once-only tasks have no period and return null.
String? periodRenewalLabel(TaskSection section, DateTime now, bool ar) {
  final DateTime utc = now.toUtc();
  final String duration;
  switch (section) {
    case TaskSection.daily:
      duration = formatPeriodDuration(endOfDayUtc(utc).difference(utc), ar);
      return ar ? 'تتجدد خلال $duration' : 'Renews in $duration';
    case TaskSection.weekly:
      duration = formatPeriodDuration(endOfWeekUtc(utc).difference(utc), ar);
      return ar ? 'تنتهي خلال $duration' : 'Ends in $duration';
    case TaskSection.monthly:
      duration = formatPeriodDuration(endOfMonthUtc(utc).difference(utc), ar);
      return ar ? 'تنتهي خلال $duration' : 'Ends in $duration';
    case TaskSection.yearly:
      duration = formatPeriodDuration(endOfYearUtc(utc).difference(utc), ar);
      return ar ? 'تنتهي خلال $duration' : 'Ends in $duration';
    case TaskSection.once:
      return null;
  }
}

String formatCoins(int value) {
  final String raw = value.abs().toString();
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) out.write(',');
    out.write(raw[i]);
  }
  return '${value < 0 ? '-' : ''}$out';
}
