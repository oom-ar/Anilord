import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The one raised surface for content cards across the app.
///
/// It uses the same radius, hairline outline and quiet shadow everywhere, so
/// new screens look like part of the app without inventing their own style.
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.onTap,
    this.radius = AppRadii.large,
    this.highlighted = false,
    this.color,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;
  final bool highlighted;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool dark = theme.brightness == Brightness.dark;
    final Color background =
        color ??
        (dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLowest);
    final BorderRadius borderRadius = BorderRadius.all(Radius.circular(radius));
    final Color outline = highlighted
        ? scheme.primary.withValues(alpha: 0.55)
        : scheme.outlineVariant.withValues(alpha: dark ? 0.4 : 0.55);
    final Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: highlighted
            ? AppShadows.raised(theme.brightness)
            : const <BoxShadow>[],
      ),
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: borderRadius,
          side: BorderSide(
            color: outline,
            width: highlighted ? 1.2 : AppSizes.hairline,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    final Widget result = onTap == null
        ? surface
        : InkWell(
            onTap: onTap,
            borderRadius: borderRadius,
            child: surface,
          );
    return semanticLabel == null
        ? result
        : Semantics(button: onTap != null, label: semanticLabel, child: result);
  }
}

/// The app's shared linear progress bar with an optional centred value label.
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({
    required this.value,
    this.height = 8,
    this.color,
    this.label,
    this.trailing,
    super.key,
  });

  /// Progress between 0 and 1.
  final double value;
  final double height;
  final Color? color;
  final String? label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final double clamped = value.isNaN ? 0 : value.clamp(0.0, 1.0);
    final Color active = color ?? scheme.primary;
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final Widget bar = ClipRRect(
      borderRadius: AppRadii.pillShape,
      child: SizedBox(
        height: height,
        child: ColoredBox(
          color: scheme.onSurface.withValues(alpha: 0.1),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: clamped, end: clamped),
              duration: reduceMotion ? Duration.zero : AppDurations.normal,
              curve: AppCurves.standard,
              builder: (BuildContext context, double width, Widget? _) =>
                  FractionallySizedBox(
                    widthFactor: clamped,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: active),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
    if (label == null && trailing == null) return bar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        bar,
        if (label != null || trailing != null) ...<Widget>[
          const SizedBox(height: AppSpacing.xxs),
          Row(
            children: <Widget>[
              if (label != null)
                Expanded(
                  child: Text(
                    label!,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                const Spacer(),
              if (trailing != null) ...<Widget>[
                if (label != null) const SizedBox(width: AppSpacing.xs),
                Text(
                  trailing!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// A compact rarity / tier label that keeps the app's calm border language.
class AppTierChip extends StatelessWidget {
  const AppTierChip({
    required this.label,
    required this.color,
    this.icon,
    super.key,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadii.pillShape,
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// A soft tinted coin mark drawn in code: the game wallet's one currency icon.
class AppCoinMark extends StatelessWidget {
  const AppCoinMark({this.size = 22, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color coin = dark
        ? AppColors.coinOnDark
        : AppColors.coinOnLight;
    return Semantics(
      label: 'coin',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _CoinPainter(coin)),
      ),
    );
  }
}

class _CoinPainter extends CustomPainter {
  const _CoinPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2;
    final Paint body = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color.lerp(color, AppColors.mediaWhite, 0.35) ?? color,
          color,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, body);
    canvas.drawCircle(
      center,
      radius * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.1
        ..color = AppColors.mediaWhite.withValues(alpha: 0.55),
    );
    final Path diamond = Path()
      ..moveTo(center.dx, center.dy - radius * 0.38)
      ..lineTo(center.dx + radius * 0.28, center.dy)
      ..lineTo(center.dx, center.dy + radius * 0.38)
      ..lineTo(center.dx - radius * 0.28, center.dy)
      ..close();
    canvas.drawPath(
      diamond,
      Paint()..color = AppColors.mediaWhite.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_CoinPainter oldDelegate) => oldDelegate.color != color;
}
