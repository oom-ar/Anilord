import 'dart:async';

import 'package:anilord/core/session/firestore_cache.dart';
import 'package:anilord/core/startup/backend.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Initializes the backend (Firebase) lazily, behind the first screen and in
/// parallel with the first frame. The work starts once and every caller shares
/// it. A failed start never escapes: [retry] can try again later while the app
/// keeps working without Firebase.
class BackendBootstrap {
  BackendBootstrap(this.run, {this.retry});

  final Future<void> Function() run;

  /// Tries to start Firebase again after a failed or slow start.
  final Future<bool> Function()? retry;
  Future<void>? _future;

  Future<void> ensureStarted() => _future ??= _start();

  Future<void> _start() async {
    try {
      await run();
    } on Object catch (error, stack) {
      Backend.recordError(error, stack);
    }
  }

  Future<bool> retryNow() async {
    if (Backend.isReady) return true;
    final Future<bool> Function()? again = retry;
    if (again == null) return false;
    try {
      return await again();
    } on Object catch (error, stack) {
      Backend.recordError(error, stack);
      return false;
    }
  }
}

/// Signals that the first screen has handed over and its first frame is on
/// screen. Deferred startup work waits for this moment.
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

/// How often a failed or slow Firebase start is retried while the app runs.
const Duration kBackendRetryInterval = Duration(seconds: 15);

/// True once Firebase is ready. Emits false right after the bootstrap settled
/// without Firebase, keeps retrying, and flips to true when it finally starts
/// so watchers subscribe again. It never throws.
final backendReadyProvider = StreamProvider<bool>((Ref ref) {
  final BackendBootstrap backend = ref.watch(backendBootstrapperProvider);
  final StreamController<bool> controller = StreamController<bool>();
  bool disposed = false;
  Timer? retryTimer;

  ref.onDispose(() {
    disposed = true;
    retryTimer?.cancel();
    retryTimer = null;
    if (!controller.isClosed) unawaited(controller.close());
  });

  Future<void> run() async {
    try {
      await backend.ensureStarted();
    } on Object catch (error, stack) {
      Backend.recordError(error, stack);
    }
    if (disposed || controller.isClosed) return;
    if (Backend.isReady) {
      controller.add(true);
      return;
    }
    controller.add(false);
    retryTimer = Timer.periodic(kBackendRetryInterval, (_) async {
      if (disposed || Backend.isReady) {
        retryTimer?.cancel();
        retryTimer = null;
        return;
      }
      try {
        final bool ready = await backend.retryNow();
        if (ready && !disposed && !controller.isClosed) {
          retryTimer?.cancel();
          retryTimer = null;
          controller.add(true);
        }
      } on Object catch (error, stack) {
        Backend.recordError(error, stack);
      }
    });
  }

  unawaited(run());
  return controller.stream;
});

/// Whether the backend is ready for Firebase access right now. Watches
/// [backendReadyProvider] so the caller rebuilds when it becomes ready.
bool backendReadyOf(Ref ref) =>
    ref.watch(backendReadyProvider).asData?.value ?? false;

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
