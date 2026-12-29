import 'dart:async';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/notifications/domain/notification_target.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Continues the native splash: the same mark, at the same size, in the same
/// centred position on the same background. The mark never moves or scales.
/// The one transition to the next screen is the route fade.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  /// The mark's rendered width. The Android splash drawables place the same
  /// mark at this exact size on the same canvas, so the hand-off never jumps.
  static const double markSize = 158;

  /// The one decoded provider for the splash mark. Startup warms this exact
  /// provider before the first frame, so the hand-off from the native splash
  /// never paints an empty frame.
  static final ImageProvider<Object> markImage = ResizeImage(
    const AssetImage('assets/branding/splash_mark.png'),
    width: (markSize * 3).round(),
  );

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    // The first Flutter frame paints the mark at full opacity where the native
    // splash left it. Wait for that frame, then for the session only; there is
    // no artificial minimum display time.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    // The first-screen storage was already opened before runApp; only the
    // account check remains, bounded so a slow answer never holds the splash.
    await ref
        .read(authControllerProvider.future)
        .then<void>((_) {}, onError: (Object _) {})
        .timeout(const Duration(seconds: 5), onTimeout: () {});
    if (!mounted) return;

    final NotificationTarget? target = notificationIntent.value;
    final AppUser? user = ref.read(authControllerProvider).asData?.value;
    final bool configured =
        ref.read(sharedPreferencesProvider).getBool(StorageKeys.setupDone) ??
        false;
    const List<String> tabs = <String>[
      AppRoutes.latest,
      AppRoutes.explore,
      AppRoutes.library,
      AppRoutes.settings,
    ];
    final int lastTab =
        (ref.read(sharedPreferencesProvider).getInt(StorageKeys.lastTab) ?? 0)
            .clamp(0, tabs.length - 1);
    final String next = target != null
        ? target.path
        : (!configured
              ? AppRoutes.setup
              : (user == null ? AppRoutes.signIn : tabs[lastTab]));
    notificationIntent.value = null;

    // One navigation, one fade. The route transition is the only motion.
    context.go(next);
  }

  @override
  Widget build(BuildContext context) {
    // The canvas is the one the app itself is drawn on, so the hand-off from
    // the native window never changes colour — whatever the appearance is.
    // The body fills the whole window, so the mark sits at the same pixel
    // centre as the native splash (including the system bar areas).
    final bool nativeDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: nativeDark
          ? AppColors.splashDark
          : AppColors.splashLight,
      body: Center(
        child: Image(
          image: SplashScreen.markImage,
          width: SplashScreen.markSize,
          height: SplashScreen.markSize,
          // Decoded at the drawn size instead of the 1024 px source.
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}
