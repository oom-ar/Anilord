import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

class _PendingError {
  const _PendingError(this.error, this.stack, this.fatal);

  final Object error;
  final StackTrace stack;
  final bool fatal;
}

/// The one gateway to Firebase.
///
/// This is the only app-side file allowed to read `FirebaseFirestore.instance`,
/// `FirebaseAuth.instance` or `FirebaseCrashlytics.instance` (enforced by
/// `tools/check_firebase_gate.py`). Callers get a nullable accessor when the
/// backend may still be starting, or wait for `backendReadyProvider` before
/// they subscribe.
abstract final class Backend {
  static final List<_PendingError> _pendingErrors = <_PendingError>[];
  static const int _maxPendingErrors = 40;

  /// True when a default Firebase app exists. Never throws.
  static bool get isReady {
    try {
      return Firebase.apps.isNotEmpty;
    } on Object {
      return false;
    }
  }

  static FirebaseFirestore? get firestoreOrNull {
    if (!isReady) return null;
    try {
      return FirebaseFirestore.instance;
    } on Object {
      return null;
    }
  }

  static FirebaseAuth? get authOrNull {
    if (!isReady) return null;
    try {
      return FirebaseAuth.instance;
    } on Object {
      return null;
    }
  }

  static FirebaseCrashlytics? get crashlyticsOrNull {
    if (!isReady) return null;
    try {
      return FirebaseCrashlytics.instance;
    } on Object {
      return null;
    }
  }

  /// Use only after backend readiness; throws a clear state error otherwise.
  static FirebaseFirestore get firestore =>
      firestoreOrNull ?? (throw StateError('Backend not ready'));

  /// Use only after backend readiness; throws a clear state error otherwise.
  static FirebaseAuth get auth =>
      authOrNull ?? (throw StateError('Backend not ready'));

  /// Records an error even before Crashlytics is ready: it is kept in a small
  /// queue and replayed by [onCrashlyticsReady] once Firebase starts.
  static void recordError(Object error, StackTrace stack, {bool fatal = false}) {
    final FirebaseCrashlytics? crashlytics = crashlyticsOrNull;
    if (crashlytics != null) {
      unawaited(
        crashlytics
            .recordError(error, stack, fatal: fatal)
            .catchError((Object _) {}),
      );
      return;
    }
    if (_pendingErrors.length >= _maxPendingErrors) {
      _pendingErrors.removeAt(0);
    }
    _pendingErrors.add(_PendingError(error, stack, fatal));
  }

  static void recordFlutterError(FlutterErrorDetails details) {
    recordError(
      details.exception,
      details.stack ?? StackTrace.current,
      fatal: true,
    );
  }

  /// Replays the errors recorded before Crashlytics was available.
  static Future<void> onCrashlyticsReady() async {
    final FirebaseCrashlytics? crashlytics = crashlyticsOrNull;
    if (crashlytics == null || _pendingErrors.isEmpty) return;
    final List<_PendingError> pending = List<_PendingError>.of(_pendingErrors);
    _pendingErrors.clear();
    for (final _PendingError item in pending) {
      try {
        await crashlytics.recordError(item.error, item.stack, fatal: item.fatal);
      } on Object {
        // Crash reporting is best-effort.
      }
    }
  }

  static Future<void> setCrashlyticsUser(String id) async {
    final FirebaseCrashlytics? crashlytics = crashlyticsOrNull;
    if (crashlytics == null) return;
    try {
      await crashlytics.setUserIdentifier(id);
    } on Object {
      // Crash reporting is best-effort.
    }
  }

  static Future<void> setCrashlyticsKey(String key, Object value) async {
    final FirebaseCrashlytics? crashlytics = crashlyticsOrNull;
    if (crashlytics == null) return;
    try {
      await crashlytics.setCustomKey(key, value);
    } on Object {
      // Crash reporting is best-effort.
    }
  }

  static Future<void> clearCrashlyticsIdentity() async {
    final FirebaseCrashlytics? crashlytics = crashlyticsOrNull;
    if (crashlytics == null) return;
    try {
      await crashlytics.setUserIdentifier('');
      for (final String key in <String>[
        'sync_enabled',
        'app_version',
        'build_number',
      ]) {
        await crashlytics.setCustomKey(key, '');
      }
    } on Object {
      // Crash reporting is best-effort.
    }
  }
}
