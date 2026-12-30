import 'package:anilord/features/sync/domain/sync_rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the account can choose to sync on this device. Every category is on
/// by default. A disabled category is neither uploaded nor downloaded; nothing
/// is deleted.
enum SyncCategory { library, progress, stats, settings, searchHistory }

const String kSyncTogglePrefix = 'sync.enabled.';

String syncToggleKey(SyncCategory category) =>
    '$kSyncTogglePrefix${category.name}';

class SyncToggles {
  const SyncToggles._();

  static bool enabled(SharedPreferences prefs, SyncCategory category) =>
      prefs.getBool(syncToggleKey(category)) ?? true;

  static Future<void> set(
    SharedPreferences prefs,
    SyncCategory category,
    bool value,
  ) => prefs.setBool(syncToggleKey(category), value);

  /// Maps a sync collection to the category switch that controls it.
  static SyncCategory? forCollection(String collection) => switch (collection) {
    'library' => SyncCategory.library,
    'progress' => SyncCategory.progress,
    'stats' => SyncCategory.stats,
    'settings' => SyncCategory.settings,
    _ => null,
  };
}

/// Removes the search history entry from [values] when that category is off,
/// so local search changes neither upload nor count as synced settings.
Map<String, Object?> settingsWithoutDisabledSearch(
  Map<String, Object?> values, {
  required bool searchEnabled,
}) {
  if (searchEnabled) return values;
  if (!values.containsKey(kRecentSearchesKey)) return values;
  return Map<String, Object?>.from(values)..remove(kRecentSearchesKey);
}

/// Keeps the cloud's search history untouched when the search category is off,
/// so pushing the other settings never erases or replaces it.
Map<String, Object?> preserveRemoteSearch(
  Map<String, Object?> merged,
  Map<String, Object?> remote, {
  required bool searchEnabled,
}) {
  if (searchEnabled) return merged;
  final Map<String, Object?> next = Map<String, Object?>.from(merged);
  if (remote.containsKey(kRecentSearchesKey)) {
    next[kRecentSearchesKey] = remote[kRecentSearchesKey];
  } else {
    next.remove(kRecentSearchesKey);
  }
  return next;
}
