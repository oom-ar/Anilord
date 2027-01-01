import 'package:anilord/core/diagnostics/diagnostics_log.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One transition system for the whole app.
///
/// Every route uses the same short, soft motion so the content changes on a
/// stable stage instead of the whole screen being swapped:
///  * standard pages: a fade-through with a small shared-axis slide;
///  * auth steps inside the persistent auth stage: the same small shared-axis
///    slide with a transparent fill, so the stage never moves;
///  * the player: a quick black cover that fades the picture in.
///
/// Reverse navigation and the predictive back gesture play the same animation
/// backwards. Reduced motion shows the page directly.
abstract final class AppPageTransitions {
  static const Duration standard = AppDurations.normal;
  static const Duration player = Duration(milliseconds: 250);
  static const Duration playerReverse = Duration(milliseconds: 200);

  static bool _reduceMotion(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Logs the transition duration in the hidden diagnostics log. Only the
  /// route kind and the duration are written, never a title or a URL.
  static void logTransition(String kind, Duration duration) {
    DiagnosticsLog.instance.event(
      'nav',
      'transition=$kind ms=${duration.inMilliseconds}',
    );
  }

  /// The standard content transition shared by details, settings sub-pages,
  /// profile, downloads, notifications, statistics and legal pages.
  static Page<void> page({
    required GoRouterState state,
    required Widget child,
    String kind = 'standard',
  }) {
    logTransition(kind, standard);
    return CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: standard,
      reverseTransitionDuration: standard,
      child: child,
      transitionsBuilder:
          (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
            Widget child,
          ) {
            if (_reduceMotion(context)) return child;
            // Incoming-only: opening a popup drives secondaryAnimation, and
            // the page below must keep full opacity while the popup is up.
            final Animation<double> curved = CurvedAnimation(
              parent: animation,
              curve: AppCurves.standard,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.025),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
    );
  }

  /// A step inside the persistent auth stage: a short shared-axis move with
  /// no paint of its own, so the background and header stay still.
  static Page<void> authStep({
    required GoRouterState state,
    required Widget child,
  }) {
    logTransition('auth', standard);
    return CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: standard,
      reverseTransitionDuration: standard,
      child: child,
      transitionsBuilder:
          (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
            Widget child,
          ) {
            if (_reduceMotion(context)) return child;
            final Animation<double> curved = CurvedAnimation(
              parent: animation,
              curve: AppCurves.standard,
            );
            // The outgoing step leaves while the incoming one arrives, so two
            // opaque screens never sit on top of each other and never flash.
            final Animation<double> outgoing = CurvedAnimation(
              parent: secondaryAnimation,
              curve: AppCurves.standard,
            );
            final bool rtl = Directionality.of(context) == TextDirection.rtl;
            final double shift = rtl ? -0.04 : 0.04;
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: Offset(shift, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: FadeTransition(
                  opacity: ReverseAnimation(outgoing),
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: Offset.zero,
                      end: Offset(-shift, 0),
                    ).animate(outgoing),
                    child: child,
                  ),
                ),
              ),
            );
          },
    );
  }

  /// The player fades in from black with a light scale-up (0.96 to 1) over
  /// 250 ms, and closes over 200 ms; the previous page stays put underneath.
  static Page<void> playerPage({
    required GoRouterState state,
    required Widget child,
  }) {
    logTransition('player', player);
    return CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: player,
      reverseTransitionDuration: playerReverse,
      child: child,
      transitionsBuilder:
          (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
            Widget child,
          ) {
            if (_reduceMotion(context)) return child;
            final Animation<double> curved = CurvedAnimation(
              parent: animation,
              curve: AppCurves.standard,
              reverseCurve: AppCurves.standard,
            );
            return ColoredBox(
              color: AppColors.mediaScrim,
              child: FadeTransition(
                opacity: curved,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
                  child: child,
                ),
              ),
            );
          },
    );
  }

  /// The splash hand-off: the same standard motion so the first screen appears
  /// with the app's one transition language.
  static Page<void> entrance({
    required GoRouterState state,
    required Widget child,
  }) {
    logTransition('entrance', standard);
    return CustomTransitionPage<void>(
      key: state.pageKey,
      transitionDuration: standard,
      reverseTransitionDuration: standard,
      child: child,
      transitionsBuilder:
          (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
            Widget child,
          ) {
            if (_reduceMotion(context)) return child;
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: AppCurves.standard,
              ),
              child: child,
            );
          },
    );
  }
}
