import 'package:anilord/core/theme/app_tokens.dart';

/// The one rule set for the floating dock's visibility.
///
/// Priority:
/// 1. Forced hidden (keyboard, selection mode, full-screen/non-shell routes)
///    is owned by the shell and is not part of this scroll machine.
/// 2. Scroll hiding only accepts the primary vertical scrollable of the
///    active tab, with hysteresis so small jitters never toggle it. The dock
///    returns at the top and whenever the content is shorter than the screen.
/// 3. Tab change, returning to the shell, closing the keyboard and resuming
///    the app always restore it. Popups and sheets never affect it.
class DockVisibilityMachine {
  bool _hidden = false;
  double _accum = 0;
  bool _backToTop = false;

  bool get hidden => _hidden;
  bool get backToTop => _backToTop;

  void onScroll({
    required double pixels,
    required double delta,
    required double maxScrollExtent,
    required bool activeTab,
    required bool vertical,
    required int depth,
  }) {
    // Horizontal carousels, nested lists, other tabs and popup lists are
    // ignored completely.
    if (!activeTab || !vertical || depth != 0) return;
    _backToTop = pixels > AppMotion.backToTopThreshold;
    if (maxScrollExtent <= 0 || pixels <= AppMotion.navDockScrollThreshold) {
      _hidden = false;
      _accum = 0;
      return;
    }
    if (delta.abs() < 0.5) return;
    if ((delta > 0) != (_accum > 0)) _accum = 0;
    _accum += delta;
    if (_accum > AppMotion.navDockScrollThreshold) {
      _hidden = true;
      _accum = 0;
    } else if (_accum < -AppMotion.navDockScrollThreshold) {
      _hidden = false;
      _accum = 0;
    }
  }

  void onScrollEnd() => _accum = 0;

  void onTabChanged() => _reset();

  void onReturnToShell() => _reset();

  void onResume() => _reset();

  void onKeyboardChanged(bool open) {
    _accum = 0;
    if (!open) _hidden = false;
  }

  /// Opening or closing a popup never changes the dock state.
  void onPopupChanged() {}

  void onContentResized({required double maxScrollExtent}) {
    if (maxScrollExtent <= 0) {
      _hidden = false;
      _accum = 0;
    }
  }

  void _reset() {
    _hidden = false;
    _accum = 0;
    _backToTop = false;
  }
}
