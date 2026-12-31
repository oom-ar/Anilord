import 'dart:async';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/navigation/focus_policy.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:anilord/core/utils/motion.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/dock_inset.dart';
import 'package:anilord/core/widgets/dock_visibility.dart';
import 'package:anilord/core/widgets/floating_nav_bar.dart';
import 'package:anilord/core/widgets/permission_sheet.dart';
import 'package:anilord/core/widgets/selection_mode.dart';
import 'package:anilord/core/widgets/tab_scroll_controllers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The navigation shell: the active tab fills the screen while the Minimal
/// Dock floats above it as a pure overlay. The dock hides on scroll down,
/// returns on scroll up, and a back-to-top control appears after deep scrolling.
///
/// The shell keeps no reserved strip at the bottom: when the dock hides it is
/// removed from paint and every page's scroll padding collapses to the system
/// safe-area inset, so content scrolls to the screen edge behind the
/// transparent navigation bar.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  List<ScrollController> get _scrollControllers =>
      ref.read(tabScrollControllersProvider);

  static const Set<String> _tabPaths = <String>{
    '/latest',
    '/explore',
    '/library',
    '/settings',
  };
  GoRouter? _router;

  static int _shellGeneration = 0;
  int _shellToken = 0;

  late final AnimationController _dockController;
  final DockVisibilityMachine _dockMachine = DockVisibilityMachine();
  bool _selecting = false;
  bool _keyboardOpen = false;

  @override
  void initState() {
    super.initState();
    _shellToken = ++_shellGeneration;
    _dockController = AnimationController(
      vsync: this,
      duration: AppDurations.normal,
      value: 1,
    );
    WidgetsBinding.instance.addObserver(this);
    _dockController.addListener(_publishDock);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _publishDock();
    });
    ref.listenManual<int>(selectionModeProvider, (int? previous, int next) {
      final bool selecting = next > 0;
      if (selecting == _selecting) return;
      _selecting = selecting;
      _syncDock();
    });
    // The walk waits for the tabs to settle, so it opens above the app rather
    // than over the splash.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        Future<void>.delayed(
          const Duration(milliseconds: 900),
          () => mounted ? PermissionSheet.showIfNeeded(context) : null,
        ),
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The dock never sits over the keyboard, and its absence leaves no strip.
    final bool keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (keyboard != _keyboardOpen) {
      _keyboardOpen = keyboard;
      _dockMachine.onKeyboardChanged(keyboard);
      _syncDock();
    }
    // The toast host follows the dock's animation and knows when a pushed
    // page hides the shell.
    final GoRouter? router = GoRouter.maybeOf(context);
    if (router != _router) {
      _router?.routerDelegate.removeListener(_publishLocation);
      _router = router;
      _router?.routerDelegate.addListener(_publishLocation);
      // didChangeDependencies runs during build; the toast host listens to the
      // tab values this publishes, so they are set after the frame instead of
      // marking another widget dirty in the middle of a build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _publishLocation();
      });
    }
  }

  void _publishDock() {
    AppToastDock.visibility.value = _dockController.value;
  }

  void _publishLocation() {
    final GoRouter? router = _router;
    if (router == null) return;
    final Uri uri = router.routerDelegate.currentConfiguration.uri;
    final bool onTab = _tabPaths.contains(uri.path);
    if (uri.path == '/settings') {
      unawaited(UpdateCenter.instance.markSettingsOpened());
    }
    if (onTab && !_onTabRoute) {
      _dockMachine.onReturnToShell();
      if (mounted) setState(() {});
      _syncDock();
    }
    _onTabRoute = onTab;
    AppToastDock.tabActive.value = onTab;
  }

  bool _onTabRoute = true;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _dockMachine.onResume();
      setState(() {});
      _syncDock();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router?.routerDelegate.removeListener(_publishLocation);
    _dockController.removeListener(_publishDock);
    final int token = _shellToken;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_shellToken != token) return;
      AppToastDock.visibility.value = 0;
      AppToastDock.tabActive.value = false;
    });
    _dockController.dispose();
    super.dispose();
  }

  ScrollController get _activeController =>
      _scrollControllers[widget.navigationShell.currentIndex];

  bool get _shouldHideDock =>
      _dockMachine.hidden || _selecting || _keyboardOpen;

  void _syncDock() {
    if (!mounted) return;
    final Duration duration = motionDuration(context, AppDurations.normal);
    final double target = _shouldHideDock ? 0 : 1;
    if (_dockController.value == target) return;
    if (duration == Duration.zero) {
      _dockController.value = target;
      return;
    }
    unawaited(
      _dockController.animateTo(
        target,
        duration: duration,
        curve: AppCurves.standard,
      ),
    );
  }

  /// Vertical scroll drives the dock: down hides it, up brings it back. Near
  /// the top it always stays visible.
  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    // Inactive tabs stay mounted behind Offstage with their tickers disabled;
    // their scroll events must never move the dock of the active tab.
    final BuildContext? scrollContext = notification.context;
    final bool activeTab =
        scrollContext != null && TickerMode.valuesOf(scrollContext).enabled;
    if (notification is ScrollUpdateNotification) {
      final bool wasHidden = _dockMachine.hidden;
      final bool wasTop = _dockMachine.backToTop;
      _dockMachine.onScroll(
        pixels: notification.metrics.pixels,
        delta: notification.scrollDelta ?? 0,
        maxScrollExtent: notification.metrics.maxScrollExtent,
        activeTab: activeTab,
        vertical: notification.metrics.axis == Axis.vertical,
        depth: notification.depth,
      );
      if (wasHidden != _dockMachine.hidden ||
          wasTop != _dockMachine.backToTop) {
        setState(() {});
        _syncDock();
      }
    } else if (notification is ScrollEndNotification) {
      _dockMachine.onScrollEnd();
    }
    return false;
  }

  void _scrollToTop() {
    final ScrollController controller = _activeController;
    if (!controller.hasClients) return;
    final Duration duration = motionDuration(context, AppDurations.normal);
    if (duration == Duration.zero) {
      controller.jumpTo(0);
    } else {
      unawaited(
        controller.animateTo(0, duration: duration, curve: AppCurves.standard),
      );
    }
  }

  void _selectTab(int index) {
    final StatefulNavigationShell shell = widget.navigationShell;
    // Changing tab ends any typing session: the keyboard closes and the field
    // of the tab that stays mounted cannot keep the text input attached.
    AppFocusPolicy.dismissKeyboard();
    AppPopups.closeAll();
    AppToast.onTabChanged();
    if (index == shell.currentIndex) {
      // A second tap on the active tab pops its inner stack first, then
      // scrolls it back to the top.
      shell.goBranch(index, initialLocation: true);
      _scrollToTop();
      return;
    }
    unawaited(
      ref.read(sharedPreferencesProvider).setInt(StorageKeys.lastTab, index),
    );
    _dockMachine.onTabChanged();
    setState(() {});
    _syncDock();
    shell.goBranch(index);
  }

  @override
  Widget build(BuildContext context) {
    final StatefulNavigationShell navigationShell = widget.navigationShell;
    final int selection = ref.watch(selectionModeProvider);
    final bool selecting = selection > 0;
    final bool hidden = selecting || _dockMachine.hidden || _keyboardOpen;
    final bool showBackToTop = _dockMachine.backToTop;
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final double safeBottom = MediaQuery.viewPaddingOf(context).bottom;

    return DockInsetScope(
      visibility: _dockController,
      safeBottom: safeBottom,
      child: Scaffold(
        extendBody: true,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: navigationShell,
            ),
            Align(
              alignment: AlignmentDirectional.bottomCenter,
              child: IgnorePointer(
                ignoring: hidden,
                child: AnimatedBuilder(
                  animation: _dockController,
                  builder: (BuildContext context, Widget? child) {
                    final double value = _dockController.value;
                    if (value <= 0.001) return const SizedBox.shrink();
                    return FractionalTranslation(
                      translation: Offset(
                        0,
                        (1 - value) * AppMotion.navDockHideOffset,
                      ),
                      child: Opacity(
                        opacity: value.clamp(0.0, 1.0),
                        child: child,
                      ),
                    );
                  },
                  child: RepaintBoundary(
                    child: FloatingNavBar(
                      navigationShell: navigationShell,
                      onSelected: _selectTab,
                    ),
                  ),
                ),
              ),
            ),
            // Back to top: only after deep scrolling, tucked above the dock.
            Align(
              alignment: AlignmentDirectional.bottomEnd,
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  end: AppSpacing.md,
                  bottom:
                      FloatingNavBar.reservedHeight(context) + AppSpacing.xs,
                ),
                child: IgnorePointer(
                  ignoring: selecting || !showBackToTop,
                  child: AnimatedScale(
                    scale: showBackToTop && !selecting ? 1 : 0.8,
                    duration: reduceMotion ? Duration.zero : AppDurations.fast,
                    curve: AppCurves.standard,
                    child: AnimatedOpacity(
                      opacity: showBackToTop && !selecting ? 1 : 0,
                      duration: reduceMotion
                          ? Duration.zero
                          : AppDurations.fast,
                      child: Material(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHigh,
                        elevation: 0,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: AppIconButton(
                          icon: AppIcons.arrowUp,
                          tooltip: AppLocalizations.of(context)
                              .backToTopTooltip,
                          onPressed: _scrollToTop,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
