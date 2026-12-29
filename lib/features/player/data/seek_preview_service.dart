import 'dart:collection';

import 'package:flutter/services.dart';

/// Frames for the seek bar preview.
///
/// Only a local downloaded file can produce a frame at an exact position: the
/// native side extracts it with MediaMetadataRetriever on a worker thread.
/// Streams have no position thumbnails, so [frameAt] returns `null` and the
/// seek bar shows the time alone without touching the network or the decoder.
class SeekPreviewService {
  static const MethodChannel _channel = MethodChannel('com.anilord.app/media');

  static const int _width = 176;
  static const int _maxCached = 24;

  final LinkedHashMap<String, Uint8List?> _cache =
      LinkedHashMap<String, Uint8List?>();
  String? _activePath;
  int _generation = 0;

  /// One frame per whole second; keyframes move slowly, so a new frame is not
  /// requested while the finger stays inside the same second.
  Future<Uint8List?> frameAt({
    required String path,
    required Duration position,
  }) async {
    if (path != _activePath) {
      _activePath = path;
      _cache.clear();
    }
    final int generation = ++_generation;
    final int seconds = position.inSeconds < 0 ? 0 : position.inSeconds;
    final String key = '$path|$seconds';
    if (_cache.containsKey(key)) {
      final Uint8List? cached = _cache.remove(key);
      _cache[key] = cached;
      return cached;
    }
    Uint8List? bytes;
    try {
      bytes = await _channel.invokeMethod<Uint8List>(
        'frameAt',
        <String, Object>{
          'path': path,
          'timeMs': seconds * 1000,
          'width': _width,
        },
      );
    } on Object {
      bytes = null;
    }
    // A slow answer for an older drag position is dropped.
    if (generation != _generation) return null;
    _cache[key] = bytes;
    while (_cache.length > _maxCached) {
      _cache.remove(_cache.keys.first);
    }
    return bytes;
  }

  void clear() {
    _generation++;
    _cache.clear();
    _activePath = null;
  }
}
