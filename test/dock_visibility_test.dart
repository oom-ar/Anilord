import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/dock_visibility.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const double threshold = AppMotion.navDockScrollThreshold;

  DockVisibilityMachine machine() => DockVisibilityMachine();

  void scroll(
    DockVisibilityMachine m, {
    required double pixels,
    required double delta,
    double extent = 2000,
    bool active = true,
    bool vertical = true,
    int depth = 0,
  }) => m.onScroll(
    pixels: pixels,
    delta: delta,
    maxScrollExtent: extent,
    activeTab: active,
    vertical: vertical,
    depth: depth,
  );

  test('scroll down hides only after the hysteresis threshold', () {
    final DockVisibilityMachine m = machine();
    scroll(m, pixels: 100, delta: threshold / 2);
    expect(m.hidden, isFalse);
    scroll(m, pixels: 120, delta: threshold);
    expect(m.hidden, isTrue);
  });

  test('small jitter around the threshold never toggles the dock', () {
    final DockVisibilityMachine m = machine();
    for (int i = 0; i < 20; i++) {
      scroll(m, pixels: 200, delta: 2);
      scroll(m, pixels: 198, delta: -2);
    }
    expect(m.hidden, isFalse);
  });

  test('upward scroll brings the dock back', () {
    final DockVisibilityMachine m = machine();
    scroll(m, pixels: 300, delta: threshold + 1);
    expect(m.hidden, isTrue);
    scroll(m, pixels: 250, delta: -(threshold + 1));
    expect(m.hidden, isFalse);
  });

  test('horizontal, nested, inactive and popup scrollables are ignored', () {
    final DockVisibilityMachine m = machine();
    scroll(m, pixels: 300, delta: 500, vertical: false);
    scroll(m, pixels: 300, delta: 500, depth: 1);
    scroll(m, pixels: 300, delta: 500, active: false);
    expect(m.hidden, isFalse);
  });

  test('at the top and with short content the dock is always visible', () {
    final DockVisibilityMachine m = machine();
    scroll(m, pixels: 500, delta: threshold + 1);
    expect(m.hidden, isTrue);
    scroll(m, pixels: 10, delta: -100);
    expect(m.hidden, isFalse);
    scroll(m, pixels: 500, delta: threshold + 1);
    expect(m.hidden, isTrue);
    scroll(m, pixels: 500, delta: 1, extent: 0);
    expect(m.hidden, isFalse);
  });

  test('tab change, return, resume and keyboard close restore the dock', () {
    for (final void Function(DockVisibilityMachine) restore
        in <void Function(DockVisibilityMachine)>[
          (DockVisibilityMachine m) => m.onTabChanged(),
          (DockVisibilityMachine m) => m.onReturnToShell(),
          (DockVisibilityMachine m) => m.onResume(),
          (DockVisibilityMachine m) {
            m.onKeyboardChanged(true);
            m.onKeyboardChanged(false);
          },
        ]) {
      final DockVisibilityMachine m = machine();
      scroll(m, pixels: 500, delta: threshold + 1);
      expect(m.hidden, isTrue);
      restore(m);
      expect(m.hidden, isFalse);
    }
  });

  test('popups never change the state', () {
    final DockVisibilityMachine m = machine();
    scroll(m, pixels: 500, delta: threshold + 1);
    m.onPopupChanged();
    expect(m.hidden, isTrue);
    m.onPopupChanged();
    expect(m.hidden, isTrue);
  });

  test('back-to-top appears after deep scrolling and resets on tab change', () {
    final DockVisibilityMachine m = machine();
    scroll(m, pixels: AppMotion.backToTopThreshold + 10, delta: 1);
    expect(m.backToTop, isTrue);
    m.onTabChanged();
    expect(m.backToTop, isFalse);
  });
}
