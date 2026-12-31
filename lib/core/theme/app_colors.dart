import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:material_ui/material_ui.dart';

/// Anilord's brand palette.
///
/// [brandRed] is sampled straight from the logo. The tonal variants keep that
/// same red true — never washed out, pink or orange — on light and dark
/// surfaces respectively.
abstract final class AppColors {
  /// The brand red, extracted from the Anilord logo.
  static const Color brandRed = Color(0xFFF50417);

  /// The green dot on the settings tab when a newer release is published.
  static const Color updateDot = Color(0xFF22C55E);

  /// Brand red for light surfaces, deepened just enough to stay legible on
  /// white (5:1 contrast) while reading as the logo red.
  static const Color redOnLight = Color(0xFFDE0112);

  /// Brand red for dark and AMOLED surfaces, lifted so it stays vivid against
  /// charcoal and black.
  static const Color redOnDark = Color(0xFFFF4A55);

  /// Warm neutral that balances the red without competing with it.
  static const Color neutralOnLight = Color(0xFF6E5A59);
  static const Color neutralOnDark = Color(0xFFD8BDB9);

  /// Deep charcoal, not pure black, for the dark appearance.
  static const Color charcoalSurface = Color(0xFF161213);
  static const Color charcoalScaffold = Color(0xFF121011);

  /// The light page canvas behind cards and lists.
  static const Color lightScaffold = Color(0xFFF6F6F7);

  static final FlexSchemeColor lightScheme = FlexSchemeColor.from(
    primary: redOnLight,
    secondary: neutralOnLight,
    brightness: Brightness.light,
  );

  static final FlexSchemeColor darkScheme = FlexSchemeColor.from(
    primary: redOnDark,
    secondary: neutralOnDark,
    brightness: Brightness.dark,
  );

  /// Green for «available» / success, never the brand red.
  static const Color successOnLight = Color(0xFF167A3E);
  static const Color successOnDark = Color(0xFF6EDD94);

  /// Amber for invalid / warning feedback.
  static const Color warningOnLight = Color(0xFF8A5A00);
  static const Color warningOnDark = Color(0xFFF2B84B);

  /// Red for errors and destructive actions. It is deliberately deeper than
  /// the brand red so an error never reads as a primary action.
  static const Color errorOnLight = Color(0xFFB3261E);
  static const Color errorOnDark = Color(0xFFFF8A80);

  /// Blue for informational feedback. It is never used as a status badge for
  /// ordinary content.
  static const Color infoOnLight = Color(0xFF1565C0);
  static const Color infoOnDark = Color(0xFF7CC4FF);

  /// Ratings use one fixed amber so stars look the same over every cover.
  static const Color rating = Color(0xFFF5B301);

  /// Content status colours, tuned separately for light and dark surfaces so
  /// their small labels keep WCAG AA contrast.
  /// The one red reserved for key statistics marks. It matches the brand
  /// family and is never used for errors or large fills.
  static const Color keyData = Color(0xFFE50914);

  /// Third-party sign-in brand marks (Google's four-colour G and button ink).
  static const Color googleInk = Color(0xFF1F1F1F);
  static const Color googleBorder = Color(0xFFE3E3E3);
  static const Color googleBlue = Color(0xFF4285F4);
  static const Color googleGreen = Color(0xFF34A853);
  static const Color googleYellow = Color(0xFFFBBC05);
  static const Color googleRed = Color(0xFFEA4335);

  /// Subtitle preview swatches offered in the player settings sheet.
  static const Color subtitleWhite = Color(0xFFFFFFFF);
  static const Color subtitleYellow = Color(0xFFFFEB3B);
  static const Color subtitleCyan = Color(0xFF4DD0E1);
  static const Color subtitleGreen = Color(0xFF81C784);
  static const Color previewTop = Color(0xFF2A2433);
  static const Color previewBottom = Color(0xFF0B0A0D);

  static const Color statusOngoingOnLight = Color(0xFF1B7A43);
  static const Color statusOngoingOnDark = Color(0xFF6EDD94);
  static const Color statusUpcomingOnLight = Color(0xFF1F5FCC);
  static const Color statusUpcomingOnDark = Color(0xFF8CB8FF);
  static const Color statusPausedOnLight = Color(0xFF7A5200);
  static const Color statusPausedOnDark = Color(0xFFF2B84B);

  /// Media overlays. These sit only on top of artwork and video, never on a
  /// normal page surface.
  static const Color mediaWhite = Color(0xFFFFFFFF);
  static const Color mediaScrim = Color(0xFF000000);
  static const Color splashLight = Color(0xFFFFFFFF);
  static const Color splashDark = Color(0xFF000000);
  static const Color surfaceOnLight = Color(0xFFFFFFFF);

  /// Leaderboard podium and iron badges.
  static const Color podiumGold = Color(0xFFD4A017);
  static const Color podiumSilver = Color(0xFF9AA4AE);
  static const Color podiumBronze = Color(0xFFB87333);
  static const Color ironBadge = Color(0xFF7A7F87);

  /// Admin identity: a quiet gold handle, deeper on light surfaces, and the
  /// blue verification mark.
  static const Color adminGoldOnLight = Color(0xFF8A6100);
  static const Color adminGoldOnDark = Color(0xFFF0C75E);
  static const Color adminGoldShine = Color(0xFFFFF0B8);
  static const Color verifiedBlueOnLight = Color(0xFF0A66C2);
  static const Color verifiedBlueOnDark = Color(0xFF4DA3FF);
  static const Color verifiedBlueShine = Color(0xFFD6ECFF);
  static const Color verifiedBlueDeepOnDark = Color(0xFF2E7BD6);
  static const Color verifiedBlueBrightOnLight = Color(0xFF4DA3FF);

  /// User badges stay apart from the admin blue and the weekly gold.
  static const Color badgeFeaturedOnLight = Color(0xFF7C3AED);
  static const Color badgeFeaturedOnDark = Color(0xFFC4B5FD);
  static const Color badgeSupporterOnLight = Color(0xFF0F8A6C);
  static const Color badgeSupporterOnDark = Color(0xFF5FE0B8);

  /// Game wallet coin: a professional blue, apart from the brand red.
  static const Color coinOnLight = Color(0xFF1D6FE0);
  static const Color coinOnDark = Color(0xFF6AB3FF);

  /// Game badges: ten distinct hues, never the admin blue or weekly gold.
  static const Color gameEmeraldLight = Color(0xFF0E8F6A);
  static const Color gameEmeraldDark = Color(0xFF58E0B4);
  static const Color gameVioletLight = Color(0xFF7A3FD1);
  static const Color gameVioletDark = Color(0xFFC7A6FF);
  static const Color gameCrimsonLight = Color(0xFFB3243B);
  static const Color gameCrimsonDark = Color(0xFFFF7E92);
  static const Color gameOrangeLight = Color(0xFFB85A12);
  static const Color gameOrangeDark = Color(0xFFFFAE6E);
  static const Color gameSteelLight = Color(0xFF5D6B7A);
  static const Color gameSteelDark = Color(0xFFAFC0D1);
  static const Color gamePinkLight = Color(0xFFC0377E);
  static const Color gamePinkDark = Color(0xFFFF9CCB);
  static const Color gameBrownLight = Color(0xFF7A4E2A);
  static const Color gameBrownDark = Color(0xFFD8A87A);
  static const Color gameLimeLight = Color(0xFF5F8A0E);
  static const Color gameLimeDark = Color(0xFFC9E86A);
  static const Color gamePearlLight = Color(0xFF8A8F9B);
  static const Color gamePearlDark = Color(0xFFF2F3F7);
  static const Color gameOnyxLight = Color(0xFF1F2229);
  static const Color gameOnyxDark = Color(0xFF9AA0AC);

  /// Deterministic avatar fallback tints, one per initial letter.
  static const List<Color> avatarTints = <Color>[
    Color(0xFF7F8C99),
    Color(0xFF8C7F99),
    Color(0xFF997F86),
    Color(0xFF7F9989),
    Color(0xFF998C7F),
    Color(0xFF7F8C99),
  ];
  static const Color transparent = Color(0x00000000);
}

/// Semantic feedback colours that are not part of the Material [ColorScheme].
///
/// `error` stays on `ColorScheme.error`; [success] and [warning] keep enough
/// contrast on white, charcoal and true-black surfaces.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
  });

  static const AppSemanticColors light = AppSemanticColors(
    success: AppColors.successOnLight,
    warning: AppColors.warningOnLight,
    error: AppColors.errorOnLight,
    info: AppColors.infoOnLight,
  );

  static const AppSemanticColors dark = AppSemanticColors(
    success: AppColors.successOnDark,
    warning: AppColors.warningOnDark,
    error: AppColors.errorOnDark,
    info: AppColors.infoOnDark,
  );

  final Color success;
  final Color warning;
  final Color error;
  final Color info;

  /// Reads the active theme's semantic colours, falling back to the brightness
  /// when a bare ThemeData is used in a test.
  static AppSemanticColors of(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return theme.extension<AppSemanticColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  AppSemanticColors copyWith({
    Color? success,
    Color? warning,
    Color? error,
    Color? info,
  }) => AppSemanticColors(
    success: success ?? this.success,
    warning: warning ?? this.warning,
    error: error ?? this.error,
    info: info ?? this.info,
  );

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      error: Color.lerp(error, other.error, t) ?? error,
      info: Color.lerp(info, other.info, t) ?? info,
    );
  }
}
