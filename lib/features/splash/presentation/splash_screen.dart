import 'dart:async';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/notifications/domain/notification_target.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the splash sends the app, using local state only: a notification
/// target (if one was tapped), the setup flag, the last known session kind and
/// the last tab. It never reads the account backend.
String splashDestination({
  required SharedPreferences preferences,
  NotificationTarget? target,
}) {
  if (target != null) return target.path;
  if (preferences.getBool(StorageKeys.setupDone) != true) {
    return AppRoutes.setup;
  }
  final String? kind = preferences.getString(StorageKeys.lastAuthKind);
  final String? scope = preferences.getString(StorageKeys.sessionScope);
  final bool account =
      kind == LastAuthKind.account ||
      (kind == null && (scope?.startsWith('user:') ?? false));
  if (!account && kind != LastAuthKind.guest) return AppRoutes.signIn;
  const List<String> tabs = <String>[
    AppRoutes.latest,
    AppRoutes.explore,
    AppRoutes.library,
    AppRoutes.settings,
  ];
  final int lastTab = (preferences.getInt(StorageKeys.lastTab) ?? 0).clamp(
    0,
    tabs.length - 1,
  );
  return tabs[lastTab];
}

/// Continues the native splash pixel for pixel: the same mark, at the same
/// size and position, on the same background. Nothing scales, moves or fades
/// in; the route transition to the next screen is the only motion.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  /// Android 12+ draws the splash icon inside a 288dp window centred on the
  /// full screen. The mark asset is that exact window at 4x (1152 px), so
  /// drawing it at [iconWindow] in dp reproduces the native size and position
  /// on every density.
  static const double iconWindow = 288;

  /// The one provider for the splash mark, decoded before the first screen
  /// appears so the hand-off never shows an empty frame.
  static const ImageProvider<Object> markImage = AssetImage(
    'assets/branding/splash_icon.png',
  );

  /// The longest the splash can hold before it hands over to the next screen,
  /// whatever state the background work is in.
  static const Duration maxWait = Duration(seconds: 2);

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _started = false;
  bool _handedOff = false;
  Timer? _watchdog;

  @override
  void initState() {
    super.initState();
    // Hard stop: even if a step below never returns, the splash still leaves
    // after its cap, so the user never has to restart the app.
    _watchdog = Timer(
      SplashScreen.maxWait + const Duration(milliseconds: 800),
      _handoff,
    );
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    _watchdog = null;
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_run());
  }

  Future<void> _run() async {
    final Stopwatch clock = Stopwatch()..start();

    // Every wait shares one cap: a slow or failing step is skipped, never
    // awaited past the cap.
    Future<void> withinBudget(Future<void> work, {Duration? cap}) async {
      Duration left = SplashScreen.maxWait - clock.elapsed;
      if (cap != null && cap < left) left = cap;
      if (left <= Duration.zero) return;
      try {
        await work.timeout(left);
      } on Object {
        // The hand-off never depends on a step succeeding.
      }
    }

    // 1. Decode the mark so the first Flutter frame already shows it. The
    //    native launch window is released from main, so this can never hold
    //    the system splash.
    await withinBudget(_decodeMark(), cap: const Duration(milliseconds: 1400));
    if (!mounted) return;

    // 2. The local storage the first screen reads, still inside the same cap.
    //    No network, no Firebase, no account wait.
    final Future<void> storage = ref.read(minimumStorageReadyProvider);
    await withinBudget(storage);
    if (!mounted) return;

    _handoff();
  }

  /// Leaves the splash exactly once. The watchdog can fire while [_run] is
  /// still waiting, so every path goes through here.
  void _handoff() {
    if (_handedOff || !mounted) return;
    _handedOff = true;
    _watchdog?.cancel();
    _watchdog = null;

    final NotificationTarget? target = notificationIntent.value;
    String next;
    try {
      next = splashDestination(
        preferences: ref.read(sharedPreferencesProvider),
        target: target,
      );
    } on Object {
      next = AppRoutes.setup;
    }
    notificationIntent.value = null;
    if (!mounted) return;
    try {
      context.go(next);
    } on Object {
      // A router that is not ready yet gets one more try on the next frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          context.go(next);
        } on Object {
          // The error screen owns the failure from here.
        }
      });
    }
    // Deferred start-up work (notifications, update check, statistics) waits
    // until the first real screen has painted, so it never competes with the
    // first screen's own data.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(startupContentGateProvider).markShown();
    });
  }

  Future<void> _decodeMark() {
    try {
      return precacheImage(
        SplashScreen.markImage,
        context,
        onError: (Object error, StackTrace? stack) {},
      );
    } on Object {
      return Future<void>.value();
    }
  }

  @override
  Widget build(BuildContext context) {
    // The same colour as the native splash for the appearance chosen inside
    // the app: light is white, dark and the black canvas are both black.
    final Color canvas = Theme.of(context).brightness == Brightness.dark
        ? AppColors.splashDark
        : AppColors.splashLight;

    // The body fills the whole window, so the mark sits at the same pixel
    // centre as the native splash, including the system bar areas.
    return Scaffold(
      backgroundColor: canvas,
      body: const Center(
        child: Image(
          image: SplashScreen.markImage,
          width: SplashScreen.iconWindow,
          height: SplashScreen.iconWindow,
          gaplessPlayback: true,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}
