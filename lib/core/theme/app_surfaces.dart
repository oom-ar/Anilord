import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One set of surface, divider and gradient tokens for the three appearances.
///
/// Every colour is either the exact page background or a transparent version
/// of it, so gradients never end in a slightly different shade than the page
/// they sit on. Registered as a [ThemeExtension] so the values interpolate
/// during an animated theme switch.
@immutable
class AppSurfaces extends ThemeExtension<AppSurfaces> {
  const AppSurfaces({
    required this.background,
    required this.surface,
    required this.surfaceVariant,
    required this.elevated,
    required this.outline,
    required this.divider,
    required this.scrim,
    required this.dividerThickness,
  });

  final Color background;
  final Color surface;
  final Color surfaceVariant;
  final Color elevated;
  final Color outline;
  final Color divider;
  final Color scrim;
  final double dividerThickness;

  static AppSurfaces fromScheme({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color background,
    required bool amoled,
  }) {
    final bool isDark = brightness == Brightness.dark;
    return AppSurfaces(
      background: background,
      surface: scheme.surface,
      surfaceVariant: scheme.surfaceContainerHighest,
      elevated: isDark
          ? scheme.surfaceContainerHigh
          : scheme.surfaceContainerLowest,
      outline: scheme.outlineVariant,
      divider: scheme.onSurface.withValues(alpha: isDark ? 0.14 : 0.10),
      scrim: AppColors.mediaScrim,
      dividerThickness: AppSizes.hairline,
    );
  }

  static AppSurfaces of(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return theme.extension<AppSurfaces>() ??
        fromScheme(
          brightness: theme.brightness,
          scheme: theme.colorScheme,
          background: theme.scaffoldBackgroundColor,
          amoled: false,
        );
  }

  /// Fades the bottom of a hero into the exact page background: same hue,
  /// only alpha changes, ending at alpha 1 so the edge has no seam.
  LinearGradient get heroBottomFade => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      background.withValues(alpha: 0),
      background.withValues(alpha: 0.6),
      background,
    ],
    stops: const <double>[0.45, 0.9, 1],
  );

  /// Darkens the top of artwork so the status bar stays legible. Media
  /// overlay only; never used on a normal page surface.
  LinearGradient get heroTopFade => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      scrim.withValues(alpha: 0.6),
      scrim.withValues(alpha: 0),
    ],
    stops: const <double>[0, 0.32],
  );

  /// Image overlay for text legibility over artwork.
  LinearGradient get cardOverlay => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      scrim.withValues(alpha: 0),
      scrim.withValues(alpha: 0.74),
    ],
  );

  /// Fade for a scrolled app bar into the page background.
  LinearGradient get appBarFade => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      background.withValues(alpha: 0),
      background,
    ],
  );

  @override
  AppSurfaces copyWith({
    Color? background,
    Color? surface,
    Color? surfaceVariant,
    Color? elevated,
    Color? outline,
    Color? divider,
    Color? scrim,
    double? dividerThickness,
  }) => AppSurfaces(
    background: background ?? this.background,
    surface: surface ?? this.surface,
    surfaceVariant: surfaceVariant ?? this.surfaceVariant,
    elevated: elevated ?? this.elevated,
    outline: outline ?? this.outline,
    divider: divider ?? this.divider,
    scrim: scrim ?? this.scrim,
    dividerThickness: dividerThickness ?? this.dividerThickness,
  );

  @override
  AppSurfaces lerp(ThemeExtension<AppSurfaces>? other, double t) {
    if (other is! AppSurfaces) return this;
    return AppSurfaces(
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceVariant:
          Color.lerp(surfaceVariant, other.surfaceVariant, t) ??
          surfaceVariant,
      elevated: Color.lerp(elevated, other.elevated, t) ?? elevated,
      outline: Color.lerp(outline, other.outline, t) ?? outline,
      divider: Color.lerp(divider, other.divider, t) ?? divider,
      scrim: Color.lerp(scrim, other.scrim, t) ?? scrim,
      dividerThickness: (dividerThickness +
              (other.dividerThickness - dividerThickness) * t),
    );
  }
}
