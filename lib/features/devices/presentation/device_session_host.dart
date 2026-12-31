import 'dart:async';

import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/devices/data/device_identity_store.dart';
import 'package:anilord/features/devices/data/devices_repository.dart';
import 'package:anilord/features/devices/domain/account_device.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps this device registered in `users/{uid}/devices` while an account is
/// signed in, refreshes its last activity every few hours, and signs out as
/// soon as the account marks this device as signed out.
class DeviceSessionHost extends ConsumerStatefulWidget {
  const DeviceSessionHost({super.key});

  @override
  ConsumerState<DeviceSessionHost> createState() => _DeviceSessionHostState();
}

class _DeviceSessionHostState extends ConsumerState<DeviceSessionHost> {
  String? _activeUid;
  StreamSubscription<AccountDevice?>? _sub;
  Timer? _heartbeat;
  bool _starting = false;
  bool _revokedHandled = false;

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _stop() {
    _sub?.cancel();
    _sub = null;
    _heartbeat?.cancel();
    _heartbeat = null;
    _activeUid = null;
  }

  @override
  Widget build(BuildContext context) {
    final AppUser? user = ref.watch(authControllerProvider).asData?.value;
    final String? uid =
        (user != null && !user.isGuest && user.emailVerified) ? user.id : null;
    if (uid == null) {
      if (_activeUid != null) _stop();
    } else if (uid != _activeUid && !_starting) {
      unawaited(_start(uid));
    }
    return const SizedBox.shrink();
  }

  Future<void> _start(String uid) async {
    _starting = true;
    try {
      final DeviceIdentity identity = await ensureDeviceIdentity(
        ref.read(sharedPreferencesProvider),
      );
      if (!mounted) return;
      _stop();
      _activeUid = uid;
      _revokedHandled = false;
      final DevicesRepository repo = ref.read(devicesRepositoryProvider);
      _sub = repo.watchOne(uid, identity.id).listen(
        (AccountDevice? device) {
          if (device != null && device.signedOut) _onRevoked();
        },
        onError: (Object _) {
          // The connection status decides when the flag can be read.
        },
      );
      unawaited(_refresh(uid, identity, repo));
      _heartbeat?.cancel();
      _heartbeat = Timer.periodic(kDeviceHeartbeatInterval, (_) {
        unawaited(_refresh(uid, identity, repo));
      });
    } on Object {
      // No identity yet: the next session change tries again.
    } finally {
      _starting = false;
    }
  }

  Future<void> _refresh(
    String uid,
    DeviceIdentity identity,
    DevicesRepository repo,
  ) async {
    try {
      final DeviceTouchOutcome outcome = await repo.touch(
        uid,
        deviceId: identity.id,
        name: identity.name,
        platform: identity.platform,
        appVersion: identity.appVersion,
      );
      if (outcome == DeviceTouchOutcome.revoked) _onRevoked();
    } on Object {
      // Offline: the live listener reads the flag at the first connection.
    }
  }

  void _onRevoked() {
    if (_revokedHandled || !mounted) return;
    final String? uid = _activeUid;
    if (uid == null) return;
    final AppUser? current = ref.read(authControllerProvider).asData?.value;
    if (current == null || current.id != uid) return;
    _revokedHandled = true;
    _stop();
    unawaited(ref.read(authControllerProvider.notifier).signOutDeviceRevoked());
  }
}
