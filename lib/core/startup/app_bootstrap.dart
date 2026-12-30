import 'dart:async';

import 'package:anilord/core/diagnostics/diagnostics_log.dart';
import 'package:anilord/core/startup/startup_guard.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One deferred startup step. [delay] staggers it so it never competes with
/// the first screen's data loading.
class DeferredStep {
  const DeferredStep({
    required this.name,
    required this.run,
    this.timeout = const Duration(seconds: 4),
    this.delay = Duration.zero,
  });

  final String name;
  final Future<void> Function() run;
  final Duration timeout;
  final Duration delay;
}

/// The before-first-frame phase.
///
/// Only the local preference store is read before `runApp`: it holds the
/// appearance and decides the first route. Every other step (diagnostics, the
/// minimum Hive storage, the native night-mode sync and the system chrome)
/// starts in the background and is guarded and bounded, so nothing it does
/// can hold the native splash.
class AppBootstrap {
  AppBootstrap({
    required this.guard,
    required this.openDiagnostics,
    required this.loadPreferences,
    required this.applyNightMode,
    required this.openMinimumStorage,
    required this.configureSystemChrome,
    this.diagnosticsTimeout = const Duration(milliseconds: 800),
    this.preferencesTimeout = const Duration(seconds: 2),
    this.nightModeTimeout = const Duration(milliseconds: 1500),
    this.storageTimeout = const Duration(seconds: 3),
  });

  final StartupGuard guard;
  final Future<void> Function() openDiagnostics;
  final Future<SharedPreferences?> Function() loadPreferences;
  final Future<void> Function(SharedPreferences? preferences) applyNightMode;
  final Future<void> Function() openMinimumStorage;
  final void Function() configureSystemChrome;
  final Duration diagnosticsTimeout;
  final Duration preferencesTimeout;
  final Duration nightModeTimeout;
  final Duration storageTimeout;

  /// Reads the local preference store. The only awaited startup step; it is
  /// bounded and returns null when the store cannot be read at all.
  Future<SharedPreferences?> preparePreferences() => guard.step<
    SharedPreferences?
  >('preferences', loadPreferences, timeout: preferencesTimeout);

  /// Starts diagnostics, the native night-mode sync and the system chrome
  /// without awaiting any of them.
  void startBackground({required SharedPreferences? preferences}) {
    unawaited(
      guard.step<bool>(
        'diagnostics',
        () async {
          await openDiagnostics();
          return true;
        },
        fallback: false,
        timeout: diagnosticsTimeout,
      ),
    );
    unawaited(
      guard.step<void>(
        'nativeNightMode',
        () => applyNightMode(preferences),
        timeout: nightModeTimeout,
      ),
    );
    guard.stepSync('systemChrome', configureSystemChrome);
  }

  /// Opens the minimum Hive storage in the background. The returned future
  /// completes when the boxes are open or the bounded step failed, so the
  /// splash can wait for it inside its own cap.
  Future<void> startStorage() {
    return guard
        .step<bool>(
          'storage',
          () async {
            await openMinimumStorage();
            return true;
          },
          fallback: false,
          timeout: storageTimeout,
        )
        .then((_) {});
  }
}

/// Starts deferred steps one after another with their small delays, without
/// awaiting their work: they run in the background after the first frame.
/// Every step is guarded and bounded, so a failing plugin never hurts the app.
Future<void> runDeferredSteps(
  StartupGuard guard,
  List<DeferredStep> steps,
) async {
  for (final DeferredStep step in steps) {
    if (step.delay > Duration.zero) {
      await Future<void>.delayed(step.delay);
    }
    unawaited(
      guard.step<void>(step.name, step.run, timeout: step.timeout),
    );
  }
}

/// Records the first content moment into the diagnostics timeline once.
void markFirstContent() => StartupGuard.markFirstContent();

/// A no-op logger used by tests or when diagnostics is unavailable.
void logStartupTimeline(
  String name, {
  int? startMs,
  int? endMs,
}) {
  DiagnosticsLog.instance.event(
    'startup',
    '$name start=${startMs ?? 0}ms end=${endMs ?? 0}ms',
  );
}
