/// The viewing data a user can clear from the account and every device.
enum ViewingDataKind { library, progress, stats }

extension ViewingDataKindX on ViewingDataKind {
  /// The cloud collection name, also the sync collection name.
  String get collection => name;

  /// The field in `users/{uid}/meta/wipes` that stores the wipe time.
  String get wipeField => '${name}At';

  /// The local Hive box that holds this kind on the device.
  String get box => switch (this) {
    ViewingDataKind.library => 'library_entries',
    ViewingDataKind.progress => 'watch_progress',
    ViewingDataKind.stats => 'watch_stats',
  };
}
