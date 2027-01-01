# Sync merge rules

This document describes the rules implemented in `lib/features/sync/` and the
existing two-device tests. The stored document shapes are unchanged.

## Account scope and switching

* Local data belongs to one session scope (`SessionScope`). A different account
  on the same device wipes the previous account's local data before reading.
* A guest's local data is kept when it becomes an account; a real account's
  data is never mixed with a guest session or another account.
* First sign-in on a new device pulls with a cursor query (or a full read when
  there is no cursor), then writes the local dirty items.

## Library (including «تابع المشاهدة» list)

* Document per anime under `users/{uid}/library/{opaque}`.
* Each document carries `updatedAt` and `schemaVersion`. The newest `updatedAt`
  wins; equal timestamps fall back to the stable local/remote tie-break.
* A removal is a tombstone (`deleted: true`, `updatedAt`) instead of a hard
  delete. A tombstone is kept for 60 days (`kTombstoneTtl`) so an offline
  device cannot bring the removed entry back. Older tombstones are cleaned up
  by id in small batches.
* `library.continueHidden` is a synced setting (the hidden ids of the
  «تابع المشاهدة» shelf), merged like other settings.

## Watch progress

* Document per episode under `users/{uid}/progress/{opaque}`.
* Newest `updatedAt` wins the position (a deliberate rewind is respected).
* `isWatched` is OR-merged: once watched on either device it stays watched.
* Missing title, cover and next-episode fields fall back to the other side.
* «مسح بيانات المشاهدة» writes a wipe marker (see below); the other device
  clears its progress on the next sync and does not re-upload the old rows.

## Statistics

* Document per UTC day under `users/{uid}/stats/{dayKey}`.
* Counters are additive and merged against a stored baseline, so two devices
  watching at the same time do not double count and a new device does not
  overwrite the cloud total.
* Statistics still push on their own interval and on pause/exit/background.

## Settings and search history

* One document `users/{uid}/settings/app` with an allow-listed `values` map
  (`kSyncedSettingKeys`). Keys outside the allow-list never leave the device.
* Merge is per key: the newer document wins, and a locally changed value is
  detected by comparing its canonical JSON form with the baseline.
* `explore.recentSearches` is synced as a setting and merged to the newest ten
  entries without duplicates.

## Wipes (clear viewing data / devices)

* Wipe markers live under `users/{uid}/meta/wipes`. A marker newer than the
  local data clears that collection locally without writing the old entries
  back. Remote wipes are applied before pulls in every sync run.

## Deletion, offline, interrupted upload, quotas, clock

* **Delete on one device, edit on another**: the tombstone carries the newer
  timestamp; a newer edit after the deletion wins, an older edit loses.
* **Offline then online**: dirty items stay in the persisted coalescing outbox
  and flush when connectivity returns or on resume/manual sync.
* **Closed while uploading**: the outbox is persisted with a monotonic local
  version, so the next run re-sends only what is still unsent.
* **Clock differences**: cursor queries re-read a 2-second overlap; applying a
  document twice is idempotent. Ordering uses the document timestamps.
* **Firestore quota**: `SyncUsage` counts reads and writes per collection and
  per day. Crossing the daily budget switches to the reduced (`throttled`)
  schedule until the next day; changes still queue and push.
* **Error states**: one status value is shown to the user in Profile:
  synced, syncing, waiting for connection, failed with retry, off, or reduced
  sync. It is paired with the last sync time and the «Sync now» row. Repeated
  failure toasts are not shown.
