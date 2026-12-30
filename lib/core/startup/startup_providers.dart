import 'dart:async';

import 'package:anilord/core/session/firestore_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Initializes the backend (Firebase) lazily, behind the splash and in parallel
/// with the first frame. The work starts once and every caller shares it.
class BackendBootstrap {
  BackendBootstrap(this.run);

  final Future<void> Function() run;
  Future<void>? _future;

  Future<void> ensureStarted() => _future ??= run();
}

/// Signals that the splash has handed over to the first real screen and its
/// first frame is on screen. Deferred startup work waits for this moment.
class StartupContentGate {
  final Completer<void> _shown = Completer<void>();

  bool get isShown => _shown.isCompleted;
  Future<void> get whenShown => _shown.future;

  void markShown() {
    if (!_shown.isCompleted) _shown.complete();
  }
}

/// Overridden in `main`; tests get their own gate.
final startupContentGateProvider = Provider<StartupContentGate>(
  (Ref ref) => StartupContentGate(),
);

/// Overridden in `main`; tests get an already-ready no-op backend.
final backendBootstrapperProvider = Provider<BackendBootstrap>(
  (Ref ref) => BackendBootstrap(() async {}),
);

/// Completes when the Hive boxes the first screen reads are open, or when the
/// bounded open step failed. Overridden in `main`; a ready future elsewhere.
final minimumStorageReadyProvider = Provider<Future<void>>(
  (Ref ref) => Future<void>.value(),
);

/// The exact order before the first Firestore access: Firebase is ready first,
/// then a pending cache wipe finishes (bounded) before the auth repository or
/// its Firestore stream is created.
Future<void> prepareBeforeAuth({
  required BackendBootstrap backend,
  required SharedPreferences preferences,
  required Future<void> Function() wipe,
}) async {
  await backend.ensureStarted();
  await ensurePendingFirestoreWipeDone(preferences: preferences, wipe: wipe);
}
