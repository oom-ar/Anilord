import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('com.anilord.app/settings');

/// Keeps the native window's night mode in step with the appearance choice.
///
/// Android reads this before drawing the launch window, so the native splash
/// and the Flutter splash share one background instead of flashing white in
/// the dark. Failures are ignored: the app still follows its own theme.
Future<void> syncNativeNightMode(String mode) async {
  try {
    await _channel.invokeMethod<void>('setNightMode', <String, Object?>{
      'mode': mode,
    });
  } on Object {
    // A platform without the channel keeps the Flutter theme only.
  }
}

/// Applies the pending launcher-icon variant. Called only while the app is in
/// the background (after the debounce) or by the native cold-start path.
Future<void> syncNativeLauncherIcon(String mode) async {
  try {
    await _channel.invokeMethod<void>('syncLauncherIcon', <String, Object?>{
      'mode': mode,
    });
  } on Object {
    // A platform without the channel keeps its current icon.
  }
}
