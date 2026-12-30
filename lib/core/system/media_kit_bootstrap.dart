import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';

/// Initializes media_kit once, on the first player use, not during start-up.
abstract final class MediaKitBootstrap {
  static void Function() _initialize = MediaKit.ensureInitialized;
  static bool _ready = false;

  static bool get isReady => _ready;

  static void ensureReady() {
    if (_ready) return;
    _ready = true;
    _initialize();
  }

  /// Tests only: replace the native initializer and reset the once-only flag.
  @visibleForTesting
  static void debugConfigure({void Function()? initialize}) {
    _initialize = initialize ?? MediaKit.ensureInitialized;
    _ready = false;
  }
}
