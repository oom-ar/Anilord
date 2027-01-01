/// One collection's line in the hidden diagnostics report.
class SyncCollectionDiagnostics {
  const SyncCollectionDiagnostics({
    required this.name,
    required this.readsSinceStart,
    required this.writesSinceStart,
    required this.readsToday,
    required this.writesToday,
  });

  final String name;
  final int readsSinceStart;
  final int writesSinceStart;
  final int readsToday;
  final int writesToday;
}

/// Cursor age for one collection.
class SyncCursorDiagnostics {
  const SyncCursorDiagnostics({
    required this.collection,
    required this.at,
    required this.lastSyncedAt,
    required this.age,
  });

  final String collection;
  final DateTime? at;
  final DateTime? lastSyncedAt;
  final Duration? age;
}

/// A privacy-safe report for the hidden diagnostics page.
class SyncDiagnostics {
  const SyncDiagnostics({
    required this.dayKey,
    required this.readsToday,
    required this.writesToday,
    required this.collections,
    required this.cursors,
    required this.outboxSize,
    required this.attachedListeners,
    required this.lastFullReadReason,
    required this.safetyValveTriggers,
    required this.throttled,
  });

  final String dayKey;
  final int readsToday;
  final int writesToday;
  final List<SyncCollectionDiagnostics> collections;
  final List<SyncCursorDiagnostics> cursors;
  final int outboxSize;
  final List<String> attachedListeners;
  final String? lastFullReadReason;
  final int safetyValveTriggers;
  final bool throttled;
}
