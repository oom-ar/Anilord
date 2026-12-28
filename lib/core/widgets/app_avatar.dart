import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Decodes an avatar once and keeps one [ImageProvider] per content hash and
/// decode width for the whole process. Every route that shows the same avatar
/// receives the exact same provider instance, so the image cache is reused and
/// the picture never resets to its placeholder during a route transition.
class AvatarImageCache {
  AvatarImageCache();

  static final AvatarImageCache instance = AvatarImageCache();

  static const int _maxEntries = 16;
  final Map<String, ImageProvider<Object>> _providers =
      <String, ImageProvider<Object>>{};
  final Map<String, Future<ImageProvider<Object>>> _pending =
      <String, Future<ImageProvider<Object>>>{};

  /// A content-hash key for the source: data URLs are hashed over their whole
  /// content, other sources over their path.
  static String keyFor(String source, int cacheWidth) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < source.length; i++) {
      hash ^= source.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return '${source.length}:$hash:$cacheWidth';
  }

  /// The cached provider, or null before the first decode finishes.
  ImageProvider<Object>? lookup(String source, int cacheWidth) {
    if (source.isEmpty) return null;
    return _providers[keyFor(source, cacheWidth)];
  }

  /// Decodes the source (base64 images off the UI isolate) once and caches the
  /// resulting provider. Concurrent calls share the same future.
  Future<ImageProvider<Object>> resolve(String source, int cacheWidth) {
    final String key = keyFor(source, cacheWidth);
    final ImageProvider<Object>? cached = _providers[key];
    if (cached != null) return Future<ImageProvider<Object>>.value(cached);
    final Future<ImageProvider<Object>>? pending = _pending[key];
    if (pending != null) return pending;
    final Future<ImageProvider<Object>> future = _create(
      source,
      cacheWidth,
    ).then((ImageProvider<Object> provider) {
      if (_providers.length >= _maxEntries) {
        _providers.remove(_providers.keys.first);
      }
      _providers[key] = provider;
      _pending.remove(key);
      return provider;
    }, onError: (Object error, StackTrace stack) {
      _pending.remove(key);
      throw error;
    });
    _pending[key] = future;
    return future;
  }

  Future<ImageProvider<Object>> _create(String source, int cacheWidth) async {
    ImageProvider<Object> provider;
    if (source.startsWith('http://') || source.startsWith('https://')) {
      provider = NetworkImage(source);
    } else if (source.startsWith('data:')) {
      final String payload = source.split(',').last;
      final Uint8List bytes = await Isolate.run<Uint8List>(
        () => base64Decode(payload),
      );
      provider = MemoryImage(bytes);
    } else {
      provider = FileImage(File(source));
    }
    return cacheWidth > 0
        ? ResizeImage(provider, width: cacheWidth, allowUpscaling: false)
        : provider;
  }

  void clear() {
    _providers.clear();
    _pending.clear();
  }
}

/// The person's picture in a circle, ringed in a neutral hairline.
///
/// A stored photo (base64 data URL or a local file path) and a Google photo
/// (https URL) are both shown; without one the circle falls back to the
/// first letter of the display name on a deterministic colour. The space is
/// always reserved to [size], so loading never shifts the layout.
class AppAvatar extends StatefulWidget {
  const AppAvatar({
    this.avatarUrl,
    this.displayName,
    this.size = 88,
    this.cache,
    super.key,
  });

  final String? avatarUrl;
  final String? displayName;
  final double size;
  final AvatarImageCache? cache;

  @override
  State<AppAvatar> createState() => _AppAvatarState();
}

class _AppAvatarState extends State<AppAvatar> {
  ImageProvider<Object>? _provider;
  int _cacheWidth = 0;
  String? _source;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant AppAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatarUrl != widget.avatarUrl ||
        oldWidget.size != widget.size ||
        oldWidget.cache != widget.cache) {
      _provider = null;
      _source = null;
      _sync();
    }
  }

  void _sync() {
    final String source = widget.avatarUrl ?? '';
    final int cacheWidth = (widget.size * MediaQuery.devicePixelRatioOf(context))
        .round();
    if (_source == source && _cacheWidth == cacheWidth) return;
    _source = source;
    _cacheWidth = cacheWidth;
    if (source.isEmpty) {
      _provider = null;
      return;
    }
    final AvatarImageCache cache = widget.cache ?? AvatarImageCache.instance;
    final ImageProvider<Object>? cached = cache.lookup(
      source,
      cacheWidth,
    );
    if (cached != null) {
      _provider = cached;
      return;
    }
    _provider = null;
    final int generation = ++_generation;
    cache
        .resolve(source, cacheWidth)
        .then((ImageProvider<Object> provider) {
          if (!mounted || generation != _generation) return;
          setState(() => _provider = provider);
        })
        .catchError((Object _) {
          // Keep the fallback circle when the stored data cannot be decoded.
        });
  }

  int _generation = 0;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Container(
      width: widget.size,
      height: widget.size,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: scheme.onSurface.withValues(alpha: 0.12),
          width: 1.2,
        ),
      ),
      child: ClipOval(
        child: SizedBox.expand(
          child: _provider == null
              ? _fallback(context, scheme)
              : Image(
                  image: _provider!,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  errorBuilder:
                      (
                        BuildContext context,
                        Object error,
                        StackTrace? stackTrace,
                      ) => _fallback(context, scheme),
                ),
        ),
      ),
    );
  }

  /// The initial of the display name on a colour chosen only by that letter,
  /// so the same person always gets the same circle.
  Widget _fallback(BuildContext context, ColorScheme scheme) {
    final String name = (widget.displayName ?? '').trim();
    final String initial = name.isEmpty ? '' : name.substring(0, 1);
    final Color background = initial.isEmpty
        ? scheme.surfaceContainerHighest
        : _tint(initial.codeUnitAt(0), scheme.brightness);
    return ColoredBox(
      color: background,
      child: Center(
        child: initial.isEmpty
            ? Icon(
                AppIcons.user,
                size: widget.size * 0.42,
                color: scheme.onSurfaceVariant,
              )
            : Text(
                initial.toUpperCase(),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: widget.size * 0.34,
                  fontWeight: FontWeight.w600,
                  color: scheme.brightness == Brightness.dark
                      ? scheme.onSurface
                      : AppColors.mediaWhite,
                ),
              ),
      ),
    );
  }

  /// Six muted tints; the letter picks one deterministically.
  static Color _tint(int seed, Brightness brightness) {
    final Color base = AppColors.avatarTints[seed % AppColors.avatarTints.length];
    return brightness == Brightness.dark
        ? Color.alphaBlend(base.withValues(alpha: 0.55), AppColors.mediaScrim)
        : base;
  }
}
