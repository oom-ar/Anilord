import 'dart:convert';
import 'dart:io';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/support/cover_placeholder.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A catalogue removed in an earlier version. This file is the only place
/// that still knows the identifier; the CI guard allows it for this cleanup.
const String kRemovedSourceId = 'cartoon-tg';

/// The catalogues removed in this version.
const String kRemovedDubbedSourceId = 'cartoon-sp';
const String kRemovedToonsSourceId = 'arabic-toons';

/// Every removed catalogue identifier.
const Set<String> kRemovedSourceIds = <String>{
  kRemovedSourceId,
  kRemovedDubbedSourceId,
  kRemovedToonsSourceId,
};

/// One-time cleanup after the catalogue removals.
///
/// Purges only cached data, notification baselines and learned placeholder
/// signals that belong to the removed catalogues. Library items, watch
/// progress, continue-watching entries and download records stay untouched.
Future<void> runRemovedSourceCleanup({
  required SharedPreferences preferences,
  required Future<void> Function(String sourceId) purgeCache,
  Directory? supportDirectory,
  CoverPlaceholderDetector? placeholders,
}) async {
  await _cleanupFirstRemoval(
    preferences: preferences,
    purgeCache: purgeCache,
    supportDirectory: supportDirectory,
    placeholders: placeholders,
  );
  await _cleanupOtherRemovals(
    preferences: preferences,
    purgeCache: purgeCache,
    supportDirectory: supportDirectory,
    placeholders: placeholders,
  );
}

Future<void> _cleanupFirstRemoval({
  required SharedPreferences preferences,
  required Future<void> Function(String sourceId) purgeCache,
  Directory? supportDirectory,
  CoverPlaceholderDetector? placeholders,
}) async {
  if (preferences.getBool(StorageKeys.removedSourceCleanup) == true) {
    return;
  }
  try {
    await _purgeOne(
      preferences: preferences,
      purgeCache: purgeCache,
      supportDirectory: supportDirectory,
      placeholders: placeholders,
      sourceIds: const <String>{kRemovedSourceId},
      cacheFiles: const <String>['catalogue_tg.json'],
    );
    await preferences.setBool(StorageKeys.removedSourceCleanup, true);
  } on Object {
    // A plugin or disk failure retries on the next launch.
  }
}

Future<void> _cleanupOtherRemovals({
  required SharedPreferences preferences,
  required Future<void> Function(String sourceId) purgeCache,
  required Directory? supportDirectory,
  CoverPlaceholderDetector? placeholders,
}) async {
  if (preferences.getBool(StorageKeys.removedSourceCleanupV2) == true) {
    return;
  }
  try {
    await _purgeOne(
      preferences: preferences,
      purgeCache: purgeCache,
      supportDirectory: supportDirectory,
      placeholders: placeholders,
      sourceIds: const <String>{
        kRemovedDubbedSourceId,
        kRemovedToonsSourceId,
      },
      cacheFiles: const <String>['catalogue_sp.json'],
    );
    // The content-type choice only knew the removed catalogues.
    await preferences.remove('settings.contentKinds');
    await preferences.setBool(StorageKeys.removedSourceCleanupV2, true);
  } on Object {
    // A plugin or disk failure retries on the next launch.
  }
}

Future<void> _purgeOne({
  required SharedPreferences preferences,
  required Future<void> Function(String sourceId) purgeCache,
  required Directory? supportDirectory,
  required CoverPlaceholderDetector? placeholders,
  required Set<String> sourceIds,
  required List<String> cacheFiles,
}) async {
  for (final String sourceId in sourceIds) {
    await purgeCache(sourceId);
  }

  if (cacheFiles.isNotEmpty) {
    try {
      final Directory directory =
          supportDirectory ?? await getApplicationSupportDirectory();
      for (final String name in cacheFiles) {
        final File file = File('${directory.path}/$name');
        if (await file.exists()) await file.delete();
      }
    } on Object {
      // A missing directory or locked file only means nothing to delete.
    }
  }

  // Notification baselines and the queue refer to episodes by their opaque
  // handle; decode each one and drop only the removed catalogues' entries.
  final List<String>? seen = preferences.getStringList(
    StorageKeys.notificationSeenEpisodes,
  );
  if (seen != null) {
    final List<String> kept = <String>[
      for (final String key in seen)
        if (!_isRemovedEpisode(key, sourceIds)) key,
    ];
    if (kept.length != seen.length) {
      await preferences.setStringList(StorageKeys.notificationSeenEpisodes, kept);
    }
  }
  final List<String>? libraryIndex = preferences.getStringList(
    StorageKeys.libraryAlertIndex,
  );
  if (libraryIndex != null) {
    final List<String> kept = <String>[
      for (final String key in libraryIndex)
        if (!_isRemovedAnime(key, sourceIds)) key,
    ];
    if (kept.length != libraryIndex.length) {
      await preferences.setStringList(StorageKeys.libraryAlertIndex, kept);
    }
  }
  final String? rawQueue = preferences.getString(StorageKeys.notificationQueue);
  if (rawQueue != null && rawQueue.isNotEmpty) {
    try {
      final Object? decoded = jsonDecode(rawQueue);
      if (decoded is List) {
        final List<Object?> kept = <Object?>[];
        for (final Object? entry in decoded) {
          if (!_queueEntryIsRemoved(entry, sourceIds)) kept.add(entry);
        }
        if (kept.length != decoded.length) {
          await preferences.setString(
            StorageKeys.notificationQueue,
            jsonEncode(kept),
          );
        }
      }
    } on Object {
      // A corrupt queue is left for the worker to ignore.
    }
  }

  // Learned placeholder signals are a diagnostic cache keyed by image URL,
  // not by source; resetting clears the removed catalogues' learned entries.
  (placeholders ?? CoverPlaceholderDetector.instance).reset();
}

bool _isRemovedEpisode(String key, Set<String> sourceIds) =>
    sourceIds.contains(EpisodeRef.parse(key)?.sourceId);

bool _isRemovedAnime(String key, Set<String> sourceIds) =>
    sourceIds.contains(AnimeRef.parse(key)?.sourceId);

bool _queueEntryIsRemoved(Object? entry, Set<String> sourceIds) {
  if (entry is! Map) return false;
  final Object? alert = entry['alert'];
  if (alert is Map) {
    final Object? id = alert['episodeId'];
    if (id is String) return _isRemovedEpisode(id, sourceIds);
    final Object? work = alert['workId'];
    if (work is String) return _isRemovedAnime(work, sourceIds);
  }
  final Object? item = entry['item'];
  if (item is Map) {
    final Object? ref = item['episodeRef'];
    if (ref is Map) {
      return sourceIds.contains(ref['sourceId']);
    }
  }
  return false;
}
