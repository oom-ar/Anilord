import 'dart:convert';

import 'package:flutter/foundation.dart';

/// How often a pending update reminds the user again.
const Duration kUpdateReminderInterval = Duration(hours: 3);

/// How long the «جديد» badge stays next to the features of a new version.
const Duration kNewBadgeDuration = Duration(hours: 12);

/// The interval of the periodic update check in the background.
const Duration kUpdateCheckInterval = Duration(hours: 3);

/// What one manual or automatic check concluded.
enum UpdateCheckOutcome { updateAvailable, upToDate, failed }

/// The numeric parts of a version string, ignoring a leading `v` and the
/// `+build` suffix. `0.6` and `0.6.0` compare equal.
List<int> versionParts(String version) {
  final String cleaned = version
      .trim()
      .replaceFirst(RegExp(r'^[vV]'), '')
      .split('+')
      .first;
  if (cleaned.isEmpty) return const <int>[0];
  return <int>[
    for (final String part in cleaned.split('.'))
      int.tryParse(RegExp(r'^\d+').stringMatch(part) ?? '') ?? 0,
  ];
}

/// Compares two versions numerically. Negative means [a] is older than [b].
int compareAppVersions(String a, String b) {
  final List<int> left = versionParts(a);
  final List<int> right = versionParts(b);
  final int length = left.length > right.length ? left.length : right.length;
  for (int index = 0; index < length; index++) {
    final int l = index < left.length ? left[index] : 0;
    final int r = index < right.length ? right[index] : 0;
    if (l != r) return l.compareTo(r);
  }
  return 0;
}

/// Whether [candidate] is strictly newer than [current].
bool isNewerVersion(String candidate, String current) =>
    compareAppVersions(candidate, current) > 0;

/// A readable version without its `v` prefix. A two-part version such as
/// `0.6` is shown as `0.6.0`, matching the installed build.
String displayVersion(String version) {
  final String cleaned = version.trim().replaceFirst(RegExp(r'^[vV]'), '');
  final List<int> parts = versionParts(cleaned);
  if (parts.length >= 3) return cleaned.split('+').first;
  return <int>[...parts, 0, 0].sublist(0, 3).join('.');
}

/// The outcome of a check when the network answered or failed.
UpdateCheckOutcome evaluateUpdateCheck({
  required bool failed,
  required String currentVersion,
  String? latestVersion,
}) {
  if (failed) return UpdateCheckOutcome.failed;
  if (latestVersion == null || latestVersion.trim().isEmpty) {
    return UpdateCheckOutcome.failed;
  }
  return isNewerVersion(latestVersion, currentVersion)
      ? UpdateCheckOutcome.updateAvailable
      : UpdateCheckOutcome.upToDate;
}

/// The release notes split into the two sections the update card shows.
@immutable
class ReleaseNotes {
  const ReleaseNotes({
    this.newItems = const <String>[],
    this.fixItems = const <String>[],
  });

  final List<String> newItems;
  final List<String> fixItems;

  bool get isEmpty => newItems.isEmpty && fixItems.isEmpty;
}

enum _NotesSection { none, news, fixes }

String _stripMarkup(String line) => line
    .replaceFirst(RegExp(r'^\s*[-*•#]+\s*'), '')
    .replaceAll(RegExp(r'[*_`]'), '')
    .trim();

bool _isNewsHeading(String line) {
  final String lower = line.toLowerCase();
  return lower.contains('جديد') ||
      lower.contains('تحسين') ||
      lower.contains('ميزات') ||
      lower.contains("what's new") ||
      lower.contains('whats new') ||
      lower.contains('new in') ||
      lower.contains('features') ||
      lower.contains('improvement') ||
      lower.contains('enhancement') ||
      RegExp(r'^#*\s*new\b').hasMatch(lower);
}

bool _isFixHeading(String line) {
  final String lower = line.toLowerCase();
  return lower.contains('إصلاح') ||
      lower.contains('fix') ||
      lower.contains('bug');
}

String _normalizeHeading(String heading) => heading
    .replaceAll('#', '')
    .replaceAll('*', '')
    .replaceAll('_', '')
    .replaceAll(RegExp(r'[:：]\s*$'), '')
    .trim()
    .toLowerCase();

/// True for a release-notes line that shows a checksum, a hash table or any
/// other technical detail that must stay out of the user-facing text.
bool _isTechnicalNoteLine(String line) {
  if (RegExp(r'sha-?256', caseSensitive: false).hasMatch(line)) return true;
  if (RegExp(r'\b[0-9a-fA-F]{64}\b').hasMatch(line)) return true;
  if (line.startsWith('|')) return true;
  if (RegExp(r'^(checksum|md5|digest|hash)\b', caseSensitive: false)
      .hasMatch(line)) {
    return true;
  }
  return false;
}

/// Splits release notes into «جديد» and «إصلاحات».
///
/// Lines before any heading go to the section of the first heading, or to
/// «جديد» when the body has no headings at all.
ReleaseNotes parseReleaseNotes(String body) {
  final List<String> news = <String>[];
  final List<String> fixes = <String>[];
  final List<String> leading = <String>[];
  _NotesSection section = _NotesSection.none;
  _NotesSection firstHeading = _NotesSection.none;

  for (final String raw in body.split(RegExp(r'\r?\n'))) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    final bool heading = trimmed.startsWith('#') || trimmed.endsWith(':');
    if (heading) {
      final String normalized = _normalizeHeading(trimmed);
      final bool newsHeading = _isNewsHeading(normalized);
      final bool fixesHeading = _isFixHeading(normalized);
      // "Bug fixes and improvements" style headings can contain both words;
      // "fix" wins because a bug-fix list is the narrower section.
      if (fixesHeading && !newsHeading) {
        section = _NotesSection.fixes;
        firstHeading = firstHeading == _NotesSection.none
            ? _NotesSection.fixes
            : firstHeading;
        continue;
      }
      if (newsHeading) {
        section = _NotesSection.news;
        firstHeading = firstHeading == _NotesSection.none
            ? _NotesSection.news
            : firstHeading;
        continue;
      }
      if (trimmed.startsWith('#')) continue;
    }
    final String line = _stripMarkup(trimmed);
    if (line.isEmpty || line.length > 160) continue;
    if (_isTechnicalNoteLine(line)) continue;
    if (section == _NotesSection.news) {
      if (!news.contains(line)) news.add(line);
    } else if (section == _NotesSection.fixes) {
      if (!fixes.contains(line)) fixes.add(line);
    } else if (!leading.contains(line)) {
      leading.add(line);
    }
  }

  if (leading.isNotEmpty) {
    if (firstHeading == _NotesSection.fixes) {
      fixes.insertAll(0, leading);
    } else {
      news.insertAll(0, leading);
    }
  }
  return ReleaseNotes(newItems: news, fixItems: fixes);
}

/// The green dot on the settings tab.
///
/// It shows when the newest known release is newer than the installed build
/// and the user has not opened settings since that release became known.
/// Opening settings records [dismissedVersion]; a later release has a
/// different version, so the dot returns.
bool shouldShowUpdateDot({
  required String currentVersion,
  required String? latestVersion,
  required String? dismissedVersion,
}) {
  if (latestVersion == null || latestVersion.trim().isEmpty) return false;
  if (!isNewerVersion(latestVersion, currentVersion)) return false;
  return dismissedVersion == null ||
      compareAppVersions(dismissedVersion, latestVersion) != 0;
}

/// Whether the update row in settings stays highlighted.
///
/// It stays until the installed build catches up with the newest known
/// release, regardless of whether the sheet was dismissed.
bool shouldHighlightUpdateRow({
  required String currentVersion,
  required String? latestVersion,
}) =>
    latestVersion != null && isNewerVersion(latestVersion, currentVersion);

/// The moment the «جديد» badge starts, set on the first open after an update.
///
/// Returns [previous] when the version did not change. A first install has no
/// stored version, so it returns null and no badge is shown.
DateTime? firstOpenAfterUpdate({
  required String? lastRunVersion,
  required String currentVersion,
  required DateTime now,
  required DateTime? previous,
}) {
  if (lastRunVersion == null) return null;
  if (compareAppVersions(lastRunVersion, currentVersion) == 0) {
    return previous;
  }
  if (!isNewerVersion(currentVersion, lastRunVersion)) return previous;
  return now;
}

/// Whether the «جديد» badge is still inside its twelve-hour window.
bool isNewBadgeVisible({
  required DateTime? startedAt,
  required DateTime now,
  Duration duration = kNewBadgeDuration,
}) {
  if (startedAt == null) return false;
  final Duration elapsed = now.difference(startedAt);
  return !elapsed.isNegative && elapsed < duration;
}

/// Whether the update reminder is due: the first one is immediate, later ones
/// wait [interval]. Repeating keeps the same notification id, so it replaces
/// the old card instead of stacking.
bool isUpdateReminderDue({
  required DateTime? lastNotifiedAt,
  required DateTime now,
  Duration interval = kUpdateReminderInterval,
}) {
  if (lastNotifiedAt == null) return true;
  return now.difference(lastNotifiedAt) >= interval;
}

/// The result of checking a downloaded APK before handing it to the installer.
@immutable
class ApkVerificationResult {
  const ApkVerificationResult.ok()
    : ok = true,
      reason = ApkVerificationFailure.none;

  const ApkVerificationResult.failed(this.reason) : ok = false;

  final bool ok;
  final ApkVerificationFailure reason;
}

enum ApkVerificationFailure { none, size, sha256, signature }

/// Checks the downloaded file against the size and SHA-256 the release
/// published. A missing expected size or hash is not a failure; the
/// signature check is separate because it needs the platform.
ApkVerificationResult verifyApkBytes({
  required int actualSize,
  required int expectedSize,
  required String? expectedSha256,
  required String? actualSha256,
}) {
  if (expectedSize > 0 && actualSize != expectedSize) {
    return const ApkVerificationResult.failed(ApkVerificationFailure.size);
  }
  final String? expected = expectedSha256
      ?.trim()
      .toLowerCase()
      .replaceFirst(RegExp(r'^sha256:'), '');
  if (expected != null &&
      expected.isNotEmpty &&
      (actualSha256 == null || actualSha256.toLowerCase() != expected)) {
    return const ApkVerificationResult.failed(ApkVerificationFailure.sha256);
  }
  return const ApkVerificationResult.ok();
}

/// The stage of the update download.
enum UpdateDownloadPhase {
  idle,
  downloading,
  paused,
  verifying,
  readyToInstall,
  failed,
}

/// The persisted state of the update download. It is stored on every change
/// so closing the sheet or the app resumes exactly where it stopped.
@immutable
class UpdateDownloadState {
  const UpdateDownloadState({
    this.phase = UpdateDownloadPhase.idle,
    this.version = '',
    this.url = '',
    this.fileName = 'anilord-update.apk',
    this.filePath = '',
    this.expectedSize = 0,
    this.expectedSha256 = '',
    this.received = 0,
    this.total = 0,
    this.error = 'connection',
  });

  final UpdateDownloadPhase phase;
  final String version;
  final String url;
  final String fileName;
  final String filePath;
  final int expectedSize;
  final String expectedSha256;
  final int received;
  final int total;

  /// A short code: `connection`, `size`, `sha256`, `signature`.
  final String error;

  bool get isActive =>
      phase == UpdateDownloadPhase.downloading ||
      phase == UpdateDownloadPhase.paused ||
      phase == UpdateDownloadPhase.verifying;

  bool get isReady => phase == UpdateDownloadPhase.readyToInstall;

  bool get isFailed => phase == UpdateDownloadPhase.failed;

  bool get isDownloading => phase == UpdateDownloadPhase.downloading;

  double? get progress {
    if (phase == UpdateDownloadPhase.readyToInstall) return 1;
    final int known = total > 0 ? total : expectedSize;
    if (known <= 0) return null;
    return (received / known).clamp(0.0, 1.0);
  }

  int? get percent {
    final double? value = progress;
    return value == null ? null : (value * 100).round();
  }

  UpdateDownloadState copyWith({
    UpdateDownloadPhase? phase,
    String? version,
    String? url,
    String? fileName,
    String? filePath,
    int? expectedSize,
    String? expectedSha256,
    int? received,
    int? total,
    String? error,
  }) {
    return UpdateDownloadState(
      phase: phase ?? this.phase,
      version: version ?? this.version,
      url: url ?? this.url,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      expectedSize: expectedSize ?? this.expectedSize,
      expectedSha256: expectedSha256 ?? this.expectedSha256,
      received: received ?? this.received,
      total: total ?? this.total,
      error: error ?? this.error,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'phase': phase.name,
    'version': version,
    'url': url,
    'fileName': fileName,
    'filePath': filePath,
    'expectedSize': expectedSize,
    'expectedSha256': expectedSha256,
    'received': received,
    'total': total,
    'error': error,
  };

  static UpdateDownloadState fromJson(Map<String, Object?> json) {
    UpdateDownloadPhase phase = UpdateDownloadPhase.idle;
    for (final UpdateDownloadPhase value in UpdateDownloadPhase.values) {
      if (value.name == json['phase']) phase = value;
    }
    return UpdateDownloadState(
      phase: phase,
      version: json['version']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      fileName: json['fileName']?.toString() ?? 'anilord-update.apk',
      filePath: json['filePath']?.toString() ?? '',
      expectedSize: (json['expectedSize'] as num?)?.toInt() ?? 0,
      expectedSha256: json['expectedSha256']?.toString() ?? '',
      received: (json['received'] as num?)?.toInt() ?? 0,
      total: (json['total'] as num?)?.toInt() ?? 0,
      error: json['error']?.toString() ?? 'connection',
    );
  }

  static UpdateDownloadState parse(String? raw) {
    if (raw == null || raw.isEmpty) return const UpdateDownloadState();
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map) {
        return UpdateDownloadState.fromJson(<String, Object?>{
          for (final MapEntry<Object?, Object?> entry in decoded.entries)
            entry.key.toString(): entry.value,
        });
      }
    } on Object {
      // A broken record restarts cleanly.
    }
    return const UpdateDownloadState();
  }

  /// Whether a download should pick itself up again on app start.
  bool get shouldResumeOnStart =>
      phase == UpdateDownloadPhase.downloading ||
      phase == UpdateDownloadPhase.paused ||
      phase == UpdateDownloadPhase.verifying;

  /// Whether a failed or cancelled download can continue from its partial
  /// file instead of starting over.
  bool get canResume =>
      phase == UpdateDownloadPhase.paused || phase == UpdateDownloadPhase.failed;
}

/// The preferences of the update system that are not notification choices.
@immutable
class UpdatePreferences {
  const UpdatePreferences({this.autoUpdate = false, this.wifiOnly = true});

  final bool autoUpdate;

  /// Automatic updates wait for Wi-Fi by default.
  final bool wifiOnly;

  UpdatePreferences copyWith({bool? autoUpdate, bool? wifiOnly}) =>
      UpdatePreferences(
        autoUpdate: autoUpdate ?? this.autoUpdate,
        wifiOnly: wifiOnly ?? this.wifiOnly,
      );

  Map<String, Object?> toJson() => <String, Object?>{
    'autoUpdate': autoUpdate,
    'wifiOnly': wifiOnly,
  };

  static UpdatePreferences fromJson(Map<String, Object?> json) =>
      UpdatePreferences(
        autoUpdate: json['autoUpdate'] == true,
        wifiOnly: json['wifiOnly'] is bool ? json['wifiOnly'] as bool : true,
      );
}
