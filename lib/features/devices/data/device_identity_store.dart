import 'dart:io';

import 'package:anilord/features/devices/domain/device_identity.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kDeviceIdKey = 'device.id';
const String kDeviceNameKey = 'device.name';

/// How often this device refreshes its last-activity stamp. Kept long to stay
/// well inside the free daily write quota.
const Duration kDeviceHeartbeatInterval = Duration(hours: 6);

class DeviceIdentity {
  const DeviceIdentity({
    required this.id,
    required this.name,
    required this.platform,
    required this.appVersion,
  });

  final String id;
  final String name;
  final String platform;
  final String appVersion;
}

/// Returns this device's id, name, platform and app version. The id and name
/// are created once and stored locally; a sign-out wipes them so the next
/// session gets a fresh id.
Future<DeviceIdentity> ensureDeviceIdentity(SharedPreferences prefs) async {
  String? id = prefs.getString(kDeviceIdKey);
  if (id == null || id.isEmpty) {
    id = newDeviceId();
    await prefs.setString(kDeviceIdKey, id);
  }
  String platform = 'other';
  try {
    final String os = Platform.operatingSystem;
    platform = os == 'android' ? 'android' : (os == 'ios' ? 'ios' : 'other');
  } on Object {
    platform = 'other';
  }
  String appVersion = '0';
  try {
    final PackageInfo info = await PackageInfo.fromPlatform();
    appVersion = info.version.isEmpty ? '0' : info.version;
  } on Object {
    appVersion = '0';
  }
  String? name = prefs.getString(kDeviceNameKey);
  if (name == null || name.trim().isEmpty) {
    String host = '';
    try {
      host = Platform.localHostname.trim();
    } on Object {
      host = '';
    }
    if (host.isEmpty || host == 'localhost') {
      host = platform == 'android'
          ? 'Android'
          : (platform == 'ios' ? 'iPhone' : 'Device');
    }
    name = host.length > 60 ? host.substring(0, 60) : host;
    await prefs.setString(kDeviceNameKey, name);
  }
  return DeviceIdentity(
    id: id,
    name: name,
    platform: platform,
    appVersion: appVersion,
  );
}

/// Remembers the name this device was renamed to, so the local name and the
/// cloud copy stay the same.
Future<void> saveLocalDeviceName(SharedPreferences prefs, String name) =>
    prefs.setString(kDeviceNameKey, name);
