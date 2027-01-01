import 'dart:convert';
import 'dart:ffi';

import 'package:anilord/core/updates/update_logic.dart';
import 'package:dio/dio.dart';

class AppAsset {
  const AppAsset({
    required this.name,
    required this.url,
    this.size = 0,
    this.digest = '',
  });

  final String name;
  final String url;
  final int size;

  /// The `sha256:...` digest GitHub publishes for the asset, when present.
  final String digest;

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'url': url,
    'size': size,
    'digest': digest,
  };

  static AppAsset fromJson(Map<String, Object?> json) => AppAsset(
    name: json['name']?.toString() ?? '',
    url: json['url']?.toString() ?? '',
    size: (json['size'] as num?)?.toInt() ?? 0,
    digest: json['digest']?.toString() ?? '',
  );
}

/// One published release of Anilord, as read from the repository.
class AppRelease {
  const AppRelease({
    required this.version,
    required this.notes,
    required this.assets,
    this.pageUrl = '',
    this.publishedAt,
  });

  final String version;
  final String notes;
  final List<AppAsset> assets;

  /// The release page on the repository.
  final String pageUrl;

  /// When the release was published, for the release history.
  final DateTime? publishedAt;

  /// The release notes split into «جديد» and «إصلاحات».
  ReleaseNotes get parsedNotes => parseReleaseNotes(notes);

  /// Release notes without any technical line (hash tables, checksums) for
  /// display in the changelog sheet and the what's new screen.
  String get displayNotes {
    final List<String> kept = <String>[];
    for (final String raw in notes.split(RegExp(r'\r?\n'))) {
      final String line = raw.trim();
      if (_isTechnicalNoteLine(line)) continue;
      if (RegExp(r'^#{1,6}\s*sha-?256', caseSensitive: false).hasMatch(line)) {
        continue;
      }
      kept.add(raw);
    }
    return kept.join('\n').trim();
  }

  /// The short lines of the release notes: the first few that fit one card.
  List<String> get highlights {
    final ReleaseNotes parsed = parsedNotes;
    final List<String> lines = <String>[...parsed.newItems, ...parsed.fixItems];
    if (lines.isEmpty) {
      for (final String raw in notes.split(RegExp(r'\r?\n'))) {
        final String line = raw
            .replaceFirst(RegExp(r'^\s*[-*•#]+\s*'), '')
            .replaceAll(RegExp(r'[*_`]'), '')
            .trim();
        if (line.isEmpty || line.length > 120) continue;
        if (_isTechnicalNoteLine(line)) continue;
        if (lines.contains(line)) continue;
        lines.add(line);
        if (lines.length == 4) break;
      }
    }
    return lines.length > 6 ? lines.sublist(0, 6) : lines;
  }

  /// The APK published for this device, if the release has one.
  AppAsset? apkAsset() {
    final String? url = AppUpdateService.apkUrl(this);
    if (url == null) return null;
    for (final AppAsset asset in assets) {
      if (asset.url == url) return asset;
    }
    return null;
  }

  /// The SHA-256 of [asset] from its GitHub digest, or from the notes table
  /// the release job writes (`SHA-256 <file>: <hash>` or `hash  <file>`).
  String? sha256For(AppAsset asset) {
    final String digest = asset.digest.trim().toLowerCase();
    if (digest.startsWith('sha256:') && digest.length >= 71) {
      return digest.substring(7);
    }
    if (RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) return digest;
    final String escaped = RegExp.escape(asset.name);
    final RegExp tagged = RegExp(
      'sha-?256[^\\n]*$escaped[^0-9a-fA-F]*([0-9a-fA-F]{64})',
      caseSensitive: false,
    );
    final RegExpMatch? taggedMatch = tagged.firstMatch(notes);
    if (taggedMatch != null) return taggedMatch.group(1)!.toLowerCase();
    final RegExp plain = RegExp(
      '([0-9a-fA-F]{64})\\s+\\*?$escaped',
    );
    final RegExpMatch? plainMatch = plain.firstMatch(notes);
    if (plainMatch != null) return plainMatch.group(1)!.toLowerCase();
    return null;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'version': version,
    'notes': notes,
    'pageUrl': pageUrl,
    'publishedAt': publishedAt?.toIso8601String(),
    'assets': <Object?>[for (final AppAsset asset in assets) asset.toJson()],
  };

  static AppRelease? fromCacheJson(Map<String, Object?> json) {
    final String version = json['version']?.toString() ?? '';
    if (version.isEmpty) return null;
    final Object? rawAssets = json['assets'];
    return AppRelease(
      version: version,
      notes: json['notes']?.toString() ?? '',
      pageUrl: json['pageUrl']?.toString() ?? '',
      publishedAt: DateTime.tryParse(json['publishedAt']?.toString() ?? ''),
      assets: <AppAsset>[
        if (rawAssets is List)
          for (final Object? item in rawAssets)
            if (item is Map)
              AppAsset.fromJson(<String, Object?>{
                for (final MapEntry<Object?, Object?> entry in item.entries)
                  entry.key.toString(): entry.value,
              }),
      ],
    );
  }

  static AppRelease? fromJson(Map<String, dynamic> json) {
    final String tag = json['tag_name']?.toString() ?? '';
    final String version = tag.startsWith('v') ? tag.substring(1) : tag;
    if (version.isEmpty) return null;
    final List<Object?> rawAssets =
        json['assets'] as List<Object?>? ?? const <Object?>[];
    return AppRelease(
      version: version,
      notes: json['body']?.toString() ?? '',
      pageUrl: json['html_url']?.toString() ?? '',
      publishedAt:
          DateTime.tryParse(
            json['published_at']?.toString() ??
                json['created_at']?.toString() ??
                '',
          ) ??
          DateTime.tryParse(json['published_at']?.toString() ?? ''),
      assets: <AppAsset>[
        for (final Object? asset in rawAssets)
          if (asset is Map)
            AppAsset(
              name: asset['name']?.toString() ?? '',
              url: asset['browser_download_url']?.toString() ?? '',
              size: (asset['size'] as num?)?.toInt() ?? 0,
              digest: asset['digest']?.toString() ?? '',
            ),
      ],
    );
  }
}

/// Reads the releases of Anilord from GitHub and chooses the APK that fits
/// the device.
class AppUpdateService {
  AppUpdateService._();

  static final AppUpdateService instance = AppUpdateService._();

  /// The repository that publishes the releases.
  static const String owner = 'oom-ar';
  static const String repository = 'Anilord';

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.github.com',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: const <String, String>{'Accept': 'application/vnd.github+json'},
    ),
  );

  Future<AppRelease?> latestRelease() =>
      _get('/repos/$owner/$repository/releases/latest');

  /// The most recent releases, newest first, for «ما الجديد» and the history.
  Future<List<AppRelease>> releases({int limit = 20}) async {
    try {
      final Response<Object?> response = await _dio.get<Object?>(
        '/repos/$owner/$repository/releases',
        queryParameters: <String, Object?>{'per_page': limit},
      );
      final Object? data = response.data;
      if (data is! List) return const <AppRelease>[];
      final List<AppRelease> result = <AppRelease>[];
      for (final Object? item in data) {
        if (item is! Map) continue;
        final AppRelease? release = AppRelease.fromJson(
          item.cast<String, dynamic>(),
        );
        if (release != null) result.add(release);
      }
      result.sort(
        (AppRelease a, AppRelease b) =>
            compareAppVersions(b.version, a.version),
      );
      return result;
    } on Object {
      return const <AppRelease>[];
    }
  }

  Future<AppRelease?> releaseForVersion(String version) async {
    final String clean = version.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final AppRelease? exact = await _get(
      '/repos/$owner/$repository/releases/tags/v$clean',
    );
    if (exact != null) return exact;
    // A release may be tagged `v0.6` while the build says `0.6.0`.
    final List<int> parts = versionParts(clean);
    if (parts.length >= 2) {
      final String short = '${parts[0]}.${parts[1]}';
      if (short != clean) {
        return _get('/repos/$owner/$repository/releases/tags/v$short');
      }
    }
    return null;
  }

  Future<AppRelease?> _get(String path) async {
    try {
      final Response<Object?> response = await _dio.get<Object?>(
        path,
        options: Options(
          followRedirects: true,
          validateStatus: (int? status) => status != null && status < 500,
        ),
      );
      final Object? data = response.data;
      if (data is! Map) return null;
      return AppRelease.fromJson(data.cast<String, dynamic>());
    } on Object {
      return null;
    }
  }

  /// Whether [candidate] is a later version than [current].
  static bool isNewer(String candidate, String current) =>
      isNewerVersion(candidate, current);

  /// The APK built for this device's ABI, falling back to the universal one.
  static String? apkUrl(AppRelease release) {
    if (release.assets.isEmpty) return null;

    String marker;
    try {
      marker = switch (Abi.current()) {
        Abi.androidArm64 => 'arm64-v8a',
        Abi.androidArm => 'armeabi-v7a',
        _ => 'universal',
      };
    } on Object {
      marker = 'universal';
    }

    String? universal;
    String? firstApk;
    for (final AppAsset asset in release.assets) {
      final String name = asset.name.toLowerCase();
      if (!name.endsWith('.apk') || asset.url.isEmpty) continue;
      firstApk ??= asset.url;
      if (name.contains(marker)) return asset.url;
      if (name.contains('universal')) universal ??= asset.url;
    }
    return universal ?? firstApk;
  }

  /// Parses the cached release list, keeping only valid rows.
  static List<AppRelease> parseCachedReleases(String? raw) {
    if (raw == null || raw.isEmpty) return const <AppRelease>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return const <AppRelease>[];
      return <AppRelease>[
        for (final Object? item in decoded)
          if (item is Map)
            ?AppRelease.fromCacheJson(<String, Object?>{
              for (final MapEntry<Object?, Object?> entry in item.entries)
                entry.key.toString(): entry.value,
            }),
      ];
    } on Object {
      return const <AppRelease>[];
    }
  }

  static String encodeReleases(List<AppRelease> releases) => jsonEncode(
    <Object?>[for (final AppRelease release in releases) release.toJson()],
  );
}


/// True for a release-notes line that shows a checksum, a hash table or any
/// other technical detail that must stay out of the user-facing text.
bool _isTechnicalNoteLine(String line) {
  if (line.isEmpty) return false;
  if (RegExp(r'sha-?256', caseSensitive: false).hasMatch(line)) return true;
  if (RegExp(r'\b[0-9a-fA-F]{64}\b').hasMatch(line)) return true;
  if (line.startsWith('|')) return true;
  if (RegExp(r'^(checksum|md5|digest|hash)\b', caseSensitive: false)
      .hasMatch(line)) {
    return true;
  }
  return false;
}
