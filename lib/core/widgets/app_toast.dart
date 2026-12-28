import 'dart:async';
import 'dart:math' as math;

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/navigation/focus_policy.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_text_styles.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:material_ui/material_ui.dart';

/// How a toast reads: a neutral surface with only its icon in colour.
enum AppToastKind { success, info, warning, error }

/// Where a toast sits: the shared bottom slot, or the top slot under the
/// status area (the player and an open popup).
enum AppToastPlacement { bottom, top }

/// Shared layout state the toast host follows: the dock's animation and
/// whether a tab shell is the visible screen.
abstract final class AppToastDock {
  /// `1` when the floating dock is fully visible, `0` when it is hidden.
  static final ValueNotifier<double> visibility = ValueNotifier<double>(0);

  /// True while the visible route is one of the shell's tabs.
  static final ValueNotifier<bool> tabActive = ValueNotifier<bool>(false);

  /// `0` when there is no dock to clear, `1` when it is fully visible.
  static double get effective => tabActive.value
      ? visibility.value.clamp(0.0, 1.0)
      : 0;

  @visibleForTesting
  static void reset() {
    visibility.value = 0;
    tabActive.value = false;
  }
}

/// One request for a toast. Immutable except for [consumed], which guards the
/// action button against a double tap.
class AppToastRequest {
  AppToastRequest({
    required this.message,
    required this.kind,
    required this.placement,
    required this.duration,
    this.actionLabel,
    this.onAction,
  });

  final ToastMessage message;
  final AppToastKind kind;
  final AppToastPlacement placement;
  final Duration duration;
  final ToastAction? actionLabel;
  final VoidCallback? onAction;
  bool consumed = false;

  bool get hasAction => actionLabel != null && onAction != null;

  int get priority {
    if (hasAction) return 3;
    return switch (kind) {
      AppToastKind.info => 0,
      AppToastKind.success => 1,
      AppToastKind.warning => 2,
      AppToastKind.error => 3,
    };
  }
}

/// A toast as the host shows it.
@immutable
class AppToastData {
  const AppToastData({
    required this.id,
    required this.request,
    required this.remaining,
    required this.paused,
  });

  final int id;
  final AppToastRequest request;
  final Duration remaining;
  final bool paused;
}

/// One floating message service for the whole app.
///
/// Every bottom message goes through this facade with a catalog key, never a
/// raw string. The host ([AppToastHost]) draws one toast at a time in one
/// style, above the floating dock (or the safe area when there is no dock, or
/// the keyboard when it is open), and at the top in the player and over an
/// open popup.
abstract final class AppToast {
  static AppLocalizations? _l10n;
  static AppToastData? _current;
  static final ValueNotifier<AppToastData?> _changes =
      ValueNotifier<AppToastData?>(null);
  static Timer? _timer;
  static DateTime? _expiresAt;
  static DateTime Function() _clock = DateTime.now;
  static int _nextId = 0;
  static bool _inBackground = false;
  static bool _hostAttached = false;
  static final Map<ToastMessage, DateTime> _lastShown =
      <ToastMessage, DateTime>{};
  static final List<DateTime> _recent = <DateTime>[];

  /// Key of the currently visible toast, or null.
  static AppToastData? get current => _current;

  static Listenable get changes => _changes;

  /// Visible for tests: clears all toast state and restores the real clock.
  @visibleForTesting
  static void resetForTests() {
    _timer?.cancel();
    _timer = null;
    _expiresAt = null;
    _current = null;
    _l10n = null;
    _nextId = 0;
    _clock = DateTime.now;
    _inBackground = false;
    _hostAttached = false;
    _lastShown.clear();
    _recent.clear();
    AppToastDock.reset();
    _changes.value = null;
  }

  /// Visible for tests: drives de-duplication, rate limiting and pause with a
  /// controllable clock.
  @visibleForTesting
  static void debugSetClock(DateTime Function() clock) {
    _clock = clock;
  }

  /// Visible for tests: simulates the app going to the background.
  @visibleForTesting
  static void debugSetLifecycle(AppLifecycleState state) =>
      _onLifecycle(state);

  /// Called by the host on build and on locale change.
  static void _attachHost(AppLocalizations l10n) {
    _l10n = l10n;
    _hostAttached = true;
  }

  static void _detachHost() {
    _hostAttached = false;
    _timer?.cancel();
    _timer = null;
    _current = null;
    _changes.value = null;
  }

  static String _resolve(ToastMessage message, [BuildContext? context]) {
    AppLocalizations? l10n;
    if (context != null) {
      try {
        l10n = AppLocalizations.of(context);
      } on Object {
        l10n = null;
      }
    }
    l10n ??= _l10n;
    return l10n == null ? '' : toastMessageText(l10n, message);
  }

  static Duration _durationFor({
    required AppToastKind kind,
    required int characters,
    required bool hasAction,
  }) {
    final Duration base = switch (kind) {
      AppToastKind.success || AppToastKind.info => const Duration(
        milliseconds: 1800,
      ),
      AppToastKind.warning => const Duration(milliseconds: 2600),
      AppToastKind.error => const Duration(milliseconds: 2800),
    };
    final Duration min = hasAction
        ? const Duration(milliseconds: 4000)
        : base;
    final Duration max = hasAction
        ? const Duration(milliseconds: 5000)
        : switch (kind) {
            AppToastKind.success ||
            AppToastKind.info => const Duration(milliseconds: 2400),
            AppToastKind.warning => const Duration(milliseconds: 3200),
            AppToastKind.error => const Duration(milliseconds: 3600),
          };
    final Duration computed =
        base + Duration(milliseconds: (characters * 18).clamp(0, 1000));
    if (computed < min) return min;
    if (computed > max) return max;
    return computed;
  }

  /// The one entry point. Shows a toast for [message] unless it is
  /// de-duplicated, outranked by the visible toast, rate limited or the app is
  /// in the background.
  static void show(
    BuildContext context,
    ToastMessage message, {
    AppToastKind kind = AppToastKind.info,
    AppToastPlacement placement = AppToastPlacement.bottom,
    ToastAction? actionLabel,
    VoidCallback? onAction,
    bool short = false,
  }) {
    _enqueue(
      message: message,
      kind: kind,
      placement: placement,
      actionLabel: actionLabel,
      onAction: onAction,
      short: short,
      context: context,
    );
  }

  /// A toast for a write that can fail after its sheet has closed. The host
  /// owns the theme and the language, so no context is needed.
  static void afterDismiss(
    ToastMessage message, {
    AppToastKind kind = AppToastKind.error,
    ToastAction? actionLabel,
    VoidCallback? onAction,
  }) {
    _enqueue(
      message: message,
      kind: kind,
      placement: AppToastPlacement.bottom,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  static void _enqueue({
    required ToastMessage message,
    required AppToastKind kind,
    required AppToastPlacement placement,
    ToastAction? actionLabel,
    VoidCallback? onAction,
    bool short = false,
    BuildContext? context,
  }) {
    if (_inBackground || !_hostAttached) return;
    final DateTime now = _clock();

    // De-duplicate: the same message key (with the same argument) inside the
    // window is shown once.
    final DateTime? last = _lastShown[message];
    if (    last != null &&
        now.difference(last) < AppMotion.toastDedupeWindow) {
      return;
    }

    final String text = _resolve(message, context);
    Duration duration = _durationFor(
      kind: kind,
      characters: text.length,
      hasAction: actionLabel != null && onAction != null,
    );
    if (short || placement == AppToastPlacement.top) {
      // Player and popup toasts stay brief so they never sit in the way.
      duration = Duration(
        milliseconds: (duration.inMilliseconds * 0.75)
            .round()
            .clamp(1200, 3200),
      );
    }

    final AppToastRequest request = AppToastRequest(
      message: message,
      kind: kind,
      placement: placement,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction,
    );

    // Priority: a lower-priority message never replaces a visible one.
    final AppToastRequest? visible = _current?.request;
    if (visible != null && request.priority < visible.priority) return;

    // Rate limit: at most three toasts in ten seconds; after that only
    // important errors and action toasts get through.
    _recent.removeWhere(
      (DateTime at) => now.difference(at) > AppMotion.toastRateWindow,
    );
    if (_recent.length >= AppMotion.toastRateMax && request.priority < 3) {
      return;
    }

    _recent.add(now);
    _lastShown[message] = now;
    _lastShown.removeWhere(
      (ToastMessage _, DateTime at) =>
          now.difference(at) > const Duration(seconds: 30),
    );
    _present(request);
  }

  static void _present(AppToastRequest request) {
    _timer?.cancel();
    _expiresAt = null;
    _nextId++;
    _current = AppToastData(
      id: _nextId,
      request: request,
      remaining: request.duration,
      paused: false,
    );
    _startTimer();
    _changes.value = _current;
  }

  static void _startTimer() {
    final AppToastData? data = _current;
    if (data == null) return;
    _timer?.cancel();
    if (data.remaining <= Duration.zero) {
      dismiss();
      return;
    }
    _expiresAt = _clock().add(data.remaining);
    _timer = Timer(data.remaining, dismiss);
  }

  static void pause(int id) {
    final AppToastData? data = _current;
    if (data == null || data.id != id || data.paused) return;
    _timer?.cancel();
    _timer = null;
    final DateTime now = _clock();
    final Duration remaining = _expiresAt == null
        ? data.remaining
        : _expiresAt!.difference(now);
    _current = AppToastData(
      id: data.id,
      request: data.request,
      remaining: remaining.isNegative ? Duration.zero : remaining,
      paused: true,
    );
    _changes.value = _current;
  }

  static void resume(int id) {
    final AppToastData? data = _current;
    if (data == null || data.id != id || !data.paused) return;
    _current = AppToastData(
      id: data.id,
      request: data.request,
      remaining: data.remaining,
      paused: false,
    );
    _startTimer();
    _changes.value = _current;
  }

  /// Dismisses the visible toast (timer finished, swipe or navigation).
  static void dismiss() {
    _timer?.cancel();
    _timer = null;
    _expiresAt = null;
    _current = null;
    _changes.value = null;
  }

  /// Runs the action once and dismisses the toast at once.
  static void runAction(int id) {
    final AppToastData? data = _current;
    if (data == null || data.id != id) return;
    final AppToastRequest request = data.request;
    if (request.consumed) return;
    request.consumed = true;
    final VoidCallback? action = request.onAction;
    dismiss();
    action?.call();
  }

  /// A lower-priority toast is dropped while a visible one still shows; when
  /// the app is dismissed the whole stack is gone.
  static void onPageChanged() {
    if (_current != null) dismiss();
  }

  /// A tab change keeps an undo toast alive and dismisses the rest.
  static void onTabChanged() {
    final AppToastData? data = _current;
    if (data != null && !data.request.hasAction) dismiss();
  }

  static void _onLifecycle(AppLifecycleState state) {
    final bool away = state != AppLifecycleState.resumed;
    _inBackground = away;
    if (away) dismiss();
  }

  static void success(
    BuildContext context,
    ToastMessage message, {
    AppToastPlacement placement = AppToastPlacement.bottom,
    ToastAction? actionLabel,
    VoidCallback? onAction,
  }) => show(
    context,
    message,
    kind: AppToastKind.success,
    placement: placement,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  static void info(
    BuildContext context,
    ToastMessage message, {
    AppToastPlacement placement = AppToastPlacement.bottom,
    ToastAction? actionLabel,
    VoidCallback? onAction,
  }) => show(
    context,
    message,
    placement: placement,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  static void warning(
    BuildContext context,
    ToastMessage message, {
    AppToastPlacement placement = AppToastPlacement.bottom,
    ToastAction? actionLabel,
    VoidCallback? onAction,
  }) => show(
    context,
    message,
    kind: AppToastKind.warning,
    placement: placement,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  static void error(
    BuildContext context,
    ToastMessage message, {
    AppToastPlacement placement = AppToastPlacement.bottom,
    ToastAction? actionLabel,
    VoidCallback? onAction,
  }) => show(
    context,
    message,
    kind: AppToastKind.error,
    placement: placement,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  /// The undo variant: same layout as every toast, longer hold and the
  /// highest priority so it is not lost to an info message.
  static void undo(
    BuildContext context,
    ToastMessage message, {
    required VoidCallback onUndo,
    AppToastPlacement placement = AppToastPlacement.bottom,
  }) => show(
    context,
    message,
    kind: AppToastKind.info,
    placement: placement,
    actionLabel: ToastAction.undo,
    onAction: onUndo,
  );
}

/// The single overlay that draws the toast above every page, popup and the
/// player. It reserves no layout: it sits in a Stack over the app content.
class AppToastHost extends StatefulWidget {
  const AppToastHost({this.ignoreTopInset = false, super.key});

  /// True when the offline strip already takes the top safe-area inset.
  final bool ignoreTopInset;

  @override
  State<AppToastHost> createState() => _AppToastHostState();
}

class _AppToastHostState extends State<AppToastHost>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AppToast._attachHost(AppLocalizations.of(context));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    AppToast._onLifecycle(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppToast._detachHost();
    super.dispose();
  }

  static double _bottomOffset(BuildContext context, double dock) {
    final MediaQueryData media = MediaQuery.of(context);
    final double keyboard = media.viewInsets.bottom;
    if (keyboard > 0) return keyboard + AppMotion.toastGap;
    final double safe = media.viewPadding.bottom;
    return safe +
        AppMotion.toastGap +
        (AppNavBar.height + AppSpacing.sm * 2) * dock.clamp(0.0, 1.0);
  }

  static double _topOffset(BuildContext context, bool ignoreTopInset) {
    final MediaQueryData media = MediaQuery.of(context);
    final double safe = ignoreTopInset ? 0 : media.viewPadding.top;
    return safe + AppMotion.toastGap;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        AppToast.changes,
        AppToastDock.visibility,
        AppToastDock.tabActive,
        AppPopups.revision,
      ]),
      builder: (BuildContext context, Widget? _) {
        final AppToastData? data = AppToast.current;
        final bool popupOpen = AppPopups.hasOpen;
        final bool top =
            popupOpen ||
            (data != null &&
                data.request.placement == AppToastPlacement.top);
        final double dock = AppToastDock.effective;
        final double offset = top
            ? _topOffset(context, widget.ignoreTopInset)
            : _bottomOffset(context, dock);

        return Positioned.fill(
          child: IgnorePointer(
            ignoring: data == null,
            child: Align(
              alignment: top
                  ? AlignmentDirectional.topCenter
                  : AlignmentDirectional.bottomCenter,
              child: Padding(
                padding: top
                    ? EdgeInsetsDirectional.only(
                        top: offset,
                        start: AppSpacing.md,
                        end: AppSpacing.md,
                      )
                    : EdgeInsetsDirectional.only(
                        bottom: offset,
                        start: AppSpacing.md,
                        end: AppSpacing.md,
                      ),
                child: AnimatedSwitcher(
                  duration: AppMotion.toastEnter,
                  reverseDuration: AppMotion.toastExit,
                  switchInCurve: AppCurves.standard,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder:
                      (
                        Widget? currentChild,
                        List<Widget> previousChildren,
                      ) => Stack(
                        alignment: top
                            ? Alignment.topCenter
                            : Alignment.bottomCenter,
                        children: <Widget>[
                          ...previousChildren,
                          ?currentChild,
                        ],
                      ),
                  transitionBuilder: (Widget child, Animation<double> animation) {
                    final Animation<double> curved = CurvedAnimation(
                      parent: animation,
                      curve: AppCurves.standard,
                      reverseCurve: Curves.easeInCubic,
                    );
                    return FadeTransition(
                      opacity: curved,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(0, top ? -0.25 : 0.25),
                          end: Offset.zero,
                        ).animate(curved),
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.97, end: 1).animate(
                            curved,
                          ),
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: data == null
                      ? const SizedBox.shrink(key: ValueKey<String>('none'))
                      : _ToastCard(
                          key: ValueKey<int>(data.id),
                          data: data,
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ToastCard extends StatefulWidget {
  const _ToastCard({required this.data, super.key});

  final AppToastData data;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard> {
  Offset _drag = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final AppToastData data = widget.data;
    final AppToastRequest request = data.request;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AppSemanticColors semantic = AppSemanticColors.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool dark = theme.brightness == Brightness.dark;
    final Color accent = switch (request.kind) {
      AppToastKind.success => semantic.success,
      AppToastKind.warning => semantic.warning,
      AppToastKind.error => semantic.error,
      AppToastKind.info => semantic.info,
    };
    final IconData icon = switch (request.kind) {
      AppToastKind.success => AppIcons.success,
      AppToastKind.warning => AppIcons.warning,
      AppToastKind.error => AppIcons.warningOctagonFill,
      AppToastKind.info => AppIcons.info,
    };
    final String text = toastMessageText(l10n, request.message);
    final Color background = dark
        ? scheme.surfaceContainerHigh
        : scheme.surfaceContainerLowest;
    final Color outline = scheme.outlineVariant.withValues(
      alpha: dark ? AppMotion.sheetBorderAlpha : 0.6,
    );
    final double maxWidth =
        MediaQuery.sizeOf(context).width * AppMotion.toastMaxWidthFraction;

    final Widget card = Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadii.extraLargeShape,
          boxShadow: AppShadows.floating(theme.brightness),
        ),
        child: Material(
          key: const ValueKey<String>('app-toast'),
          color: background,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.extraLargeShape,
            side: BorderSide(
              color: outline,
              width: AppNavBar.borderWidth,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.min(maxWidth, AppMotion.toastMaxWidth),
              minHeight: request.hasAction ? AppSizes.touchTarget : 0,
            ),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md,
                AppSpacing.xs,
                request.hasAction ? AppSpacing.xxs : AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ExcludeSemantics(
                    child: Icon(
                      key: const ValueKey<String>('app-toast-icon'),
                      icon,
                      size: AppSizes.iconMedium,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Text(
                        text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurface,
                          height: 1.4,
                          fontFeatures: AppTextStyles.tabular,
                        ),
                      ),
                    ),
                  ),
                  if (request.hasAction) ...<Widget>[
                    const SizedBox(width: AppSpacing.xxs),
                    TextButton(
                      onPressed: () => AppToast.runAction(data.id),
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.primary,
                        minimumSize: const Size(
                          AppSizes.touchTarget,
                          AppSizes.touchTarget,
                        ),
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                        textStyle: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: Text(toastActionText(l10n, request.actionLabel!)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Listener(
      onPointerDown: (_) => AppToast.pause(data.id),
      onPointerUp: (_) => AppToast.resume(data.id),
      onPointerCancel: (_) => AppToast.resume(data.id),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (DragUpdateDetails details) {
          setState(() {
            _drag += details.delta;
          });
        },
        onPanEnd: (DragEndDetails details) {
          final double dx = _drag.dx.abs();
          final double dy = _drag.dy;
          final double velocity = details.velocity.pixelsPerSecond.distance;
          if (dx > AppMotion.toastSwipeDistance ||
              dy.abs() > AppMotion.toastSwipeDistance ||
              velocity > AppMotion.toastSwipeVelocity) {
            AppToast.dismiss();
            return;
          }
          setState(() => _drag = Offset.zero);
        },
        child: Transform.translate(offset: _drag, child: card),
      ),
    );
  }
}
