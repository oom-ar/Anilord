import 'dart:async';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Watches `config/app` for the admin's minimum allowed version, but only
/// after the backend is ready. It lives beside the content as an independent
/// side-effect host: if Firebase is missing, slow or failing, the app keeps
/// working, the locally stored minimum version stays in force, and the
/// subscription is attempted again later.
class UpdateConfigSync extends ConsumerStatefulWidget {
  const UpdateConfigSync({super.key});

  @override
  ConsumerState<UpdateConfigSync> createState() => _UpdateConfigSyncState();
}

class _UpdateConfigSyncState extends ConsumerState<UpdateConfigSync> {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  Timer? _retry;
  bool _subscribed = false;

  @override
  void dispose() {
    _sub?.cancel();
    _sub = null;
    _retry?.cancel();
    _retry = null;
    super.dispose();
  }

  void _cancel() {
    _sub?.cancel();
    _sub = null;
    _retry?.cancel();
    _retry = null;
    _subscribed = false;
  }

  void _scheduleRetry() {
    if (_retry != null) return;
    _retry = Timer(const Duration(seconds: 20), () {
      _retry = null;
      if (!mounted) return;
      if (ref.read(backendReadyProvider).asData?.value ?? false) {
        _subscribe();
      } else {
        _scheduleRetry();
      }
    });
  }

  void _subscribe() {
    if (!mounted) return;
    _sub?.cancel();
    _sub = null;
    _retry?.cancel();
    _retry = null;
    try {
      final FirebaseFirestore? firestore = Backend.firestoreOrNull;
      if (firestore == null) {
        _scheduleRetry();
        return;
      }
      _sub = firestore
          .collection('config')
          .doc('app')
          .snapshots()
          .listen(
            _onConfig,
            onError: (Object error, StackTrace stack) {
              Backend.recordError(error, stack);
              _sub?.cancel();
              _sub = null;
              _scheduleRetry();
            },
          );
    } on Object catch (error, stack) {
      Backend.recordError(error, stack);
      _scheduleRetry();
    }
  }

  void _onConfig(DocumentSnapshot<Map<String, dynamic>> snap) {
    if (!mounted) return;
    try {
      final Map<String, dynamic>? data = snap.data();
      if (data == null) return;
      final Object? raw = data['minimumVersion'];
      if (raw is String) unawaited(_applyMinimumVersion(raw));
    } on Object catch (error, stack) {
      Backend.recordError(error, stack);
    }
  }

  /// Saves the admin floor at once, even if the update state has not opened
  /// its preference store yet, so it stays in force while Firebase is away.
  Future<void> _applyMinimumVersion(String raw) async {
    final String next = raw.trim();
    if (next.isNotEmpty && !RegExp(r'^\d+\.\d+\.\d+$').hasMatch(next)) {
      return;
    }
    try {
      final SharedPreferences prefs = ref.read(sharedPreferencesProvider);
      if ((prefs.getString(StorageKeys.minimumVersion) ?? '') != next) {
        await prefs.setString(StorageKeys.minimumVersion, next);
      }
      await UpdateCenter.instance.setMinimumVersion(next);
    } on Object catch (error, stack) {
      Backend.recordError(error, stack);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool ready = ref.watch(backendReadyProvider).asData?.value ?? false;
    if (ready && !_subscribed) {
      _subscribed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _subscribe();
      });
    } else if (!ready && _subscribed) {
      _cancel();
    }
    return const SizedBox.shrink();
  }
}
