import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/diagnostics/diagnostics_log.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/sources/anime_repository.dart';
import 'package:anilord/core/sources/failures/anime_failure.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/sources/models/video_stream.dart';
import 'package:anilord/core/sources/stream_resolver.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/features/downloads/data/download_background.dart';
import 'package:anilord/features/downloads/data/download_notifications.dart';
import 'package:anilord/features/downloads/data/download_store.dart';
import 'package:anilord/features/downloads/data/hls_playlist.dart';
import 'package:anilord/features/downloads/data/media_library.dart';
import 'package:anilord/features/downloads/domain/download_item.dart';
import 'package:anilord/features/downloads/domain/download_preferences.dart';
import 'package:anilord/features/downloads/domain/download_rules.dart';
import 'package:anilord/features/notifications/data/notification_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:disk_space_plus/disk_space_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What happened when a download was requested.
enum DownloadStart { started, exists, insufficientSpace, failed }

typedef DownloadResolver = Future<List<ResolvedServer>> Function(
  EpisodeRef ref, {
  bool refresh,
});

/// The downloader the interface talks to.
abstract class DownloadService {
  List<DownloadItem> get items;

  Stream<List<DownloadItem>> watch();

  /// Reloads persisted work and resumes whatever was interrupted.
  Future<void> restore();

  Future<DownloadStart> start({
    required AnimeSummary anime,
    required Episode episode,
    DownloadQuality? quality,
    String? fileName,
    String? qualityLabel,
    int? chosenHeight,
    String? entryTag,
    bool allowMobileData = false,
  });

  Future<void> startMany({
    required AnimeSummary anime,
    required List<Episode> episodes,
    DownloadQuality? quality,
    Map<String, String>? fileNames,
  });

  Future<void> pause(String id);

  Future<void> resume(String id);

  Future<void> cancel(String id);

  Future<void> delete(String id);

  Future<void> deleteGroup(AnimeRef anime);

  Future<void> deleteEverything();

  Future<void> pauseAll();

  Future<void> resumeAll();

  /// Deletes the download of a watched episode when the user asked for it.
  Future<void> onEpisodeWatched(EpisodeRef episode);

  DownloadItem? completedFor(EpisodeRef episode);

  Future<int> usedBytes();

  void applyPreferences(DownloadPreferences preferences);

  /// Called once by the providers to mirror connectivity into the engine.
  Future<void> begin();

  /// Queues new episodes of «مكتبتي» titles that the background check saved
  /// for smart download.
  Future<void> checkSmartQueue();

  void dispose();
}

class _Cancelled implements Exception {}

class _Unsupported implements Exception {}

class _LinkExpired implements Exception {}

class _Forbidden implements Exception {}

class _RangeForbidden implements Exception {}

class _RangeUnsupported implements Exception {}

class _Aborted implements Exception {}

class _Incomplete implements Exception {}

class _TransferAbort {
  bool stopped = false;
}

/// Links resolved shortly before the previous task ends. They are kept for a
/// very short time so a task that starts late never reuses an expired link.
class _PrefetchedLinks {
  const _PrefetchedLinks(this.servers, this.at);

  final List<ResolvedServer> servers;
  final DateTime at;
}

/// The preference key that makes the integrity check run exactly once after
/// the update that introduced it.
const String downloadIntegrityCheckKey = 'downloads.integrity.v1';

/// Checks one completed file without decoding it: it must exist, be non-empty,
/// match the stored total when one was recorded, and carry a valid container
/// signature (an `ftyp` box for MP4, a sync byte for raw MPEG-TS).
Future<bool> verifyCompletedDownload(DownloadItem item) async {
  final String? path = item.localPath;
  if (path == null || path.isEmpty) return false;
  try {
    final File file = File(path);
    if (!await file.exists()) return false;
    final int size = await file.length();
    if (size <= 0) return false;
    final String lower = path.toLowerCase();
    if (lower.endsWith('.m3u8')) {
      return item.totalBytes <= 0 || size <= item.totalBytes;
    }
    if (item.totalBytes > 0 && size != item.totalBytes) return false;
    if (lower.endsWith('.mp4')) return await _hasMp4Header(file);
    if (lower.endsWith('.ts')) {
      final List<int> head = await file.openRead(0, 1).first;
      return head.isNotEmpty && head.first == 0x47;
    }
    return true;
  } on Object {
    return false;
  }
}

Future<bool> _hasMp4Header(File file) async {
  try {
    final int size = await file.length();
    if (size < 8) return false;
    final List<int> head = await file
        .openRead(0, math.min(64, size))
        .fold<List<int>>(<int>[], (List<int> all, List<int> part) {
          all.addAll(part);
          return all;
        });
    if (head.length < 8) return false;
    // Every MP4 begins with a box whose type is `ftyp` (offset 4..8).
    if (head[4] == 0x66 &&
        head[5] == 0x74 &&
        head[6] == 0x79 &&
        head[7] == 0x70) {
      return true;
    }
    // Some fragmented MP4 files put a small free/skip box first; accept an
    // `ftyp` box anywhere in the first 64 bytes.
    final String text = String.fromCharCodes(head);
    return text.contains('ftyp');
  } on Object {
    return false;
  }
}

/// Downloads MP4 files and HLS episodes through the same verified streams the
/// player uses: it walks the resolved servers, honours the quality preference,
/// enforces the speed cap, splits MP4 transfers over several connections when
/// the host allows ranges, resumes every range independently, writes HLS
/// segments atomically and merges HLS segments into one playable file that is
/// published to the device library.
class HttpDownloadService implements DownloadService {
  HttpDownloadService({
    required DownloadStore store,
    required AnimeRepository Function() repository,
    required DownloadPreferences Function() preferences,
    required AppLocalizations Function() localize,
    DownloadNotifications notifications = const DownloadNotifications(),
    MediaLibrary mediaLibrary = const MediaLibrary(),
    DownloadBackground? background,
    DownloadResolver? resolveOverride,
    Dio? dio,
    Duration Function(int attempt)? refreshDelay,
  }) : _store = store, // ignore: prefer_initializing_formals
       _repository = repository, // ignore: prefer_initializing_formals
       _readPreferences = preferences,
       _localize = localize, // ignore: prefer_initializing_formals
       _notifications = notifications, // ignore: prefer_initializing_formals
       _mediaLibrary = mediaLibrary, // ignore: prefer_initializing_formals
       _background = background ?? DownloadBackground(),
       // ignore: prefer_initializing_formals
       _resolveOverride = resolveOverride,
       _refreshDelay = refreshDelay ?? retryDelay,
       _dio = dio ?? _defaultDio();

  static Dio _defaultDio() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(minutes: 5),
      followRedirects: true,
      maxRedirects: 5,
    ),
  );

  final DownloadStore _store;

  /// Read on every resolve, so a refreshed source list is picked up without
  /// recreating the downloader and killing its running transfers.
  final AnimeRepository Function() _repository;
  final DownloadPreferences Function() _readPreferences;
  final AppLocalizations Function() _localize;
  final DownloadNotifications _notifications;
  final MediaLibrary _mediaLibrary;
  final DownloadBackground _background;
  final DownloadResolver? _resolveOverride;
  final Duration Function(int attempt) _refreshDelay;
  final Dio _dio;

  static const int _storageReserveBytes = 120 * 1024 * 1024;
  static const int _segmentWorkers = 6;
  static const int _mp4Workers = 4;
  static const int _parallelThreshold = 4 * 1024 * 1024;
  static const int _maxAttempts = 3;
  static const Duration _progressInterval = Duration(milliseconds: 400);

  /// The shade is redrawn far less often than the page: every update replaces
  /// a notification, and doing that on each tick makes the bar stutter.
  static const Duration _notifyInterval = Duration(milliseconds: 1200);
  static const Duration _persistInterval = Duration(seconds: 3);

  final Map<String, CancelToken> _tokens = <String, CancelToken>{};
  final Set<String> _networkPaused = <String>{};
  StreamSubscription<List<ConnectivityResult>>? _connectivity;
  DateTime _lastPersist = DateTime.fromMillisecondsSinceEpoch(0);
  final Map<String, DateTime> _lastProgress = <String, DateTime>{};
  final Map<String, DateTime> _lastNotify = <String, DateTime>{};
  bool _wifi = true;
  bool _online = true;
  bool _disposed = false;
  bool _pumping = false;
  final Set<String> _mobileAllowedOnce = <String>{};
  final Map<String, _PrefetchedLinks> _prefetchedLinks =
      <String, _PrefetchedLinks>{};
  final Set<String> _prefetching = <String>{};

  /// A prefetched link is used only when it is this young; anything older is
  /// resolved again instead of risking an expired URL.
  static const Duration _prefetchTtl = Duration(seconds: 45);

  @override
  List<DownloadItem> get items => _store.items;

  @override
  Stream<List<DownloadItem>> watch() => _store.watch();

  DownloadPreferences get _prefs => _readPreferences();

  @override
  Future<void> begin() async {
    await restore();
    try {
      final Connectivity connectivity = Connectivity();
      final List<ConnectivityResult> results = await connectivity
          .checkConnectivity();
      _applyConnectivityState(results);
      _connectivity = connectivity.onConnectivityChanged.listen(
        _applyConnectivityState,
      );
    } on Object {
      // Connectivity is an optimization; a failed probe assumes online.
    }
    unawaited(_pump());
    unawaited(checkSmartQueue());
  }

  /// Reads the smart-download requests the background check left behind for
  /// new episodes of titles in «مكتبتي», then queues them like manual ones.
  @override
  Future<void> checkSmartQueue() async {
    if (_disposed) return;
    List<Map<String, Object?>> entries;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(StorageKeys.downloadSmartQueue);
      if (raw == null || raw.isEmpty) return;
      await prefs.remove(StorageKeys.downloadSmartQueue);
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return;
      entries = <Map<String, Object?>>[
        for (final Object? entry in decoded)
          if (entry is Map) entry.cast<String, Object?>(),
      ];
    } on Object {
      return;
    }
    if (!_prefs.smartDownload) return;
    for (final Map<String, Object?> entry in entries) {
      final EpisodeRef? episodeRef = EpisodeRef.parse(
        entry['episodeId']?.toString(),
      );
      if (episodeRef == null) continue;
      final bool movie = entry['isMovie'] == true;
      final AnimeSummary anime = AnimeSummary(
        ref: episodeRef.anime,
        title: entry['title']?.toString() ?? '',
        coverUrl: entry['coverUrl']?.toString() ?? '',
        bannerUrl: null,
        type: movie ? AnimeType.movie : AnimeType.tv,
      );
      final Episode episode = Episode(
        ref: episodeRef,
        number: (entry['episodeNumber'] as num?)?.toInt() ?? 0,
      );
      await start(anime: anime, episode: episode);
    }
  }

  void _applyConnectivityState(List<ConnectivityResult> results) {
    final bool online =
        results.isNotEmpty &&
        results.any((ConnectivityResult r) => r != ConnectivityResult.none);
    final bool wifi = _isWifiConnection(results);
    if (_online == online && _wifi == wifi) return;
    _online = online;
    _wifi = wifi;
    _onNetworkChanged();
  }

  /// Test seam: drives the same network transition path as the platform
  /// connectivity stream without needing a device.
  @visibleForTesting
  void debugSetNetwork({required bool online, bool wifi = true}) {
    if (_online == online && _wifi == wifi) return;
    _online = online;
    _wifi = wifi;
    _onNetworkChanged();
  }

  static bool _isWifiConnection(List<ConnectivityResult> results) =>
      results.contains(ConnectivityResult.wifi) ||
      results.contains(ConnectivityResult.ethernet);

  @override
  Future<void> restore() async {
    final List<DownloadItem> resumed = <DownloadItem>[];
    final bool autoResume = _prefs.autoResume;
    bool integrityChecked = true;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      integrityChecked = prefs.getBool(downloadIntegrityCheckKey) ?? false;
    } on Object {
      integrityChecked = true;
    }
    bool sawCompleted = false;
    for (final DownloadItem item in _store.items) {
      final bool interrupted =
          item.status == DownloadStatus.downloading ||
          item.status == DownloadStatus.preparing;
      if (interrupted) {
        resumed.add(
          item.copyWith(
            status: autoResume ? DownloadStatus.queued : DownloadStatus.paused,
            speed: 0,
            payloadComplete: false,
          ),
        );
        continue;
      }
      if (item.status == DownloadStatus.completed) {
        sawCompleted = true;
        // A file deleted outside the app is reported instead of looking
        // playable and failing at the first frame.
        final bool missing = await _missingFile(item);
        if (missing) {
          resumed.add(
            item.copyWith(
              status: DownloadStatus.failed,
              speed: 0,
              failure: _localize().downloadRemoved,
              failureReason: DownloadFailureReason.removed,
              payloadComplete: false,
            ),
          );
          continue;
        }
        if (!integrityChecked && !await verifyCompletedDownload(item)) {
          // One-time audit of files that may have been completed by an older
          // engine. The file is never deleted; the user sees «الملف تالف» and
          // can download it again.
          resumed.add(
            item.copyWith(
              status: DownloadStatus.failed,
              speed: 0,
              failure: _localize().downloadCorrupt,
              failureReason: DownloadFailureReason.corrupt,
              payloadComplete: false,
            ),
          );
          continue;
        }
      }
      resumed.add(item);
    }
    if (resumed.isNotEmpty) _store.commit(resumed);
    if (!integrityChecked) {
      try {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setBool(downloadIntegrityCheckKey, true);
      } on Object {
        // The check will simply run again next launch.
      }
      if (sawCompleted) {
        DiagnosticsLog.instance.event('download', 'integrity check done');
      }
    }
    DiagnosticsLog.instance.event('download', 'restore=${resumed.length}');
    _syncBackground();
    scheduleMicrotask(_pump);
  }

  Future<bool> _missingFile(DownloadItem item) async {
    final String? path = item.localPath;
    if (path == null || path.isEmpty) return true;
    try {
      return !await File(path).exists();
    } on Object {
      return true;
    }
  }

  void _onNetworkChanged() {
    if (_disposed) return;
    final bool allowed = _online && (!_prefs.wifiOnly || _wifi);
    if (!allowed) {
      for (final DownloadItem item in <DownloadItem>[...items]) {
        if (item.status == DownloadStatus.downloading ||
            item.status == DownloadStatus.preparing ||
            item.status == DownloadStatus.queued ||
            item.status == DownloadStatus.waitingForWifi) {
          if (item.status != DownloadStatus.waitingForWifi) {
            _networkPaused.add(item.id);
          }
          _cancelToken(item.id);
          if (item.status != DownloadStatus.waitingForWifi) {
            _transition(
              item.id,
              DownloadStatus.waitingForWifi,
              speed: 0,
              forcePersist: true,
            );
          }
        }
      }
      _syncBackground();
      if (_online && !_wifi) {
        _notifyFailed(_localize().downloadPausedOffWifi);
      }
      return;
    }
    // Back online: resume only what the network itself paused.
    final Set<String> ids = <String>{..._networkPaused};
    _networkPaused.clear();
    for (final String id in ids) {
      final DownloadItem? item = _find(id);
      if (item == null) continue;
      if (item.status == DownloadStatus.waitingForWifi ||
          item.status == DownloadStatus.paused) {
        unawaited(resume(id));
      }
    }
    for (final DownloadItem item in <DownloadItem>[...items]) {
      if (item.status == DownloadStatus.waitingForWifi) {
        unawaited(resume(item.id));
      }
    }
    unawaited(_pump());
  }

  // -------------------------------------------------------------- requests

  @override
  Future<DownloadStart> start({
    required AnimeSummary anime,
    required Episode episode,
    DownloadQuality? quality,
    String? fileName,
    String? qualityLabel,
    int? chosenHeight,
    String? entryTag,
    bool allowMobileData = false,
  }) async {
    final String id = downloadIdFor(episode.ref);
    final DownloadItem? existing = _find(id);
    if (existing != null &&
        existing.status != DownloadStatus.failed &&
        existing.status != DownloadStatus.paused &&
        existing.status != DownloadStatus.cancelled) {
      return DownloadStart.exists;
    }
    if (existing == null && !await _hasStorage()) {
      return DownloadStart.insufficientSpace;
    }
    if (allowMobileData) _mobileAllowedOnce.add(id);

    final DownloadQuality chosen = quality ?? _prefs.quality;
    final String? providedLabel = (qualityLabel ?? '').trim().isEmpty
        ? null
        : qualityLabel!.trim();
    final int resolvedHeight = chosenHeight != null && chosenHeight > 0
        ? chosenHeight
        : (providedLabel != null && VideoStream.rankOf(providedLabel) > 0
              ? VideoStream.rankOf(providedLabel)
              : chosen.height);
    final String resolvedQuality = providedLabel ?? chosen.resolution;
    final String? name = (fileName ?? '').trim().isEmpty
        ? null
        : fileName!.trim();
    DownloadItem item = existing != null
        ? existing.copyWith(
            quality: resolvedQuality,
            height: resolvedHeight,
            fileName: name,
            serverTag: entryTag,
            clearServerTag: entryTag == null,
          )
        : newDownloadItem(
            anime: anime,
            episode: episode,
            quality: resolvedQuality,
            height: resolvedHeight,
            fileName: name,
          ).copyWith(serverTag: entryTag);
    final bool reset =
        existing != null &&
        (existing.failureReason == DownloadFailureReason.corrupt ||
            existing.failureReason == DownloadFailureReason.removed ||
            existing.quality != resolvedQuality ||
            existing.height != resolvedHeight ||
            existing.fileName != name ||
            existing.serverTag != entryTag);
    if (reset) item = _resetTransferState(item);
    final DownloadItem queued = item.copyWith(
      status: DownloadStatus.queued,
      speed: 0,
      failure: null,
      clearFailure: true,
      payloadComplete: false,
    );
    await _store.put(queued);
    _syncBackground();
    DiagnosticsLog.instance.event(
      'download',
      'queued ${queued.id} h=${queued.height}',
    );
    if (_prefs.notifications) {
      // Android 13+ drops everything until the user has said yes, and the
      // dialog can only be shown from the app. Ask now, then put the running
      // task in the shade, so it is there from the first moment.
      unawaited(
        NotificationService.instance.requestPermission().then((
          bool allowed,
        ) async {
          if (!allowed) {
            DiagnosticsLog.instance.event(
              'download',
              'notifications denied, queued ${queued.id} silently',
            );
            return;
          }
          final AppLocalizations l10n = _localize();
          await _notifications.progress(
            downloadId: queued.id,
            title: queued.anime.title,
            body: <String>[
              _episodeLabel(queued),
              l10n.downloadPreparing,
              '0%',
            ].join(' • '),
            percent: 0,
            coverUrl: queued.anime.coverUrl,
            pauseLabel: l10n.downloadPause,
            cancelLabel: l10n.downloadCancel,
          );
        }),
      );
    }
    unawaited(_pump());
    return DownloadStart.started;
  }

  DownloadItem _resetTransferState(DownloadItem item) => item.copyWith(
    progress: 0,
    downloadedBytes: 0,
    totalBytes: 0,
    speed: 0,
    clearLocalPath: true,
    clearSharedUri: true,
    clearRanges: true,
    clearServerTag: true,
    clearEtag: true,
    clearSegments: true,
    clearSegmentCount: true,
    clearSegmentBytes: true,
    clearPlaylistSignature: true,
    payloadComplete: false,
  );

  @override
  Future<void> startMany({
    required AnimeSummary anime,
    required List<Episode> episodes,
    DownloadQuality? quality,
    Map<String, String>? fileNames,
  }) async {
    // One rejected episode must never drop the episodes after it from the
    // queue; the first failure is reported after the rest are queued.
    Object? firstError;
    StackTrace? firstStack;
    for (final Episode episode in episodes) {
      try {
        await start(
          anime: anime,
          episode: episode,
          quality: quality,
          fileName: fileNames?[episode.ref.opaque],
        );
      } on Object catch (error, stack) {
        firstError ??= error;
        firstStack ??= stack;
      }
    }
    if (firstError != null) {
      Error.throwWithStackTrace(firstError, firstStack!);
    }
  }

  Future<bool> _hasStorage() async {
    try {
      final double? free = await DiskSpacePlus().getFreeDiskSpace;
      if (free == null) return true;
      return free * 1024 * 1024 > _storageReserveBytes;
    } on Object {
      return true;
    }
  }

  @override
  Future<void> pause(String id) async {
    final DownloadItem? item = _find(id);
    if (item == null) return;
    _networkPaused.remove(id);
    _cancelToken(id);
    final DownloadItem paused = item.copyWith(
      status: DownloadStatus.paused,
      speed: 0,
    );
    await _store.put(paused);
    _syncBackground();
    // A free slot opens the moment a task is paused; do not wait for the
    // cancelled transfer to finish unwinding before the next one starts.
    unawaited(_pump());
    DiagnosticsLog.instance.event(
      'download',
      'paused ${paused.id} at=${(paused.progress * 100).round()}%',
    );
    if (!_prefs.notifications) return;
    final AppLocalizations l10n = _localize();
    unawaited(
      _notifications.paused(
        downloadId: paused.id,
        title: paused.anime.title,
        body:
            '${l10n.downloadPausedNotification} • ${(paused.progress * 100).clamp(0, 100).round()}%',
        percent: (paused.progress * 100).clamp(0, 100).round(),
        coverUrl: paused.anime.coverUrl,
        resumeLabel: l10n.downloadResume,
        cancelLabel: l10n.downloadCancel,
      ),
    );
  }

  @override
  Future<void> resume(String id) async {
    final DownloadItem? item = _find(id);
    if (item == null ||
        item.status == DownloadStatus.downloading ||
        item.status == DownloadStatus.preparing) {
      return;
    }
    _networkPaused.remove(id);
    final bool reset =
        item.failureReason == DownloadFailureReason.corrupt ||
        item.failureReason == DownloadFailureReason.removed;
    final DownloadItem base = reset ? _resetTransferState(item) : item;
    await _store.put(
      base.copyWith(
        status: DownloadStatus.queued,
        speed: 0,
        failure: null,
        clearFailure: true,
        payloadComplete: reset ? false : null,
      ),
    );
    _syncBackground();
    DiagnosticsLog.instance.event('download', 'resume ${item.id}');
    unawaited(_pump());
  }

  @override
  Future<void> cancel(String id) async {
    DiagnosticsLog.instance.event('download', 'cancel $id');
    _cancelToken(id);
    _networkPaused.remove(id);
    _prefetchedLinks.remove(id);
    await _removeShared(id);
    await _store.deleteFiles(id);
    await _store.remove(id);
    unawaited(_pump());
    await _notifications.clear(id);
    _syncBackground();
  }

  @override
  Future<void> delete(String id) async {
    DiagnosticsLog.instance.event('download', 'delete $id');
    _cancelToken(id);
    _networkPaused.remove(id);
    _prefetchedLinks.remove(id);
    await _removeShared(id);
    await _store.deleteFiles(id);
    await _store.remove(id);
    unawaited(_pump());
    await _notifications.clear(id);
    _syncBackground();
  }

  /// Removes the copy that lives in the device library, when there is one.
  Future<void> _removeShared(String id) async {
    final DownloadItem? item = _find(id);
    final String? uri = item?.sharedUri;
    if (uri == null || uri.isEmpty) return;
    await _mediaLibrary.remove(uri);
  }

  @override
  Future<void> deleteGroup(AnimeRef anime) async {
    final List<DownloadItem> matches = <DownloadItem>[
      for (final DownloadItem item in items)
        if (item.episodeRef.anime == anime) item,
    ];
    for (final DownloadItem item in matches) {
      await delete(item.id);
    }
  }

  @override
  Future<void> deleteEverything() async {
    for (final DownloadItem item in <DownloadItem>[...items]) {
      await delete(item.id);
    }
  }

  @override
  Future<void> pauseAll() async {
    for (final DownloadItem item in <DownloadItem>[...items]) {
      if (item.status.isActive) await pause(item.id);
    }
  }

  @override
  Future<void> resumeAll() async {
    for (final DownloadItem item in <DownloadItem>[...items]) {
      if (item.status == DownloadStatus.paused ||
          item.status == DownloadStatus.waitingForWifi) {
        await resume(item.id);
      }
    }
  }

  @override
  Future<void> onEpisodeWatched(EpisodeRef episode) async {
    if (!_prefs.deleteAfterWatch) return;
    final DownloadItem? item = completedFor(episode);
    if (item == null) return;
    await delete(item.id);
  }

  @override
  DownloadItem? completedFor(EpisodeRef episode) {
    for (final DownloadItem item in items) {
      if (item.status == DownloadStatus.completed &&
          item.episodeRef == episode &&
          item.localPath != null) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<int> usedBytes() => _store.measureBytes();

  @override
  void applyPreferences(DownloadPreferences preferences) {
    if (_disposed) return;
    // Wi-Fi-only changes act on running tasks at once; concurrency and queue
    // settings are picked up by the pump on the same tick.
    _onNetworkChanged();
    unawaited(_pump());
  }

  // ---------------------------------------------------------------- engine

  void _cancelToken(String id) {
    _tokens[id]?.cancel();
    _tokens.remove(id);
  }

  DownloadItem? _find(String id) {
    for (final DownloadItem item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// The one place a task changes state. A move the table forbids is refused
  /// and logged instead of corrupting the queue.
  bool _transition(
    String id,
    DownloadStatus to, {
    String? failure,
    DownloadFailureReason? reason,
    int? speed,
    bool forcePersist = false,
  }) {
    final DownloadItem? item = _find(id);
    if (item == null) return false;
    if (!canTransition(item.status, to)) {
      DiagnosticsLog.instance.event(
        'download',
        'refused ${item.status.name}->${to.name} $id',
      );
      return false;
    }
    _mutate(
      id,
      (DownloadItem value) => value.copyWith(
        status: to,
        speed: speed ?? value.speed,
        failure: failure,
        failureReason: reason,
        clearFailure: failure == null,
      ),
      persist: forcePersist,
    );
    return true;
  }

  void _mutate(
    String id,
    DownloadItem Function(DownloadItem) change, {
    bool persist = false,
  }) {
    final List<DownloadItem> next = <DownloadItem>[
      for (final DownloadItem item in items)
        if (item.id == id) change(item) else item,
    ];
    _store.commit(next);
    if (persist) {
      unawaited(_saveNow(id));
    } else {
      _persistIfDue(id);
    }
    _syncBackground();
  }

  Future<void> _saveNow(String id) async {
    final DownloadItem? item = _find(id);
    if (item == null) return;
    try {
      await _store.put(item);
    } on Object {
      // A failed write is retried by the next progress tick.
    }
  }

  void _persistIfDue(String id, {bool force = false}) {
    final DateTime now = DateTime.now();
    if (!force && now.difference(_lastPersist) < _persistInterval) return;
    _lastPersist = now;
    final DownloadItem? item = _find(id);
    if (item != null) unawaited(_store.put(item));
  }

  void _syncBackground() {
    if (_disposed) return;
    final List<DownloadItem> active = <DownloadItem>[
      for (final DownloadItem item in items)
        if (item.status.isActive) item,
    ];
    if (active.isEmpty) {
      unawaited(
        _background.sync(
          active: false,
          title: _localize().downloadsTitle,
          body: '',
          percent: 0,
        ),
      );
      return;
    }
    final int percent = active.isEmpty
        ? 0
        : (active.fold<double>(
                    0,
                    (double sum, DownloadItem item) => sum + item.progress,
                  ) /
                  active.length *
                  100)
              .round()
              .clamp(0, 100);
    final AppLocalizations l10n = _localize();
    final String title = l10n.downloadsTitle;
    final String body = active.length == 1
        ? '${active.first.anime.title} • $percent%'
        : l10n.downloadsRunningTitle(active.length);
    unawaited(
      _background.sync(
        active: true,
        title: title,
        body: body,
        percent: percent,
      ),
    );
  }

  /// Resolves the links of the next queued task shortly before the running
  /// one finishes, so the hand-off is immediate. Only a live, non-expired URL
  /// is used: [_takePrefetched] rejects anything older than [_prefetchTtl].
  void _prefetchNextFor(String currentId) {
    if (_disposed || !_online) return;
    final List<DownloadItem> queued =
        <DownloadItem>[
          for (final DownloadItem item in items)
            if (item.status == DownloadStatus.queued && item.id != currentId)
              item,
        ]..sort(
          (DownloadItem a, DownloadItem b) => (a.createdAt ?? DateTime(2000))
              .compareTo(b.createdAt ?? DateTime(2000)),
        );
    if (queued.isEmpty) return;
    final DownloadItem next = queued.first;
    final String key = next.episodeRef.opaque;
    final _PrefetchedLinks? cached = _prefetchedLinks[key];
    if (cached != null && DateTime.now().difference(cached.at) < _prefetchTtl) {
      return;
    }
    if (!_prefetching.add(key)) return;
    unawaited(() async {
      try {
        final List<ResolvedServer> servers = await _resolved(
          next.episodeRef,
          refresh: true,
        );
        final bool stillQueued =
            _find(next.id)?.status == DownloadStatus.queued;
        if (!_disposed && stillQueued && servers.isNotEmpty) {
          _prefetchedLinks[key] = _PrefetchedLinks(servers, DateTime.now());
        }
      } on Object {
        // Prefetch is a best effort; the task resolves normally when it starts.
      } finally {
        _prefetching.remove(key);
      }
    }());
  }

  List<ResolvedServer>? _takePrefetched(EpisodeRef ref) {
    final String key = ref.opaque;
    final _PrefetchedLinks? cached = _prefetchedLinks.remove(key);
    if (cached == null) return null;
    if (DateTime.now().difference(cached.at) > _prefetchTtl) return null;
    return cached.servers;
  }

  Future<void> _pump() async {
    if (_disposed || _pumping) return;
    _pumping = true;
    try {
      while (!_disposed) {
        final DownloadPreferences prefs = _prefs;
        final bool mobileOnce = items.any(
          (DownloadItem item) =>
              item.status == DownloadStatus.queued &&
              _mobileAllowedOnce.contains(item.id),
        );
        final bool allowed =
            _online && (!prefs.wifiOnly || _wifi || mobileOnce);
        if (!allowed) {
          for (final DownloadItem item in <DownloadItem>[...items]) {
            if (item.status == DownloadStatus.queued) {
              _networkPaused.add(item.id);
              _mutate(
                item.id,
                (DownloadItem value) =>
                    value.copyWith(status: DownloadStatus.waitingForWifi),
                persist: true,
              );
            }
          }
          return;
        }
        // Strictly in queue order — the oldest request first, so episode 1
        // starts before episode 2 — and never past the concurrency limit.
        final List<String> startable = nextStartableIds(
          items,
          limit: prefs.concurrentDownloads.clamp(1, 3),
        );
        if (startable.isEmpty) return;
        final DownloadItem? next = _find(startable.first);
        if (next == null) return;
        _mobileAllowedOnce.remove(next.id);
        if (!_transition(next.id, DownloadStatus.downloading)) return;
        await _store.put(_find(next.id) ?? next);
        unawaited(_run(next.id));
      }
    } finally {
      _pumping = false;
    }
  }

  Future<void> _run(String id) async {
    final DownloadItem? item = _find(id);
    if (item == null) {
      unawaited(_pump());
      return;
    }
    final CancelToken token = CancelToken();
    _tokens[id] = token;

    try {
      _mutate(
        id,
        (DownloadItem value) =>
            value.copyWith(status: DownloadStatus.preparing, speed: 0),
        persist: true,
      );
      var attempt = 0;
      while (true) {
        try {
          await _resolve(_find(id) ?? item, token);
          break;
        } on _Cancelled {
          rethrow;
        } on _LinkExpired {
          rethrow;
        } on _Unsupported {
          rethrow;
        } on _Forbidden {
          rethrow;
        } on AnimeFailure {
          rethrow;
        } on Object catch (error) {
          if (token.isCancelled) throw _Cancelled();
          if (_shouldPauseForNetwork(error)) {
            _pauseForNetwork(id);
            return;
          }
          attempt++;
          if (attempt >= _maxAttempts) rethrow;
          await Future<void>.delayed(_refreshDelay(attempt));
          if (token.isCancelled) throw _Cancelled();
        }
      }
    } on _Cancelled {
      // The pause or cancel path already stored the new state.
    } on _LinkExpired {
      if (_find(id)?.status == DownloadStatus.downloading ||
          _find(id)?.status == DownloadStatus.preparing) {
        const DownloadFailureReason reason = DownloadFailureReason.linkExpired;
        _transition(
          id,
          DownloadStatus.failed,
          speed: 0,
          failure: _reasonText(reason),
          reason: reason,
          forcePersist: true,
        );
        await _saveNow(id);
        _notifyFailed(_reasonText(reason), item: _find(id) ?? item);
      }
    } on _Unsupported {
      if (_find(id)?.status == DownloadStatus.downloading ||
          _find(id)?.status == DownloadStatus.preparing) {
        _transition(
          id,
          DownloadStatus.failed,
          speed: 0,
          failure: _localize().downloadUnavailable,
          reason: DownloadFailureReason.noLinks,
          forcePersist: true,
        );
        await _saveNow(id);
        _notifyFailed(_localize().downloadFailed, item: _find(id) ?? item);
      }
    } on Object catch (error, stack) {
      if (token.isCancelled) return;
      if (_shouldPauseForNetwork(error)) {
        _pauseForNetwork(id);
        return;
      }
      DiagnosticsLog.instance.error('download', error, stack);
      if (_find(id)?.status == DownloadStatus.downloading ||
          _find(id)?.status == DownloadStatus.preparing) {
        final DownloadFailureReason reason = _failureReasonFor(error);
        _transition(
          id,
          DownloadStatus.failed,
          speed: 0,
          failure: _reasonText(reason),
          reason: reason,
          forcePersist: true,
        );
        await _saveNow(id);
        _notifyFailed(_localize().downloadFailed, item: _find(id) ?? item);
      }
    } finally {
      _tokens.remove(id);
      _syncBackground();
      if (!_disposed) unawaited(_pump());
    }
  }

  String _reasonText(DownloadFailureReason reason) =>
      reason.message(arabic: _localize().localeName.startsWith('ar'));

  bool _isNetworkError(Object error) {
    if (error is SocketException ||
        error is HttpException ||
        error is TimeoutException ||
        error is _Incomplete) {
      return true;
    }
    if (error is DioException) {
      return error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.error is SocketException;
    }
    return false;
  }

  bool _shouldPauseForNetwork(Object error) {
    final bool offline = !_online || (_prefs.wifiOnly && !_wifi);
    return offline && _isNetworkError(error);
  }

  void _pauseForNetwork(String id) {
    final DownloadItem? current = _find(id);
    if (current == null) return;
    _networkPaused.add(id);
    if (current.status == DownloadStatus.downloading ||
        current.status == DownloadStatus.preparing ||
        current.status == DownloadStatus.queued) {
      _transition(
        id,
        DownloadStatus.waitingForWifi,
        speed: 0,
        forcePersist: true,
      );
      unawaited(_saveNow(id));
    }
  }

  /// 403 is not proof of an expired link: hosts also use it to refuse range
  /// requests or parallel connections. It is handled after a single-connection
  /// attempt confirms the refusal.
  static bool _isExpiredStatus(int status) =>
      status == 401 || status == 404 || status == 410;

  Future<void> _waitRefresh(int attempt, CancelToken token) async {
    final Duration wait = _refreshDelay(attempt);
    if (wait > Duration.zero) await Future<void>.delayed(wait);
    if (token.isCancelled) throw _Cancelled();
  }

  /// Waits after a 429 answer, preferring the server's Retry-After header.
  Future<void> _waitRateLimited(
    Response<dynamic> response,
    int attempt,
    CancelToken token,
  ) async {
    Duration wait = _refreshDelay(attempt);
    final String? header = response.headers.value('retry-after');
    if (header != null && header.trim().isNotEmpty) {
      final int? seconds = int.tryParse(header.trim());
      if (seconds != null && seconds >= 0) {
        wait = Duration(seconds: seconds);
      } else {
        try {
          final DateTime at = HttpDate.parse(header.trim());
          final Duration left = at.difference(DateTime.now().toUtc());
          if (left > Duration.zero) wait = left;
        } on Object {
          // Keep the local backoff.
        }
      }
    }
    if (wait > Duration.zero) await Future<void>.delayed(wait);
    if (token.isCancelled) throw _Cancelled();
  }

  /// Rejects a 200/206 response whose ETag disagrees with the resolved stream;
  /// the link changed after probing and must be resolved again.
  static void _checkResponseEtag(
    Response<dynamic> response,
    ResolvedStream stream,
  ) {
    final String expected = stream.etag.trim();
    final String actual =
        (response.headers.value(HttpHeaders.etagHeader) ?? '').trim();
    if (expected.isNotEmpty && actual.isNotEmpty && expected != actual) {
      throw _LinkExpired();
    }
  }

  DownloadFailureReason _failureReasonFor(Object error) {
    if (error is _Forbidden) return DownloadFailureReason.blocked;
    if (error is NetworkFailure) return DownloadFailureReason.offline;
    if (error is NoServersFailure || error is NotFoundFailure) {
      return DownloadFailureReason.noLinks;
    }
    if (error is _Unsupported) return DownloadFailureReason.noLinks;
    return DownloadFailureReason.serverError;
  }

  /// True when the stored bytes belong to a different file than the fresh
  /// link points at. Size alone can match while the content changed, so the
  /// server's ETag is compared whenever both sides publish one.
  static bool _etagChanged(DownloadItem item, ResolvedStream stream) {
    final String stored = (item.etag ?? '').trim();
    final String fresh = stream.etag.trim();
    if (stored.isEmpty || fresh.isEmpty) return false;
    return stored != fresh;
  }

  /// Tells the user once that a changed file restarted from zero.
  void _notifyChanged(DownloadItem item) {
    if (!_prefs.notifications) return;
    final AppLocalizations l10n = _localize();
    unawaited(
      _notifications.progress(
        downloadId: item.id,
        title: item.anime.title,
        body: <String>[
          _episodeLabel(item),
          l10n.downloadRestartedChanged,
        ].join(' • '),
        percent: 0,
        coverUrl: item.anime.coverUrl,
        pauseLabel: l10n.downloadPause,
        cancelLabel: l10n.downloadCancel,
      ),
    );
  }

  /// Downloads the selected server/quality entry only. An expired link is
  /// re-resolved for the SAME entry; it never switches server or quality in
  /// the middle of a transfer. The fallback quality is used only when the
  /// entry was not chosen yet (selection time).
  Future<void> _resolve(DownloadItem item, CancelToken token) async {
    bool refreshed = false;
    int refreshes = 0;
    Object? declaredError;
    while (true) {
      final DownloadItem current = _find(item.id) ?? item;
      final List<ResolvedServer>? prefetched = refreshed
          ? null
          : _takePrefetched(current.episodeRef);
      final List<ResolvedServer> servers =
          prefetched ?? await _resolved(current.episodeRef, refresh: refreshed);
      if (servers.isEmpty) {
        if (declaredError != null) throw declaredError;
        throw _Unsupported();
      }

      final bool declared = servers.any(
        (ResolvedServer server) =>
            server.streams.any((ResolvedStream stream) => stream.unresolved),
      );
      if (declared) {
        final List<ResolvedStream> entries = <ResolvedStream>[
          for (final ResolvedServer server in servers)
            for (final ResolvedStream stream in server.streams)
              if (stream.url.isNotEmpty) stream,
        ];
        if (entries.isEmpty) {
          if (declaredError != null) throw declaredError;
          throw _Unsupported();
        }
        ResolvedStream? entry;
        final String? wantedTag = current.serverTag;
        if (wantedTag != null && wantedTag.isNotEmpty) {
          for (final ResolvedStream candidate in entries) {
            if (_entryTagOf(candidate) == wantedTag) {
              entry = candidate;
              break;
            }
          }
          if (entry == null) {
            // Entry paths can rotate between reads. Keep the same quality and
            // update the tag; never switch to another quality.
            final ResolvedStream? sameQuality = _pickDeclaredEntry(
              entries,
              current.copyWith(clearServerTag: true),
              _prefs,
            );
            final String label = normalizedQualityLabel(current.quality);
            final String pickedLabel = sameQuality == null
                ? ''
                : normalizedQualityLabel(sameQuality.quality);
            final bool matches =
                sameQuality != null &&
                ((current.height > 0 &&
                        sameQuality.qualityRank == current.height) ||
                    (label.isNotEmpty && pickedLabel == label) ||
                    (current.height <= 0 && sameQuality.qualityRank <= 0));
            if (matches) entry = sameQuality;
          }
          if (entry == null) {
            if (refreshes < 2) {
              refreshes++;
              await _waitRefresh(refreshes, token);
              refreshed = true;
              continue;
            }
            throw _LinkExpired();
          }
        }
        if (entry == null) {
          if (refreshed) {
            if (declaredError != null) throw declaredError;
            throw _LinkExpired();
          }
          final DownloadPreferences prefs = _prefs;
          entry = _pickDeclaredEntry(entries, current, prefs);
          if (entry == null) throw _Unsupported();
          final String tag = _entryTagOf(entry);
          final String rawLabel = entry.quality;
          final String label = normalizedQualityLabel(rawLabel).isEmpty
              ? rawLabel
              : normalizedQualityLabel(rawLabel);
          final int height = entry.qualityRank;
          await _mutateAndWait(
            current.id,
            (DownloadItem value) => value.copyWith(
              serverTag: tag,
              quality: label,
              height: height > 0 ? height : value.height,
            ),
          );
        }
        final ResolvedStream chosenEntry = entry;
        final String tag = _entryTagOf(chosenEntry);
        final DownloadItem selected = _find(item.id) ?? current;
        List<ResolvedStream> resolved;
        try {
          resolved = await _repository().resolveDeclared(
            selected.episodeRef,
            chosenEntry.toVideoStream(),
            refresh: refreshed,
          );
          declaredError = null;
        } on Object catch (error) {
          _log('declared', error);
          declaredError = error;
          resolved = const <ResolvedStream>[];
        }
        if (resolved.isEmpty) {
          if (refreshes < 2) {
            refreshes++;
            await _waitRefresh(refreshes, token);
            refreshed = true;
            continue;
          }
          if (declaredError != null) throw declaredError;
          throw const NoServersFailure();
        }
        final ResolvedStream stream = resolved.first;
        if (token.isCancelled) throw _Cancelled();
        final bool hls = stream.isHls || stream.format == VideoFormat.hls;
        if (!hls && stream.format == VideoFormat.dash) throw _Unsupported();
        if (selected.serverTag != tag) {
          await _mutateAndWait(
            selected.id,
            (DownloadItem value) => value.copyWith(serverTag: tag),
          );
        }
        final DownloadItem fresh = _find(item.id) ?? selected;
        try {
          if (hls) {
            await _downloadHls(stream, fresh, token);
          } else {
            await _downloadMp4(stream, fresh, token);
          }
          return;
        } on _Cancelled {
          rethrow;
        } on _LinkExpired {
          if (refreshes < 2) {
            refreshes++;
            await _waitRefresh(refreshes, token);
            refreshed = true;
            continue;
          }
          throw _LinkExpired();
        } on _Forbidden {
          rethrow;
        } on Object catch (error) {
          if (token.isCancelled) throw _Cancelled();
          if (_shouldPauseForNetwork(error)) rethrow;
          _log('stream', error);
          if (refreshes < 2) {
            refreshes++;
            await _waitRefresh(refreshes, token);
            refreshed = true;
            continue;
          }
          throw _Unsupported();
        }
      }

      final DownloadPreferences prefs = _prefs;
      // Target height is fixed at selection time; the fallback quality only
      // applies when no height was chosen yet.
      final int targetHeight = _selectionHeight(current, prefs);
      final List<({int position, ResolvedStream stream, String serverTag})>
      candidates =
          <({int position, ResolvedStream stream, String serverTag})>[];
      for (final ResolvedServer server in servers) {
        for (final ResolvedStream stream in server.streams) {
          if (stream.url.isEmpty) continue;
          candidates.add((
            position: candidates.length,
            stream: stream,
            serverTag: _serverTagOf(stream),
          ));
        }
      }
      if (candidates.isEmpty) throw _Unsupported();
      final String? preferred = current.serverTag;
      final int selectedHeight = current.height > 0
          ? current.height
          : targetHeight;
      // Refresh may move a signed link to another host; the chosen quality is
      // the stable identity. Prefer the same host when it is still offered,
      // but never reject every mirror just because the host changed.
      List<({int position, ResolvedStream stream, String serverTag})>
      matching = candidates.where((candidate) {
        final int rank = candidate.stream.qualityRank;
        return selectedHeight <= 0 || rank == 0 || rank == selectedHeight;
      }).toList();
      if (matching.isNotEmpty &&
          preferred != null &&
          preferred.isNotEmpty) {
        final List<({int position, ResolvedStream stream, String serverTag})>
        sameTag = matching
            .where((candidate) => candidate.serverTag == preferred)
            .toList();
        if (sameTag.isNotEmpty) matching = sameTag;
      }
      if (matching.isEmpty) {
        if (refreshed) throw _LinkExpired();
        // Selection time: nearest to the chosen height, then fallback.
        candidates.sort((a, b) {
          final int byQuality = _distance(
            a.stream,
            targetHeight,
          ).compareTo(_distance(b.stream, targetHeight));
          return byQuality != 0 ? byQuality : a.position.compareTo(b.position);
        });
        final ({int position, ResolvedStream stream, String serverTag}) best =
            candidates.first;
        final ResolvedStream stream = best.stream;
        await _mutateAndWait(
          current.id,
          (DownloadItem value) => value.copyWith(
            serverTag: best.serverTag,
            quality: stream.quality,
            height: stream.qualityRank > 0 ? stream.qualityRank : value.height,
          ),
        );
        matching.add(best);
      }
      final ({int position, ResolvedStream stream, String serverTag}) chosen =
          matching.first;
      final ResolvedStream stream = chosen.stream;
      if (token.isCancelled) throw _Cancelled();
      if ((current.serverTag ?? '') != chosen.serverTag) {
        await _mutateAndWait(
          current.id,
          (DownloadItem value) => value.copyWith(
            serverTag: chosen.serverTag,
            quality: stream.quality,
            height: stream.qualityRank > 0
                ? stream.qualityRank
                : value.height,
          ),
        );
      }
      final bool hls = stream.isHls || stream.format == VideoFormat.hls;
      if (!hls && stream.format == VideoFormat.dash) throw _Unsupported();
      final DownloadItem fresh = _find(item.id) ?? current;
      try {
        if (hls) {
          await _downloadHls(stream, fresh, token);
        } else {
          await _downloadMp4(stream, fresh, token);
        }
        return;
      } on _Cancelled {
        rethrow;
      } on _LinkExpired {
        if (refreshes < 2) {
          refreshes++;
          await _waitRefresh(refreshes, token);
          refreshed = true;
          continue;
        }
        throw _LinkExpired();
      } on _Forbidden {
        rethrow;
      } on Object catch (error) {
        if (token.isCancelled) throw _Cancelled();
        if (_shouldPauseForNetwork(error)) rethrow;
        _log('stream', error);
        if (refreshes < 2) {
          refreshes++;
          await _waitRefresh(refreshes, token);
          refreshed = true;
          continue;
        }
        throw _Unsupported();
      }
    }
  }

  Future<void> _mutateAndWait(
    String id,
    DownloadItem Function(DownloadItem) change,
  ) async {
    _mutate(id, change, persist: true);
    await _saveNow(id);
  }

  static int _selectionHeight(DownloadItem item, DownloadPreferences prefs) {
    if (item.height > 0) return item.height;
    final int fromLabel = VideoStream.rankOf(item.quality);
    if (fromLabel > 0) return fromLabel;
    if (prefs.quality.height > 0) return prefs.quality.height;
    return prefs.fallbackQuality.height;
  }

  ResolvedStream? _pickDeclaredEntry(
    List<ResolvedStream> entries,
    DownloadItem item,
    DownloadPreferences prefs,
  ) {
    if (entries.isEmpty) return null;
    if (item.serverTag != null && item.serverTag!.isNotEmpty) {
      for (final ResolvedStream entry in entries) {
        if (_entryTagOf(entry) == item.serverTag) return entry;
      }
    }
    final List<int> wanted = <int>[
      if (item.height > 0)
        item.height
      else if (VideoStream.rankOf(item.quality) > 0)
        VideoStream.rankOf(item.quality)
      else
        prefs.quality.height,
      prefs.fallbackQuality.height,
    ];
    ResolvedStream? best;
    int bestScore = 1 << 30;
    for (final ResolvedStream entry in entries) {
      final int rank = entry.qualityRank;
      int score;
      if (rank > 0 && rank == wanted.first) {
        score = 0;
      } else if (rank > 0 && wanted.length > 1 && rank == wanted.last) {
        score = 10;
      } else if (rank > 0) {
        int gap = 1 << 20;
        for (final int target in wanted) {
          final int d = (rank - target).abs();
          if (d < gap) gap = d;
        }
        score = 100 + gap;
      } else {
        score = 100000;
      }
      if (score < bestScore) {
        bestScore = score;
        best = entry;
      }
    }
    return best;
  }

  /// The verified streams of an episode, with the raw mirrors as a fallback so
  /// a strict probe never blocks a download that would otherwise work.
  Future<List<ResolvedServer>> _resolved(
    EpisodeRef ref, {
    bool refresh = false,
  }) async {
    if (_resolveOverride != null) {
      try {
        return await _resolveOverride(ref, refresh: refresh);
      } on Object catch (error) {
        _log('resolve', error);
        rethrow;
      }
    }
    try {
      final List<ResolvedServer> resolved = await _repository().resolvedServers(
        ref,
        refresh: refresh,
      );
      if (resolved.isNotEmpty) return resolved;
    } on Object catch (error) {
      _log('resolve', error);
    }
    final List<VideoServer> servers = await _repository().servers(ref);
    return <ResolvedServer>[
      for (final VideoServer server in servers)
        ResolvedServer(
          streams: <ResolvedStream>[
            for (final VideoStream stream in server.streams)
              ResolvedStream(
                url: stream.url,
                quality: stream.quality,
                format: stream.format,
                headers: stream.headers,
                subtitles: stream.subtitles,
                unresolved: stream.unresolved,
                bandwidthBps: stream.bandwidthBps,
              ),
          ],
        ),
    ];
  }

  /// A stable, opaque server marker. It hashes the host only, so a refreshed
  /// signed URL on the same server keeps the same tag; the host itself is
  /// never stored or shown.
  static String _serverTagOf(ResolvedStream stream) {
    final Uri? uri = Uri.tryParse(stream.url);
    final String basis = (uri?.host.isNotEmpty ?? false)
        ? uri!.host
        : stream.url.split('?').first;
    return _hashTag(basis);
  }

  /// Opaque identity of one declared quality entry: its host, path and
  /// quality label, so two qualities of the same host never collapse.
  static String _entryTagOf(ResolvedStream stream) {
    if (!stream.unresolved) return _serverTagOf(stream);
    final Uri? uri = Uri.tryParse(stream.url);
    final String basis = uri == null || uri.host.isEmpty
        ? '${stream.url.split('?').first}|${stream.quality}'
        : '${uri.host}${uri.path}|${stream.quality}';
    return _hashTag(basis);
  }

  static String _hashTag(String basis) {
    int hash = 0x811c9dc5;
    for (final int unit in basis.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  static int _distance(ResolvedStream stream, int target) {
    final int rank = stream.qualityRank;
    if (rank == 0) return 100000;
    if (rank == target) return 0;
    final int best = (rank - target).abs();
    return 100 + best;
  }

  // ------------------------------------------------------------------ mp4

  static int _workerCount(int total) =>
      math.max(1, math.min(_mp4Workers, total ~/ (2 * 1024 * 1024)));

  static List<DownloadRange> _layoutRanges(int total, int workers) {
    final int count = math.max(1, workers);
    final int chunk = (total / count).ceil();
    final List<DownloadRange> ranges = <DownloadRange>[];
    for (int index = 0; index < count; index++) {
      final int start = index * chunk;
      if (start >= total) break;
      final int end = math.min(total, start + chunk) - 1;
      ranges.add(DownloadRange(start: start, end: end));
    }
    return ranges;
  }

  static bool _rangesMatch(
    List<DownloadRange> stored,
    List<DownloadRange> layout,
    int storedTotal,
    int total,
  ) {
    if (storedTotal != total || stored.length != layout.length) return false;
    for (int index = 0; index < layout.length; index++) {
      if (stored[index].start != layout[index].start ||
          stored[index].end != layout[index].end) {
        return false;
      }
    }
    return true;
  }

  Future<void> _downloadMp4(
    ResolvedStream stream,
    DownloadItem item,
    CancelToken token,
  ) async {
    final Directory folder = _store.folderFor(item.id);
    await folder.create(recursive: true);
    final File target = File('${folder.path}/video.mp4');
    final int total = stream.length;
    final bool canSplit = stream.supportsRanges && total >= _parallelThreshold;
    final List<DownloadRange> layout = _layoutRanges(
      total,
      _workerCount(total),
    );

    bool split = canSplit;
    if (canSplit) {
      // Verify that the server really honours ranges before opening several
      // writers; a host that ignores Range falls back to one stream.
      try {
        split = await _probeRanges(stream, token);
      } on _Cancelled {
        rethrow;
      }
    }

    if (!split) {
      final File part = File('${folder.path}/video.part');
      await _deleteIfExists(File('${folder.path}/video.part.tmp'));
      await _deleteRangeParts(folder);
      await _deleteIfExists(part);
      final DownloadItem before = _find(item.id) ?? item;
      final bool changed =
          _etagChanged(before, stream) && before.downloadedBytes > 0;
      _mutate(
        item.id,
        (DownloadItem value) => value.copyWith(
          clearRanges: true,
          payloadComplete: false,
          downloadedBytes: 0,
          progress: 0,
          totalBytes: total > 0 ? total : value.totalBytes,
          etag: stream.etag.isNotEmpty ? stream.etag : value.etag,
        ),
        persist: true,
      );
      if (changed) _notifyChanged(item);
      await _downloadSingle(stream, part, item, token, target);
      return;
    }

    final DownloadItem current = _find(item.id) ?? item;
    final bool fileChanged = _etagChanged(current, stream);
    final bool restarted = fileChanged && current.downloadedBytes > 0;
    final bool storedMatches =
        !fileChanged &&
        _rangesMatch(current.ranges, layout, current.totalBytes, total);
    if (!storedMatches) {
      await _deleteRangeParts(folder);
      _mutate(
        item.id,
        (DownloadItem value) => value.copyWith(
          ranges: layout,
          totalBytes: total,
          downloadedBytes: 0,
          progress: 0,
          payloadComplete: false,
          etag: stream.etag.isNotEmpty ? stream.etag : value.etag,
        ),
        persist: true,
      );
      await _saveNow(item.id);
      if (restarted) _notifyChanged(item);
    } else if (stream.etag.isNotEmpty && current.etag != stream.etag) {
      _mutate(
        item.id,
        (DownloadItem value) => value.copyWith(etag: stream.etag),
        persist: true,
      );
    }
    // Leftovers of other transfer shapes must not be mixed into this one.
    await _deleteIfExists(File('${folder.path}/video.part'));
    await _deleteIfExists(File('${folder.path}/video.part.tmp'));
    await _deleteIfExists(File('${folder.path}/video.merge'));
    await _deleteStaleRangeParts(folder, layout.length);

    final DownloadItem now = _find(item.id) ?? item;
    final List<DownloadRange> reconciled = <DownloadRange>[];
    int doneTotal = 0;
    bool changed = false;
    for (int index = 0; index < layout.length; index++) {
      final DownloadRange slot = layout[index];
      final File part = File('${folder.path}/video.part.$index');
      int actual = 0;
      try {
        if (await part.exists()) actual = await part.length();
      } on Object {
        actual = 0;
      }
      if (actual > slot.length) {
        await _deleteIfExists(part);
        actual = 0;
      }
      final int storedDone = index < now.ranges.length
          ? now.ranges[index].done
          : 0;
      final DownloadRange range = slot.copyWith(
        done: actual.clamp(0, slot.length),
      );
      if (range.done != storedDone) changed = true;
      reconciled.add(range);
      doneTotal += range.done;
    }
    if (changed) {
      _mutate(
        item.id,
        (DownloadItem value) => value.copyWith(
          ranges: reconciled,
          downloadedBytes: doneTotal,
          totalBytes: total,
          progress: total > 0 ? doneTotal / total : 0,
          payloadComplete: false,
        ),
        persist: true,
      );
      await _saveNow(item.id);
    }

    if (reconciled.any((DownloadRange range) => !range.isComplete)) {
      try {
        await _downloadSplit(
          stream: stream,
          folder: folder,
          ranges: reconciled,
          item: item,
          token: token,
          total: total,
        );
      } on _RangeForbidden {
        // Some hosts refuse parallel range requests with 403. Try one normal
        // connection before giving up; stored ranges stay until it succeeds.
        final File part = File('${folder.path}/video.part');
        await _deleteIfExists(File('${folder.path}/video.part.tmp'));
        await _deleteIfExists(part);
        await _downloadSingle(stream, part, item, token, target);
        await _deleteRangeParts(folder);
        _mutate(
          item.id,
          (DownloadItem value) => value.copyWith(
            clearRanges: true,
            payloadComplete: true,
          ),
          persist: true,
        );
        return;
      } on _RangeUnsupported {
        // The host stopped honouring ranges; restart this file as one stream.
        await _deleteRangeParts(folder);
        _mutate(
          item.id,
          (DownloadItem value) =>
              value.copyWith(clearRanges: true, payloadComplete: false),
          persist: true,
        );
        await _downloadSingle(
          stream,
          File('${folder.path}/video.part'),
          item,
          token,
          target,
        );
        return;
      }
    }
    if (token.isCancelled) throw _Cancelled();

    // Completion is accepted only when every range file has its full length.
    final List<DownloadRange> full = <DownloadRange>[];
    for (int index = 0; index < layout.length; index++) {
      final File part = File('${folder.path}/video.part.$index');
      final int length = await part.exists() ? await part.length() : 0;
      if (length != layout[index].length) throw _Incomplete();
      full.add(layout[index].copyWith(done: layout[index].length));
    }
    _mutate(
      item.id,
      (DownloadItem value) => value.copyWith(
        ranges: full,
        downloadedBytes: total,
        totalBytes: total,
        progress: total > 0 ? 1 : 0,
        payloadComplete: false,
      ),
      persist: true,
    );
    await _saveNow(item.id);

    await _mergeParts(folder, layout, target, total);
    if (token.isCancelled) throw _Cancelled();
    await _deleteRangeParts(folder);
    await _deleteIfExists(File('${folder.path}/video.merge'));
    await _complete(
      item,
      target.path,
      total,
      total,
      stream.quality,
      payloadComplete: true,
    );
  }

  Future<Response<ResponseBody>> _requestStream({
    required String url,
    required Map<String, String> headers,
    required CancelToken token,
    String? rangeHeader,
    bool forbidRanges = false,
  }) async {
    for (int attempt = 1; ; attempt++) {
      Response<ResponseBody> response;
      try {
        response = await _dio.get<ResponseBody>(
          url,
          options: Options(
            responseType: ResponseType.stream,
            headers: <String, String>{
              ...headers,
              HttpHeaders.rangeHeader: ?rangeHeader,
            },
            validateStatus: (int? status) => status != null && status < 500,
          ),
          cancelToken: token,
        );
      } on DioException catch (error) {
        if (error.type == DioExceptionType.cancel || token.isCancelled) {
          throw _Cancelled();
        }
        rethrow;
      }
      final int status = response.statusCode ?? 0;
      if (status == 429) {
        await _closeStream(response.data?.stream);
        if (attempt >= _maxAttempts) throw _Incomplete();
        await _waitRateLimited(response, attempt, token);
        continue;
      }
      if (status == 403) {
        await _closeStream(response.data?.stream);
        throw forbidRanges ? _RangeForbidden() : _Forbidden();
      }
      if (_isExpiredStatus(status)) {
        await _closeStream(response.data?.stream);
        throw _LinkExpired();
      }
      return response;
    }
  }

  Future<bool> _probeRanges(ResolvedStream stream, CancelToken token) async {
    for (int attempt = 1; ; attempt++) {
      try {
        final Response<ResponseBody> response = await _dio.get<ResponseBody>(
          stream.url,
          options: Options(
            responseType: ResponseType.stream,
            headers: <String, String>{
              ...stream.headers,
              HttpHeaders.rangeHeader: 'bytes=0-0',
            },
            validateStatus: (int? status) => status != null && status < 500,
          ),
          cancelToken: token,
        );
        final int status = response.statusCode ?? 0;
        if (status == 429) {
          await _closeStream(response.data?.stream);
          if (attempt >= _maxAttempts) throw _Incomplete();
          await _waitRateLimited(response, attempt, token);
          continue;
        }
        if (status == 403) {
          // Not an expired link: fall back to one normal connection.
          await _closeStream(response.data?.stream);
          return false;
        }
        if (_isExpiredStatus(status)) {
          await _closeStream(response.data?.stream);
          throw _LinkExpired();
        }
        if (status == 206) _checkResponseEtag(response, stream);
        final bool supports = status == 206;
        await _closeStream(response.data?.stream);
        return supports;
      } on DioException catch (error) {
        if (error.type == DioExceptionType.cancel || token.isCancelled) {
          throw _Cancelled();
        }
        rethrow;
      }
    }
  }

  Future<void> _closeStream(Stream<List<int>>? stream) async {
    if (stream == null) return;
    try {
      await stream.listen((_) {}).cancel();
    } on Object {
      // Closing a rejected probe is best effort.
    }
  }

  Future<void> _downloadSplit({
    required ResolvedStream stream,
    required Directory folder,
    required List<DownloadRange> ranges,
    required DownloadItem item,
    required CancelToken token,
    required int total,
  }) async {
    final List<int> done = <int>[
      for (final DownloadRange range in ranges) range.done,
    ];
    final _TransferAbort abort = _TransferAbort();
    final Stopwatch clock = Stopwatch()..start();
    Duration lastReport = Duration.zero;
    int windowBytes = 0;
    final _RateLimiter limiter = _RateLimiter(() => _bytesPerSecond(_prefs));

    void report() {
      final Duration elapsed = clock.elapsed;
      final Duration delta = elapsed - lastReport;
      if (delta <= Duration.zero) return;
      final int speed =
          (windowBytes / math.max(1, delta.inMicroseconds) * 1000000).round();
      lastReport = elapsed;
      windowBytes = 0;
      final List<DownloadRange> updated = <DownloadRange>[
        for (int index = 0; index < ranges.length; index++)
          ranges[index].copyWith(done: done[index]),
      ];
      final int downloaded = done.fold<int>(
        0,
        (int sum, int value) => sum + value,
      );
      _progress(
        item: item,
        fraction: total > 0 ? downloaded / total : 0,
        downloaded: downloaded,
        total: total,
        speed: speed,
        quality: stream.quality,
        ranges: updated,
      );
    }

    report();
    final Timer reporter = Timer.periodic(
      _progressInterval,
      (Timer _) => report(),
    );
    Object? firstError;
    StackTrace? firstStack;
    try {
      final List<Future<void>> workers = <Future<void>>[];
      for (int index = 0; index < ranges.length; index++) {
        if (done[index] >= ranges[index].length) continue;
        final int slot = index;
        workers.add(() async {
          try {
            await _downloadRange(
              stream: stream,
              folder: folder,
              range: ranges[slot],
              index: slot,
              done: done,
              token: token,
              limiter: limiter,
              abort: abort,
              onBytes: (int bytes) {
                done[slot] += bytes;
                windowBytes += bytes;
              },
            );
          } on _Aborted {
            // Stopped because a sibling failed.
          } on Object catch (error, stack) {
            if (firstError == null) {
              firstError = error;
              firstStack = stack;
            }
            abort.stopped = true;
          }
        }());
      }
      await Future.wait(workers);
    } finally {
      reporter.cancel();
    }
    if (token.isCancelled) throw _Cancelled();
    if (firstError != null) {
      Error.throwWithStackTrace(firstError!, firstStack ?? StackTrace.current);
    }
    final Duration elapsed = clock.elapsed;
    _logSpeed('mp4-split', total, elapsed, ranges.length);
  }

  Future<void> _downloadRange({
    required ResolvedStream stream,
    required Directory folder,
    required DownloadRange range,
    required int index,
    required List<int> done,
    required CancelToken token,
    required _RateLimiter limiter,
    required _TransferAbort abort,
    required void Function(int bytes) onBytes,
  }) async {
    final int start = range.start + done[index];
    final int end = range.end;
    if (start > end) return;
    final File part = File('${folder.path}/video.part.$index');
    final Response<ResponseBody> response = await _requestStream(
      url: stream.url,
      headers: stream.headers,
      token: token,
      rangeHeader: 'bytes=$start-$end',
      forbidRanges: true,
    );
    final int status = response.statusCode ?? 0;
    // A server that ignores the range would write the whole file into one
    // range part; fall back to the single-connection path.
    if (status != 206) {
      await _closeStream(response.data?.stream);
      throw _RangeUnsupported();
    }
    _checkResponseEtag(response, stream);
    final String contentType =
        (response.headers.value(HttpHeaders.contentTypeHeader) ?? '')
            .toLowerCase();
    if (contentType.contains('text/html')) {
      await _closeStream(response.data?.stream);
      throw _LinkExpired();
    }
    final int? expected = int.tryParse(
      response.headers.value(HttpHeaders.contentLengthHeader) ?? '',
    );
    final IOSink sink = part.openWrite(mode: FileMode.append);
    int written = 0;
    try {
      await for (final List<int> chunk in response.data!.stream) {
        if (token.isCancelled) throw _Cancelled();
        if (abort.stopped) throw _Aborted();
        final int remaining = end - start + 1 - written;
        if (remaining <= 0) break;
        final List<int> write = chunk.length <= remaining
            ? chunk
            : chunk.sublist(0, remaining);
        sink.add(write);
        written += write.length;
        onBytes(write.length);
        await limiter.account(write.length);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (token.isCancelled) throw _Cancelled();
    if (expected != null && written != expected) throw _Incomplete();
    if (start + written - 1 < end) throw _Incomplete();
  }

  /// One connection, used when the server does not support ranges. A partial
  /// file is restarted from zero, never appended unsafely.
  Future<void> _downloadSingle(
    ResolvedStream stream,
    File part,
    DownloadItem item,
    CancelToken token,
    File target,
  ) async {
    final Response<ResponseBody> response = await _requestStream(
      url: stream.url,
      headers: stream.headers,
      token: token,
    );
    final int status = response.statusCode ?? 0;
    if (status >= 400) {
      await _closeStream(response.data?.stream);
      throw _Unsupported();
    }
    _checkResponseEtag(response, stream);
    final String contentType =
        (response.headers.value(HttpHeaders.contentTypeHeader) ?? '')
            .toLowerCase();
    if (contentType.contains('text/html')) {
      await _closeStream(response.data?.stream);
      throw _LinkExpired();
    }
    final int contentLength =
        int.tryParse(
          response.headers.value(HttpHeaders.contentLengthHeader) ?? '',
        ) ??
        0;
    final int expected = stream.length > 0 ? stream.length : contentLength;

    final _RateLimiter limiter = _RateLimiter(() => _bytesPerSecond(_prefs));
    final Stopwatch clock = Stopwatch()..start();
    int downloaded = 0;
    int windowBytes = 0;
    Duration windowStart = Duration.zero;

    final IOSink sink = part.openWrite(mode: FileMode.write);
    try {
      await for (final List<int> chunk in response.data!.stream) {
        if (token.isCancelled) throw _Cancelled();
        sink.add(chunk);
        downloaded += chunk.length;
        windowBytes += chunk.length;
        await limiter.account(chunk.length);

        final Duration elapsed = clock.elapsed;
        final Duration delta = elapsed - windowStart;
        if (delta >= _progressInterval) {
          final int speed =
              (windowBytes / math.max(1, delta.inMicroseconds) * 1000000)
                  .round();
          windowBytes = 0;
          windowStart = elapsed;
          _progress(
            item: item,
            fraction: expected > 0 ? downloaded / expected : 0,
            downloaded: downloaded,
            total: expected,
            speed: speed,
            quality: stream.quality,
          );
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (token.isCancelled) throw _Cancelled();
    if (contentLength > 0 && downloaded != contentLength) throw _Incomplete();
    if (expected > 0 && downloaded != expected) throw _Incomplete();
    if (downloaded <= 0) throw _Incomplete();
    if (!await _hasMp4Header(part)) throw _Incomplete();
    await _replaceFile(part, target);
    await _verifyMp4(target, downloaded);
    _logSpeed('mp4-single', downloaded, clock.elapsed, 1);
    await _complete(
      item,
      target.path,
      downloaded,
      downloaded,
      stream.quality,
      payloadComplete: true,
    );
  }

  Future<void> _verifyMp4(File target, int expectedSize) async {
    if (!await target.exists()) throw _Incomplete();
    final int size = await target.length();
    if (expectedSize > 0 && size != expectedSize) throw _Incomplete();
    if (!await _hasMp4Header(target)) throw _Incomplete();
  }

  Future<void> _mergeParts(
    Directory folder,
    List<DownloadRange> layout,
    File target,
    int total,
  ) async {
    final File merged = File('${folder.path}/video.merge');
    await _deleteIfExists(merged);
    final IOSink out = merged.openWrite(mode: FileMode.write);
    try {
      for (int index = 0; index < layout.length; index++) {
        final File part = File('${folder.path}/video.part.$index');
        if (!await part.exists() ||
            await part.length() != layout[index].length) {
          throw _Incomplete();
        }
        await out.addStream(part.openRead());
      }
      await out.flush();
    } finally {
      await out.close();
    }
    final int size = await merged.length();
    if (size != total) throw _Incomplete();
    if (!await _hasMp4Header(merged)) throw _Incomplete();
    await _replaceFile(merged, target);
    await _verifyMp4(target, total);
  }

  Future<void> _replaceFile(File source, File target) async {
    try {
      if (await target.exists()) await target.delete();
      await source.rename(target.path);
    } on FileSystemException {
      await source.copy(target.path);
      await _deleteIfExists(source);
    }
  }

  Future<void> _deleteRangeParts(Directory folder) async {
    for (int index = 0; index < 64; index++) {
      await _deleteIfExists(File('${folder.path}/video.part.$index'));
    }
  }

  Future<void> _deleteStaleRangeParts(Directory folder, int keep) async {
    for (int index = keep; index < 64; index++) {
      await _deleteIfExists(File('${folder.path}/video.part.$index'));
    }
  }

  Future<void> _deleteIfExists(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on Object {
      // A file held by the system is cleaned on the next pass.
    }
  }

  // ------------------------------------------------------------------ hls

  Future<void> _downloadHls(
    ResolvedStream stream,
    DownloadItem item,
    CancelToken token,
  ) async {
    final Uri source = Uri.parse(stream.url);
    String text = await _text(source, stream.headers, token);
    Uri base = source;
    String quality = stream.quality;

    if (text.contains('#EXT-X-STREAM-INF')) {
      final List<HlsVariant> variants = parseHlsVariants(text, source);
      final HlsVariant? variant = pickHlsVariant(
        variants,
        item.height > 0 ? item.height : _prefs.quality.height,
      );
      if (variant == null) throw _Unsupported();
      base = variant.uri;
      text = await _text(base, stream.headers, token);
      if (variant.height > 0) quality = '${variant.height}p';
    }

    final HlsMedia media = parseHlsMedia(text, base);
    if (!media.isSupported) throw _Unsupported();

    final Directory folder = _store.folderFor(item.id);
    await folder.create(recursive: true);

    // A resumed folder is continued only when it holds the same segment list;
    // a different rendition starts clean instead of mixing two episodes.
    final String signature = hlsPlaylistSignature(
      media.segments,
      media.initSegment,
    );
    final File stamp = File('${folder.path}/segments.sig');
    String? recorded;
    try {
      if (await stamp.exists()) recorded = await stamp.readAsString();
    } on Object {
      recorded = null;
    }
    final DownloadItem current = _find(item.id) ?? item;
    final int count = media.segments.length;
    final bool fileChanged = _etagChanged(current, stream);
    final bool metadataMatches =
        !fileChanged &&
        recorded?.trim() == signature &&
        current.playlistSignature == signature &&
        current.segmentCount == count &&
        current.completedSegments.isNotEmpty;
    if (!metadataMatches) {
      final bool changed = fileChanged && current.downloadedBytes > 0;
      // Old or foreign files may contain truncated segments from an earlier
      // engine; they are discarded only for this file, never the whole queue.
      await _wipeFolder(folder);
      try {
        await stamp.writeAsString(signature, flush: true);
      } on Object {
        // Without the stamp the next start simply begins from the top.
      }
      _mutate(
        item.id,
        (DownloadItem value) => value.copyWith(
          playlistSignature: signature,
          segmentCount: count,
          completedSegments: const <int>[],
          segmentBytes: 0,
          downloadedBytes: 0,
          progress: 0,
          totalBytes: 0,
          payloadComplete: false,
          etag: stream.etag.isNotEmpty ? stream.etag : value.etag,
        ),
        persist: true,
      );
      await _saveNow(item.id);
      if (changed) _notifyChanged(item);
    } else if (stream.etag.isNotEmpty && current.etag != stream.etag) {
      _mutate(
        item.id,
        (DownloadItem value) => value.copyWith(etag: stream.etag),
        persist: true,
      );
    }
    await _deleteTmpFiles(folder);

    final List<String> keyFiles = <String>[];
    for (int index = 0; index < media.keys.length; index++) {
      if (token.isCancelled) throw _Cancelled();
      final String name = 'key_$index.bin';
      final File keyFile = File('${folder.path}/$name');
      keyFiles.add(name);
      // A key already on disk is reused; the segments point at it by name.
      if (await keyFile.exists() && await keyFile.length() > 0) continue;
      await _file(media.keys[index].uri, keyFile, stream.headers, token);
    }

    String? initFile;
    if (media.initSegment != null) {
      initFile = 'init.mp4';
      final File init = File('${folder.path}/$initFile');
      if (!(await init.exists() && await init.length() > 0)) {
        await _file(media.initSegment!, init, stream.headers, token);
      }
    }

    final DownloadItem persisted = _find(item.id) ?? item;
    final Set<int> doneSet = <int>{
      for (final int index in persisted.completedSegments)
        if (index >= 0 && index < count) index,
    };
    final Map<int, int> sizes = <int, int>{};
    for (int index = 0; index < count; index++) {
      final File file = File('${folder.path}/${hlsSegmentName(index)}');
      if (doneSet.contains(index) &&
          await file.exists() &&
          await file.length() > 0) {
        sizes[index] = await file.length();
      } else {
        doneSet.remove(index);
        await _deleteIfExists(file);
      }
    }
    // Final-named files without a persisted completion record are not trusted.
    for (int index = 0; index < count; index++) {
      if (!doneSet.contains(index)) {
        await _deleteIfExists(File('${folder.path}/${hlsSegmentName(index)}'));
      }
    }
    int bytes = sizes.values.fold<int>(0, (int sum, int value) => sum + value);
    await _saveHlsState(item.id, doneSet, count, bytes, signature);

    final List<String> names = List<String>.filled(count, '');
    for (int index = 0; index < count; index++) {
      if (doneSet.contains(index)) names[index] = hlsSegmentName(index);
    }

    final _TransferAbort abort = _TransferAbort();
    final Stopwatch clock = Stopwatch()..start();
    final _RateLimiter limiter = _RateLimiter(() => _bytesPerSecond(_prefs));
    int next = 0;

    Future<void> worker() async {
      while (true) {
        if (abort.stopped) throw _Aborted();
        final int slot = next++;
        if (slot >= count) return;
        if (token.isCancelled) throw _Cancelled();
        if (names[slot].isNotEmpty) continue;
        final String name = hlsSegmentName(slot);
        final int size = await _file(
          media.segments[slot],
          File('${folder.path}/$name'),
          stream.headers,
          token,
          limiter: limiter,
          abort: abort,
        );
        names[slot] = name;
        doneSet.add(slot);
        sizes[slot] = size;
        bytes += size;
        await _saveHlsState(item.id, doneSet, count, bytes, signature);
        final Duration now = clock.elapsed;
        _progress(
          item: item,
          fraction: count == 0 ? 0 : doneSet.length / count,
          downloaded: bytes,
          total: 0,
          speed: (bytes / math.max(1, now.inMicroseconds) * 1000000).round(),
          quality: quality,
        );
      }
    }

    Object? firstError;
    StackTrace? firstStack;
    final List<Future<void>> workers = <Future<void>>[];
    for (int index = 0; index < math.min(_segmentWorkers, count); index++) {
      workers.add(() async {
        try {
          await worker();
        } on _Aborted {
          // Stopped because a sibling failed.
        } on Object catch (error, stack) {
          if (firstError == null) {
            firstError = error;
            firstStack = stack;
          }
          abort.stopped = true;
        }
      }());
    }
    await Future.wait(workers);
    if (token.isCancelled) throw _Cancelled();
    if (firstError != null) {
      Error.throwWithStackTrace(firstError!, firstStack ?? StackTrace.current);
    }
    if (names.any((String name) => name.isEmpty)) throw _Incomplete();
    if (names.length != count) throw _Incomplete();
    _logSpeed('hls-segments', bytes, clock.elapsed, _segmentWorkers);

    // Verify segment count and size bookkeeping before merging.
    int actualBytes = 0;
    for (int index = 0; index < count; index++) {
      final File file = File('${folder.path}/${names[index]}');
      if (!await file.exists()) throw _Incomplete();
      final int size = await file.length();
      if (size <= 0) throw _Incomplete();
      actualBytes += size;
    }
    if (actualBytes != bytes) throw _Incomplete();
    if (doneSet.length != count) throw _Incomplete();

    final bool merged = await _mergeHls(
      folder: folder,
      media: media,
      names: names,
      keyFiles: keyFiles,
      initFile: initFile,
      item: item,
      quality: quality,
      segmentBytes: bytes,
    );
    if (merged) return;

    // Merging is declined for this stream: keep the self-contained playlist.
    final String playlist = buildLocalPlaylist(
      media: media,
      segmentFiles: names,
      keyFiles: keyFiles,
      initFile: initFile,
    );
    final File index = File('${folder.path}/index.m3u8');
    await index.writeAsString(playlist, flush: true);
    final int total = await _folderBytes(folder);
    await _complete(
      item,
      index.path,
      total,
      total,
      quality,
      payloadComplete: true,
    );
  }

  Future<void> _saveHlsState(
    String id,
    Set<int> doneSet,
    int count,
    int bytes,
    String signature,
  ) async {
    final DownloadItem? current = _find(id);
    if (current == null) return;
    final List<int> sorted = doneSet.toList()..sort();
    _mutate(
      id,
      (DownloadItem value) => value.copyWith(
        status: value.status == DownloadStatus.preparing
            ? DownloadStatus.downloading
            : value.status,
        completedSegments: sorted,
        segmentCount: count,
        segmentBytes: bytes,
        playlistSignature: signature,
        progress: count == 0 ? 0 : sorted.length / count,
        downloadedBytes: bytes,
        totalBytes: 0,
        payloadComplete: false,
      ),
    );
    await _saveNow(id);
  }

  /// Decrypts and concatenates the segments into one file; the platform does
  /// the work off the interface thread.
  Future<bool> _mergeHls({
    required Directory folder,
    required HlsMedia media,
    required List<String> names,
    required List<String> keyFiles,
    required String? initFile,
    required DownloadItem item,
    required String quality,
    required int segmentBytes,
  }) async {
    final String extension = initFile == null ? 'ts' : 'mp4';
    final File output = File('${folder.path}/episode.$extension');
    await _deleteIfExists(output);
    final List<HlsSegmentSource> sources = <HlsSegmentSource>[];
    for (int index = 0; index < names.length; index++) {
      final int key = index < media.keyForSegment.length
          ? media.keyForSegment[index]
          : -1;
      sources.add(
        HlsSegmentSource(
          path: '${folder.path}/${names[index]}',
          keyPath: key >= 0 && key < keyFiles.length
              ? '${folder.path}/${keyFiles[key]}'
              : null,
          iv: key >= 0 && key < media.keys.length ? media.keys[key].iv : null,
        ),
      );
    }

    final bool ok = await _mediaLibrary.mergeSegments(
      outputPath: output.path,
      segments: sources,
      initPath: initFile == null ? null : '${folder.path}/$initFile',
    );
    if (!ok || !await output.exists()) return false;

    final int size = await output.length();
    if (size <= 0) throw _Incomplete();
    int initBytes = 0;
    if (initFile != null) {
      final File init = File('${folder.path}/$initFile');
      if (await init.exists()) initBytes = await init.length();
    }
    if (media.keys.isEmpty && size != segmentBytes + initBytes) {
      throw _Incomplete();
    }
    if (extension == 'mp4' && !await _hasMp4Header(output)) {
      throw _Incomplete();
    }
    await _complete(
      item,
      output.path,
      size,
      size,
      quality,
      payloadComplete: true,
    );

    // The temporary segments, keys and playlist have no further use.
    for (final String name in <String>[
      ...names,
      ...keyFiles,
      ?initFile,
      'index.m3u8',
    ]) {
      await _deleteIfExists(File('${folder.path}/$name'));
    }
    return true;
  }

  Future<String> _text(
    Uri uri,
    Map<String, String> headers,
    CancelToken token,
  ) async {
    for (int attempt = 1; ; attempt++) {
      final Response<String> response = await _dio.get<String>(
        uri.toString(),
        options: Options(
          responseType: ResponseType.plain,
          headers: headers,
          validateStatus: (int? status) => status != null && status < 500,
        ),
        cancelToken: token,
      );
      final int status = response.statusCode ?? 0;
      if (status == 429) {
        if (attempt >= _maxAttempts) throw _Incomplete();
        await _waitRateLimited(response, attempt, token);
        continue;
      }
      if (status == 403) throw _Forbidden();
      if (_isExpiredStatus(status)) throw _LinkExpired();
      if (status >= 400) throw _Unsupported();
      final String? body = response.data;
      if (body == null || !body.contains('#EXTM3U')) {
        final String type =
            (response.headers.value(HttpHeaders.contentTypeHeader) ?? '')
                .toLowerCase();
        if (type.contains('text/html') ||
            (body != null &&
                body.trimLeft().toLowerCase().startsWith('<html'))) {
          throw _LinkExpired();
        }
        throw _Unsupported();
      }
      return body;
    }
  }

  /// Writes a segment to a temporary name, checks the received length against
  /// Content-Length when the server sent one, then renames it into place.
  Future<int> _file(
    Uri uri,
    File target,
    Map<String, String> headers,
    CancelToken token, {
    _RateLimiter? limiter,
    _TransferAbort? abort,
  }) async {
    Object? lastError;
    final File temp = File('${target.path}.tmp');
    for (int attempt = 0; attempt < _maxAttempts; attempt++) {
      try {
        final Response<ResponseBody> response = await _dio.get<ResponseBody>(
          uri.toString(),
          options: Options(
            responseType: ResponseType.stream,
            headers: headers,
            validateStatus: (int? status) => status != null && status < 500,
          ),
          cancelToken: token,
        );
        final int status = response.statusCode ?? 0;
        if (status == 429) {
          await _closeStream(response.data?.stream);
          if (attempt + 1 >= _maxAttempts) throw _Incomplete();
          await _waitRateLimited(response, attempt + 1, token);
          continue;
        }
        if (status == 403) {
          await _closeStream(response.data?.stream);
          throw _Forbidden();
        }
        if (_isExpiredStatus(status)) {
          await _closeStream(response.data?.stream);
          throw _LinkExpired();
        }
        if (status >= 400) {
          await _closeStream(response.data?.stream);
          throw _Incomplete();
        }
        final String contentType =
            (response.headers.value(HttpHeaders.contentTypeHeader) ?? '')
                .toLowerCase();
        if (contentType.contains('text/html')) {
          await _closeStream(response.data?.stream);
          throw _LinkExpired();
        }
        final int? expected = int.tryParse(
          response.headers.value(HttpHeaders.contentLengthHeader) ?? '',
        );
        final IOSink sink = temp.openWrite(mode: FileMode.write);
        int written = 0;
        try {
          await for (final List<int> chunk in response.data!.stream) {
            if (token.isCancelled) throw _Cancelled();
            if (abort?.stopped ?? false) throw _Aborted();
            sink.add(chunk);
            written += chunk.length;
            if (limiter != null) await limiter.account(chunk.length);
          }
          await sink.flush();
        } finally {
          await sink.close();
        }
        if (token.isCancelled) throw _Cancelled();
        if (expected != null && written != expected) throw _Incomplete();
        if (written <= 0) throw _Incomplete();
        await _replaceFile(temp, target);
        return written;
      } on _Cancelled {
        await _deleteIfExists(temp);
        rethrow;
      } on _LinkExpired {
        await _deleteIfExists(temp);
        rethrow;
      } on _Forbidden {
        await _deleteIfExists(temp);
        rethrow;
      } on _Aborted {
        await _deleteIfExists(temp);
        rethrow;
      } on Object catch (error) {
        await _deleteIfExists(temp);
        lastError = error;
        if (token.isCancelled) throw _Cancelled();
        if (abort?.stopped ?? false) throw _Aborted();
        await Future<void>.delayed(Duration(milliseconds: 300 * (attempt + 1)));
      }
    }
    throw lastError ?? _Incomplete();
  }

  Future<void> _wipeFolder(Directory folder) async {
    try {
      await for (final FileSystemEntity entity in folder.list()) {
        try {
          await entity.delete(recursive: true);
        } on Object {
          // A file held by the previous attempt is replaced later.
        }
      }
    } on Object {
      // An empty or vanished folder needs no cleanup.
    }
  }

  Future<void> _deleteTmpFiles(Directory folder) async {
    try {
      await for (final FileSystemEntity entity in folder.list()) {
        if (entity is! File) continue;
        if (entity.path.endsWith('.tmp')) {
          await _deleteIfExists(entity);
        }
      }
    } on Object {
      // Nothing to clean.
    }
  }

  Future<int> _folderBytes(Directory folder) async {
    int total = 0;
    await for (final FileSystemEntity entity in folder.list(recursive: true)) {
      if (entity is File) {
        try {
          total += await entity.length();
        } on Object {
          // A file removed mid-walk contributes nothing.
        }
      }
    }
    return total;
  }

  int _bytesPerSecond(DownloadPreferences prefs) {
    if (prefs.maxSpeedMbps <= 0) return 0;
    return (prefs.maxSpeedMbps * 1024 * 1024 / 8).round();
  }

  void _progress({
    required DownloadItem item,
    required double fraction,
    required int downloaded,
    required int total,
    required int speed,
    required String quality,
    List<DownloadRange>? ranges,
  }) {
    final DateTime now = DateTime.now();
    final DateTime? last = _lastProgress[item.id];
    if (last != null && now.difference(last) < _progressInterval) return;
    _lastProgress[item.id] = now;

    final DownloadItem? current = _find(item.id);
    if (current == null ||
        (current.status != DownloadStatus.downloading &&
            current.status != DownloadStatus.preparing)) {
      return;
    }

    _mutate(
      item.id,
      (DownloadItem value) => value.copyWith(
        status: DownloadStatus.downloading,
        progress: fraction.clamp(0, 1),
        downloadedBytes: downloaded,
        totalBytes: total > 0 ? total : value.totalBytes,
        speed: speed,
        quality: quality,
        ranges: ranges,
      ),
    );

    // Near the end, warm the next queued task's link so it starts at once.
    if (fraction >= 0.85 ||
        (total > 0 && total - downloaded <= 8 * 1024 * 1024)) {
      _prefetchNextFor(item.id);
    }

    if (!_prefs.notifications) return;
    final DateTime? lastNotify = _lastNotify[item.id];
    if (lastNotify != null && now.difference(lastNotify) < _notifyInterval) {
      return;
    }
    _lastNotify[item.id] = now;
    final AppLocalizations l10n = _localize();
    final int percent = (fraction * 100).clamp(0, 100).round();
    final int remainingBytes = (total - downloaded).clamp(0, total);
    final String? eta = speed > 0 && remainingBytes > 0
        ? l10n.downloadEtaMinutes(
            (remainingBytes / speed / 60).ceil().clamp(1, 999),
          )
        : null;
    unawaited(
      _notifications.progress(
        downloadId: item.id,
        title: item.anime.title,
        body: <String>[_episodeLabel(item), '$percent%', ?eta].join(' • '),
        percent: percent,
        coverUrl: item.anime.coverUrl,
        pauseLabel: l10n.downloadPause,
        cancelLabel: l10n.downloadCancel,
      ),
    );
    _summarize(l10n);
  }

  /// For two or more running downloads, one grouped line under the rest.
  void _summarize(AppLocalizations l10n) {
    final List<DownloadItem> active = <DownloadItem>[
      for (final DownloadItem item in items)
        if (item.status.isActive) item,
    ];
    if (active.length < 2) {
      unawaited(
        NotificationService.instance.cancelDownload(
          AppNotificationTokens.summaryId,
        ),
      );
      return;
    }
    final int average = active.isEmpty
        ? 0
        : (active.fold<double>(
                    0,
                    (double sum, DownloadItem item) => sum + item.progress,
                  ) /
                  active.length *
                  100)
              .round();
    unawaited(
      _notifications.summary(
        title: l10n.downloadsRunningTitle(active.length),
        lines: <String>[
          for (final DownloadItem item in active.take(5))
            '${item.anime.title} • ${(item.progress * 100).clamp(0, 100).round()}%',
        ],
        percent: average,
      ),
    );
  }

  /// «الحلقة 7» for a series, a popcorn for a film.
  String _episodeLabel(DownloadItem item) {
    if (item.anime.type == AnimeType.movie) return '🍿';
    return _localize().episodeBadge(item.episodeNumber);
  }

  Future<void> _complete(
    DownloadItem item,
    String path,
    int downloaded,
    int total,
    String quality, {
    required bool payloadComplete,
  }) async {
    DownloadItem? current = _find(item.id);
    if (current == null ||
        (current.status != DownloadStatus.downloading &&
            current.status != DownloadStatus.preparing)) {
      // A pause, cancel or network transition landed during the last merge.
      return;
    }
    // Verify the finished payload on disk before marking it complete.
    if (payloadComplete &&
        (path.endsWith('.mp4') || path.endsWith('.ts'))) {
      final File finished = File(path);
      if (!await finished.exists() ||
          (total > 0 && await finished.length() != total)) {
        throw _Incomplete();
      }
    }

    String localPath = path;
    String? sharedUri;
    if (_prefs.showInGallery) {
      final LibraryFile? published = await _publishToLibrary(current, path);
      if (published != null) {
        sharedUri = published.uri;
        if (published.path.isNotEmpty) localPath = published.path;
      }
    }
    current = _find(item.id);
    if (current == null ||
        (current.status != DownloadStatus.downloading &&
            current.status != DownloadStatus.preparing)) {
      return;
    }

    await _store.put(
      current.copyWith(
        status: DownloadStatus.completed,
        progress: 1,
        speed: 0,
        downloadedBytes: downloaded,
        totalBytes: total,
        localPath: localPath,
        sharedUri: sharedUri,
        quality: quality,
        failure: null,
        clearFailure: true,
        payloadComplete: payloadComplete,
      ),
    );
    _syncBackground();
    _lastProgress.remove(item.id);
    DiagnosticsLog.instance.event(
      'download',
      'completed ${item.id} bytes=$total',
    );
    await _notifications.clear(item.id);
    final AppLocalizations l10n = _localize();
    final String route = '/watch/${item.episodeRef.opaque}?offline=1';
    if (_prefs.notifications) {
      unawaited(
        _notifications.completed(
          downloadId: item.id,
          title: item.anime.title,
          body: l10n.downloadCompletedNotification(item.episodeNumber),
          coverUrl: item.anime.coverUrl,
          // Tapping it opens the episode itself, from the local file.
          route: route,
        ),
      );
    }
  }

  /// Copies the finished file into `Movies/Anilord/<title>/` and returns its
  /// address. The app copy is removed afterwards so exactly one playable file
  /// exists, and the player opens that same file for offline viewing.
  Future<LibraryFile?> _publishToLibrary(DownloadItem item, String path) async {
    try {
      if (!await _mediaLibrary.requestAccess()) {
        return null;
      }

      final String extension = path.toLowerCase().endsWith('.ts')
          ? 'ts'
          : 'mp4';
      final bool isMovie = item.anime.type == AnimeType.movie;
      final String? customName = item.fileName;
      final String displayName = customName == null || customName.trim().isEmpty
          ? libraryDisplayName(
              title: item.anime.title,
              episodeNumber: item.episodeNumber,
              isMovie: isMovie,
              extension: extension,
            )
          : '${sanitizeLibraryName(customName)}.$extension';
      final String title = isMovie
          ? '${item.anime.title} 🍿'
          : '${item.anime.title} ${item.episodeNumber}';
      final LibraryFile? published = await _mediaLibrary.publish(
        path: path,
        displayName: displayName,
        title: title,
        mimeType: extension == 'ts' ? 'video/mp2t' : 'video/mp4',
        album: sanitizeLibraryName(item.anime.title),
      );
      if (published == null) return null;
      // Without a readable path the app copy stays as the playable file.
      if (published.path.isEmpty) return published;

      final File local = File(path);
      try {
        if (await local.exists()) await local.delete();
      } on Object {
        // The shared copy is playable even when the old file stays behind.
      }
      return published;
    } on Object catch (error) {
      _log('publish', error);
      return null;
    }
  }

  void _notifyFailed(String body, {DownloadItem? item}) {
    final AppLocalizations l10n = _localize();
    if (item != null && _prefs.notifications) {
      unawaited(
        _notifications.failed(
          downloadId: item.id,
          title: item.anime.title,
          body: body,
          coverUrl: item.anime.coverUrl,
          retryLabel: l10n.downloadRetry,
          cancelLabel: l10n.downloadCancel,
        ),
      );
      return;
    }
    unawaited(
      _notifications.completed(
        downloadId: item?.id ?? '',
        title: item?.anime.title ?? l10n.downloadsTitle,
        body: body,
        coverUrl: item?.anime.coverUrl ?? '',
        route: '/downloads',
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _connectivity?.cancel();
    for (final CancelToken token in _tokens.values) {
      token.cancel();
    }
    _tokens.clear();
    _store.dispose();
  }

  static void _log(String step, Object error) {
    if (!kDebugMode) return;
    debugPrint('[download:$step] ${error.runtimeType}');
  }

  /// Debug-only throughput line, used for the speed measurements.
  static void _logSpeed(
    String label,
    int bytes,
    Duration elapsed,
    int connections,
  ) {
    if (!kDebugMode) return;
    final double seconds = elapsed.inMilliseconds / 1000;
    if (seconds <= 0 || bytes <= 0) return;
    final double mbps = bytes / 1024 / 1024 / seconds;
    debugPrint(
      '[download] $label ${mbps.toStringAsFixed(2)} MB/s '
      '($bytes bytes, ${seconds.toStringAsFixed(1)}s, '
      '$connections connections)',
    );
  }
}

/// A simple token-bucket style limiter: it waits whenever the transfer runs
/// ahead of the configured bytes per second.
class _RateLimiter {
  _RateLimiter(this._bytesPerSecond);

  final int Function() _bytesPerSecond;
  final Stopwatch _clock = Stopwatch();
  int _bytes = 0;

  Future<void> account(int chunk) async {
    // Read on every chunk so a new limit applies to running transfers too.
    final int bytesPerSecond = _bytesPerSecond();
    if (bytesPerSecond <= 0) return;
    if (!_clock.isRunning) {
      _clock.start();
      _bytes = 0;
    }
    _bytes += chunk;
    final int expected = (_bytes / bytesPerSecond * 1000000).round();
    final int ahead = expected - _clock.elapsedMicroseconds;
    if (ahead > 5000) {
      await Future<void>.delayed(Duration(microseconds: ahead));
    }
  }
}
