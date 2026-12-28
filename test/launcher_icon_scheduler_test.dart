import 'package:anilord/core/system/launcher_icon_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no call while resumed; one call after pause with the latest mode', () async {
    final List<String> calls = <String>[];
    final List<String> logs = <String>[];
    final LauncherIconScheduler scheduler = LauncherIconScheduler(
      apply: (String mode) async => calls.add(mode),
      isBlocked: () => false,
      onLog: logs.add,
      debounce: const Duration(milliseconds: 5),
    );
    scheduler.onThemeChanged('dark');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls, isEmpty);

    scheduler.onPaused();
    scheduler.onThemeChanged('light');
    scheduler.onThemeChanged('dark');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls, <String>['dark']);
    expect(scheduler.pendingMode, isNull);
  });

  test('unchanged theme causes no call', () async {
    final List<String> calls = <String>[];
    final LauncherIconScheduler scheduler = LauncherIconScheduler(
      apply: (String mode) async => calls.add(mode),
      isBlocked: () => false,
      onLog: (_) {},
      debounce: const Duration(milliseconds: 5),
    );
    scheduler.onPaused();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls, isEmpty);
  });

  test('resume during debounce cancels the pending call', () async {
    final List<String> calls = <String>[];
    final LauncherIconScheduler scheduler = LauncherIconScheduler(
      apply: (String mode) async => calls.add(mode),
      isBlocked: () => false,
      onLog: (_) {},
      debounce: const Duration(milliseconds: 10),
    );
    scheduler.onThemeChanged('dark');
    scheduler.onPaused();
    await Future<void>.delayed(const Duration(milliseconds: 2));
    scheduler.onResumed();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls, isEmpty);
  });

  test('blocked flow defers the switch until a later background', () async {
    final List<String> calls = <String>[];
    bool blocked = true;
    final LauncherIconScheduler scheduler = LauncherIconScheduler(
      apply: (String mode) async => calls.add(mode),
      isBlocked: () => blocked,
      onLog: (_) {},
      debounce: const Duration(milliseconds: 5),
    );
    scheduler.onThemeChanged('dark');
    scheduler.onPaused();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls, isEmpty);
    expect(scheduler.pendingMode, 'dark');

    blocked = false;
    scheduler.onPaused();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls, <String>['dark']);
  });

  test('a failing apply keeps the desired mode for the next background', () async {
    int attempts = 0;
    final LauncherIconScheduler scheduler = LauncherIconScheduler(
      apply: (String mode) async {
        attempts++;
        if (attempts == 1) throw StateError('native');
      },
      isBlocked: () => false,
      onLog: (_) {},
      debounce: const Duration(milliseconds: 5),
    );
    scheduler.onThemeChanged('dark');
    scheduler.onPaused();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(scheduler.pendingMode, 'dark');
    scheduler.onPaused();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(attempts, 2);
    expect(scheduler.pendingMode, isNull);
  });
}
