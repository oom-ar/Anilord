import 'dart:async';

import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/utils/motion.dart';
import 'package:anilord/core/widgets/app_avatar.dart';
import 'package:material_ui/material_ui.dart';

/// One shared shimmer driver for the admin gold handle and the blue
/// verification mark. It sweeps for about a second and then rests for several
/// seconds, so long lists never repaint continuously.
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

/// The shared verified check mark. When [isAdmin] is false it renders nothing,
/// so every caller can place it without a branch.
class AdminVerifiedBadge extends StatelessWidget {
  const AdminVerifiedBadge({
    required this.isAdmin,
    this.size = 20,
    this.ringColor,
    super.key,
  });

  final bool isAdmin;
  final double size;

  /// A surface-coloured ring separates the mark from a photo behind it.
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    if (!isAdmin) return const SizedBox.shrink();
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color blue = dark
        ? AppColors.verifiedBlueOnDark
        : AppColors.verifiedBlueOnLight;
    final Widget mark = _AdminShimmer(
      base: blue,
      shine: AppColors.verifiedBlueShine,
      child: Icon(AppIcons.checkCircleFill, size: size, color: blue),
    );
    final Color? ring = ringColor;
    if (ring == null) return mark;
    return DecoratedBox(
      decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
      child: Padding(padding: EdgeInsets.all(size * 0.1), child: mark),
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
    super.key,
  });

  final String username;
  final bool isAdmin;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextStyle base =
        style ?? theme.textTheme.bodyMedium!.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );
    final bool dark = theme.brightness == Brightness.dark;
    final Color gold = dark
        ? AppColors.adminGoldOnDark
        : AppColors.adminGoldOnLight;
    final Widget text = Text(
      '@$username',
      textDirection: TextDirection.ltr,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      style: isAdmin
          ? base.copyWith(color: gold, fontWeight: FontWeight.w700)
          : base,
    );
    if (!isAdmin) return text;
    return _AdminShimmer(
      base: gold,
      shine: dark ? AppColors.adminGoldShine : AppColors.adminGoldOnDark,
      child: text,
    );
  }
}

/// Avatar with the blue verification mark when the account is an admin.
class AdminAvatar extends StatelessWidget {
  const AdminAvatar({
    required this.avatarUrl,
    required this.displayName,
    required this.isAdmin,
    this.size = 88,
    this.cache,
    super.key,
  });

  final String? avatarUrl;
  final String? displayName;
  final bool isAdmin;
  final double size;
  final AvatarImageCache? cache;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double badge = (size * 0.3).clamp(15.0, 28.0);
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
        ],
      ),
    );
  }
}
