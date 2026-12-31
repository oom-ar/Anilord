import 'package:anilord/features/sync/data/sync_firestore.dart';

/// One device signed in to the account, stored in `users/{uid}/devices/{id}`.
class AccountDevice {
  const AccountDevice({
    required this.id,
    required this.name,
    required this.platform,
    required this.appVersion,
    this.lastActiveAt,
    this.createdAt,
    this.signedOut = false,
  });

  final String id;
  final String name;
  final String platform;
  final String appVersion;
  final DateTime? lastActiveAt;
  final DateTime? createdAt;
  final bool signedOut;

  factory AccountDevice.fromDoc(String id, Map<String, Object?> data) {
    return AccountDevice(
      id: id,
      name: (data['name'] as String?) ?? '',
      platform: (data['platform'] as String?) ?? 'other',
      appVersion: (data['appVersion'] as String?) ?? '',
      lastActiveAt: remoteDate(data['lastActiveAt']),
      createdAt: remoteDate(data['createdAt']),
      signedOut: data['signedOut'] == true,
    );
  }
}

/// The result of registering or updating this device in the cloud.
enum DeviceTouchOutcome { active, revoked }
