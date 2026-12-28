import 'dart:async';

/// Schedules the launcher-icon alias switch for the background only.
///
/// The aliases are never touched while the app is resumed: changing an
/// enabled alias in the foreground makes some launchers close the app. The
/// latest requested appearance wins, and the switch is skipped (and retried on
/// the next background) while the app is in a flow that must not be disturbed.
class LauncherIconScheduler {
  LauncherIconScheduler({
    required this.apply,
    required this.isBlocked,
    required this.onLog,
    this.debounce = const Duration(milliseconds: 1200),
  });

  final Future<void> Function(String mode) apply;
  final bool Function() isBlocked;
  final void Function(String message) onLog;
  final Duration debounce;

  bool _resumed = true;
  bool _disposed = false;
  String? _desired;
  Timer? _timer;

  /// The last requested mode, or null when the current variant is already
  /// in step with the appearance.
  String? get pendingMode => _desired;

  void onResumed() {
    _resumed = true;
    _timer?.cancel();
    _timer = null;
  }

  void onPaused() {
    _resumed = false;
    _schedule();
  }

  /// Records a theme change. Nothing runs until the app goes to the
  /// background, and a quick second change replaces the first one.
  void onThemeChanged(String mode) {
    _desired = mode;
    onLog('requested $mode (resumed=$_resumed)');
    if (!_resumed) _schedule();
  }

  /// Conditions changed (sign-in finished, download stopped): when already in
  /// the background, try the pending switch again.
  void onConditionsChanged() {
    if (!_resumed) _schedule();
  }

  void _schedule() {
    if (_disposed || _desired == null || _timer != null) return;
    _timer = Timer(debounce, () {
      _timer = null;
      unawaited(_fire());
    });
  }

  Future<void> _fire() async {
    if (_disposed || _resumed) {
      onLog('skip: app resumed');
      return;
    }
    final String? mode = _desired;
    if (mode == null) return;
    if (isBlocked()) {
      onLog('defer: auth or download in progress');
      return;
    }
    _desired = null;
    onLog('apply $mode in background');
    try {
      await apply(mode);
    } on Object {
      // Native failure leaves the icon unchanged; retry on next background.
      _desired ??= mode;
      onLog('failed: $mode');
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
  }
}
