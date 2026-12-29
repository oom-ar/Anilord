import 'dart:convert';
import 'dart:io';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:anilord/core/updates/update_download.dart';
import 'package:anilord/core/updates/update_logic.dart';
import 'package:anilord/features/notifications/data/notification_service.dart';
import 'package:anilord/features/settings/data/app_update_service.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FlakyTransport implements UpdateDownloadTransport {
  _FlakyTransport(this.payload);

  final List<int> payload;
  int calls = 0;

  @override
  Future<void> fetch({
    required String url,
    required File part,
    required CancelToken cancel,
    required void Function(int received, int total) onProgress,
  }) async {
    calls++;
    final int existing = await part.exists() ? await part.length() : 0;
    onProgress(existing, payload.length);
    if (calls == 1) {
      // First attempt: write half the file, then the connection drops.
      final int stop = payload.length ~/ 2;
      await part.writeAsBytes(payload.sublist(0, stop), mode: FileMode.append);
      onProgress(stop, payload.length);
      throw const SocketException('connection dropped');
    }
    // Retry: continue from what is already on disk (Range resume).
    await part.writeAsBytes(
      payload.sublist(existing),
      mode: FileMode.append,
    );
    onProgress(payload.length, payload.length);
  }
}


void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('version comparison', () {
    test('0.6 and 0.6.0 are equal, 0.10.0 is newer than 0.9.0', () {
      expect(compareAppVersions('0.6', '0.6.0'), 0);
      expect(compareAppVersions('v0.6.0', '0.6.0'), 0);
      expect(compareAppVersions('0.6.0+16', '0.6.0'), 0);
      expect(compareAppVersions('0.10.0', '0.9.0'), greaterThan(0));
      expect(compareAppVersions('0.6.0', '0.6.1'), lessThan(0));
    });

    test('isNewer is strict and ignores build numbers', () {
      expect(isNewerVersion('0.6', '0.6.0'), isFalse);
      expect(isNewerVersion('0.6.1', '0.6.0+16'), isTrue);
      expect(isNewerVersion('0.5.9', '0.6.0'), isFalse);
    });

    test('evaluateUpdateCheck reports the three outcomes', () {
      expect(
        evaluateUpdateCheck(
          failed: true,
          currentVersion: '0.6.0',
          latestVersion: '0.7.0',
        ),
        UpdateCheckOutcome.failed,
      );
      expect(
        evaluateUpdateCheck(
          failed: false,
          currentVersion: '0.6.0',
          latestVersion: '0.6.0',
        ),
        UpdateCheckOutcome.upToDate,
      );
      expect(
        evaluateUpdateCheck(
          failed: false,
          currentVersion: '0.6.0',
          latestVersion: '0.7.0',
        ),
        UpdateCheckOutcome.updateAvailable,
      );
      expect(
        evaluateUpdateCheck(
          failed: false,
          currentVersion: '0.6.0',
          latestVersion: null,
        ),
        UpdateCheckOutcome.failed,
      );
    });
  });

  group('release notes', () {
    test('splits Arabic notes into new and fixes', () {
      const String body = '## جديد\n- إشعارات أذكى\n- تحديث داخل التطبيق\n'
          '## إصلاحات\n- إصلاح التنزيل\n';
      final ReleaseNotes notes = parseReleaseNotes(body);
      expect(notes.newItems, <String>['إشعارات أذكى', 'تحديث داخل التطبيق']);
      expect(notes.fixItems, <String>['إصلاح التنزيل']);
    });

    test('splits English notes and drops checksum lines', () {
      const String body = "### What's new\n* In-app updates\n"
          '### Fixes\n* Download resume\n'
          'SHA-256 Anilord-v0.6.apk: '
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\n';
      final ReleaseNotes notes = parseReleaseNotes(body);
      expect(notes.newItems, <String>['In-app updates']);
      expect(notes.fixItems, <String>['Download resume']);
    });
  });

  group('notification duplicates and reminders', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      NotificationService.instance.debugConfigure(ready: false);
      await NotificationService.instance.cancelUpdateNotifications();
    });

    test('the same release is not re-notified before three hours', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'flutter.notificationsEnabled': true,
      });
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List<int> shownIds = <int>[];
      NotificationService.instance.debugConfigure(
        ready: true,
        enabled: true,
        show:
            ({
              required int id,
              String? title,
              String? body,
              String? payload,
              required NotificationDetails notificationDetails,
            }) async {
              shownIds.add(id);
            },
      );
      const AppRelease release = AppRelease(
        version: '0.7.0',
        notes: '',
        assets: <AppAsset>[],
      );
      final DateTime start = DateTime(2026, 12, 29, 10);
      await announceUpdateIfDue(
        prefs: prefs,
        installedVersion: '0.6.0',
        release: release,
        now: start,
      );
      expect(shownIds, <int>[NotificationService.updateNotificationId]);

      // Ten minutes later: same release, same id, no second card.
      await announceUpdateIfDue(
        prefs: prefs,
        installedVersion: '0.6.0',
        release: release,
        now: start.add(const Duration(minutes: 10)),
      );
      expect(shownIds.length, 1);

      // Three hours later: the reminder replaces the same notification id.
      await announceUpdateIfDue(
        prefs: prefs,
        installedVersion: '0.6.0',
        release: release,
        now: start.add(const Duration(hours: 3, minutes: 1)),
      );
      expect(shownIds.length, 2);
      expect(shownIds.toSet(), <int>{NotificationService.updateNotificationId});

      // Off switch stops the reminder.
      await prefs.setString(
        StorageKeys.notificationPreferences,
        jsonEncode(<String, Object?>{
          'newEpisodes': true,
          'libraryAlerts': true,
          'updateReminders': false,
        }),
      );
      await announceUpdateIfDue(
        prefs: prefs,
        installedVersion: '0.6.0',
        release: release,
        now: start.add(const Duration(hours: 7)),
      );
      expect(shownIds.length, 2);
    });

    test('reminder interval is three hours', () {
      final DateTime now = DateTime(2026, 12, 29, 10);
      expect(isUpdateReminderDue(lastNotifiedAt: null, now: now), isTrue);
      expect(
        isUpdateReminderDue(
          lastNotifiedAt: now.subtract(const Duration(hours: 2)),
          now: now,
        ),
        isFalse,
      );
      expect(
        isUpdateReminderDue(
          lastNotifiedAt: now.subtract(const Duration(hours: 3)),
          now: now,
        ),
        isTrue,
      );
    });

    test('an installed build stops the reminder state', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(StorageKeys.updateReminderVersion, '0.7.0');
      await prefs.setInt(
        StorageKeys.updateReminderAt,
        DateTime(2026, 12, 29).millisecondsSinceEpoch,
      );
      await announceUpdateIfDue(
        prefs: prefs,
        installedVersion: '0.7.0',
        release: const AppRelease(
          version: '0.7.0',
          notes: '',
          assets: <AppAsset>[],
        ),
      );
      expect(prefs.getString(StorageKeys.updateReminderVersion), isNull);
      expect(prefs.getInt(StorageKeys.updateReminderAt), isNull);
    });
  });

  group('green dot', () {
    test('shows for a newer release and hides for the installed one', () {
      expect(
        shouldShowUpdateDot(
          currentVersion: '0.6.0',
          latestVersion: '0.7.0',
          dismissedVersion: null,
        ),
        isTrue,
      );
      expect(
        shouldShowUpdateDot(
          currentVersion: '0.6.0',
          latestVersion: '0.6.0',
          dismissedVersion: null,
        ),
        isFalse,
      );
    });

    test('opening settings hides it until a newer release appears', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageKeys.updateLatestVersion: '0.7.0',
      });
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        shouldShowUpdateDot(
          currentVersion: '0.6.0',
          latestVersion: prefs.getString(StorageKeys.updateLatestVersion),
          dismissedVersion: prefs.getString(
            StorageKeys.updateDotDismissedVersion,
          ),
        ),
        isTrue,
      );
      await markSettingsUpdateSeen(prefs);
      expect(
        shouldShowUpdateDot(
          currentVersion: '0.6.0',
          latestVersion: prefs.getString(StorageKeys.updateLatestVersion),
          dismissedVersion: prefs.getString(
            StorageKeys.updateDotDismissedVersion,
          ),
        ),
        isFalse,
      );
      await prefs.setString(StorageKeys.updateLatestVersion, '0.8.0');
      expect(
        shouldShowUpdateDot(
          currentVersion: '0.6.0',
          latestVersion: prefs.getString(StorageKeys.updateLatestVersion),
          dismissedVersion: prefs.getString(
            StorageKeys.updateDotDismissedVersion,
          ),
        ),
        isTrue,
      );
    });

    test('the settings row stays highlighted until the install', () {
      expect(
        shouldHighlightUpdateRow(
          currentVersion: '0.6.0',
          latestVersion: '0.6.0',
        ),
        isFalse,
      );
      expect(
        shouldHighlightUpdateRow(
          currentVersion: '0.6.0',
          latestVersion: '0.6.1',
        ),
        isTrue,
      );
    });
  });

  group('new badge and what is new', () {
    test('first install records a baseline without a badge', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final bool updated = await recordOpenForVersion(
        prefs: prefs,
        currentVersion: '0.6.0',
        now: DateTime(2026, 12, 29, 10),
      );
      expect(updated, isFalse);
      expect(
        shouldShowNewBadge(
          prefs: prefs,
          currentVersion: '0.6.0',
          now: DateTime(2026, 12, 29, 11),
        ),
        isFalse,
      );
    });

    test('badge lasts twelve hours from the first open after update', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        StorageKeys.updateLastRunVersion: '0.5.0',
      });
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final DateTime firstOpen = DateTime(2026, 12, 29, 10);
      final bool updated = await recordOpenForVersion(
        prefs: prefs,
        currentVersion: '0.6.0',
        now: firstOpen,
      );
      expect(updated, isTrue);
      expect(prefs.getBool(StorageKeys.updateWhatsNewPending), isTrue);
      expect(
        shouldShowNewBadge(
          prefs: prefs,
          currentVersion: '0.6.0',
          now: firstOpen.add(const Duration(hours: 11, minutes: 59)),
        ),
        isTrue,
      );
      expect(
        shouldShowNewBadge(
          prefs: prefs,
          currentVersion: '0.6.0',
          now: firstOpen.add(const Duration(hours: 12)),
        ),
        isFalse,
      );
      // A second open in the same version keeps the original start time.
      await recordOpenForVersion(
        prefs: prefs,
        currentVersion: '0.6.0',
        now: firstOpen.add(const Duration(hours: 5)),
      );
      expect(
        shouldShowNewBadge(
          prefs: prefs,
          currentVersion: '0.6.0',
          now: firstOpen.add(const Duration(hours: 11)),
        ),
        isTrue,
      );
    });

    test('badge is hidden at exactly twelve hours', () {
      final DateTime start = DateTime(2026, 12, 29, 10);
      expect(
        isNewBadgeVisible(startedAt: start, now: start),
        isTrue,
      );
      expect(
        isNewBadgeVisible(
          startedAt: start,
          now: start.add(const Duration(hours: 11, minutes: 59)),
        ),
        isTrue,
      );
      expect(
        isNewBadgeVisible(
          startedAt: start,
          now: start.add(const Duration(hours: 12)),
        ),
        isFalse,
      );
    });
  });

  group('release cache', () {
    AppRelease release(String version, String notes) =>
        AppRelease(version: version, notes: notes, assets: const <AppAsset>[]);

    test('never goes back to an older release', () {
      final List<AppRelease> cached = <AppRelease>[
        release('0.6.0', 'new notes'),
        release('0.5.0', 'old notes'),
      ];
      final List<AppRelease> merged = mergeReleaseCache(cached, <AppRelease>[
        release('0.5.0', 'older fetch'),
        release('0.4.0', 'even older'),
      ]);
      expect(
        merged.map((AppRelease r) => r.version).toList(),
        <String>['0.6.0', '0.5.0', '0.4.0'],
      );
      expect(merged.first.notes, 'new notes');
      expect(merged[1].notes, 'old notes');
    });

    test('cached releases survive a restart and parse back', () {
      final List<AppRelease> cached = <AppRelease>[
        AppRelease(
          version: '0.6.0',
          notes: '## جديد\n- شيء',
          pageUrl: 'https://example.com',
          publishedAt: DateTime(2026, 12, 29),
          assets: const <AppAsset>[
            AppAsset(
              name: 'Anilord-v0.6.0-arm64-v8a.apk',
              url: 'https://example.com/a.apk',
              size: 10,
              digest: 'sha256:abc',
            ),
          ],
        ),
      ];
      final String encoded = AppUpdateService.encodeReleases(cached);
      final List<AppRelease> parsed =
          AppUpdateService.parseCachedReleases(encoded);
      expect(parsed.length, 1);
      expect(parsed.first.version, '0.6.0');
      expect(parsed.first.assets.first.digest, 'sha256:abc');
      expect(parsed.first.publishedAt, DateTime(2026, 12, 29));
    });
  });

  group('APK asset selection and checksums', () {
    test('sha256 comes from the asset digest or the notes table', () {
      const String hash =
          'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
      const AppRelease release = AppRelease(
        version: '0.6.0',
        notes: 'SHA-256 Anilord-v0.6.0-universal.apk: $hash',
        assets: <AppAsset>[
          AppAsset(
            name: 'Anilord-v0.6.0-arm64-v8a.apk',
            url: 'https://example.com/arm64.apk',
            size: 100,
            digest:
                'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          ),
          AppAsset(
            name: 'Anilord-v0.6.0-universal.apk',
            url: 'https://example.com/universal.apk',
            size: 200,
          ),
        ],
      );
      const String a64 =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      expect(release.sha256For(release.assets[0]), a64);
      expect(release.sha256For(release.assets[1]), hash);
      // The URL always points at a published APK; on a host without an
      // Android ABI the universal build is chosen.
      expect(AppUpdateService.apkUrl(release), contains('.apk'));
    });

    test('verifyApkBytes checks size and hash before install', () {
      const String hash =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      expect(
        verifyApkBytes(
          actualSize: 100,
          expectedSize: 100,
          expectedSha256: hash,
          actualSha256: hash,
        ).ok,
        isTrue,
      );
      expect(
        verifyApkBytes(
          actualSize: 99,
          expectedSize: 100,
          expectedSha256: hash,
          actualSha256: hash,
        ).reason,
        ApkVerificationFailure.size,
      );
      expect(
        verifyApkBytes(
          actualSize: 100,
          expectedSize: 100,
          expectedSha256: hash,
          actualSha256: 'b' * 64,
        ).reason,
        ApkVerificationFailure.sha256,
      );
      expect(
        verifyApkBytes(
          actualSize: 100,
          expectedSize: 100,
          expectedSha256: null,
          actualSha256: null,
        ).ok,
        isTrue,
      );
    });
  });

  group('update download failure, retry and resume', () {
    late Directory temp;
    late SharedPreferences prefs;

    final List<int> payload = List<int>.generate(120, (int i) => i % 251);
    final String payloadHash = sha256.convert(payload).toString();

    AppRelease releaseForTest() => AppRelease(
      version: '0.7.0',
      notes: '',
      assets: <AppAsset>[
        AppAsset(
          name: 'Anilord-v0.7.0-arm64-v8a.apk',
          url: 'https://example.com/app.apk',
          size: 120,
          digest: 'sha256:$payloadHash',
        ),
      ],
    );

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      temp = await Directory.systemTemp.createTemp('anilord_update_test');
      UpdateDownloadManager.instance.debugReset();
      NotificationService.instance.debugConfigure(ready: false);
    });

    tearDown(() async {
      UpdateDownloadManager.instance.debugReset();
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    test('a failed download keeps its partial file and retry resumes it',
        () async {
      final _FlakyTransport transport = _FlakyTransport(payload);
      int verifyCalls = 0;
      UpdateDownloadManager.instance.configureForTest(
        preferences: prefs,
        directory: temp,
        transport: transport,
        verifier: (
          File file, {
          required int expectedSize,
          required String expectedSha256,
        }) async {
          verifyCalls++;
          final int size = await file.length();
          final String hash = sha256
              .convert(await file.readAsBytes())
              .toString();
          return verifyApkBytes(
            actualSize: size,
            expectedSize: expectedSize,
            expectedSha256: expectedSha256,
            actualSha256: hash,
          ).reason;
        },
      );
      final AppRelease release = releaseForTest();
      await UpdateDownloadManager.instance.start(
        release: release,
        asset: release.assets.first,
      );
      final UpdateDownloadManager manager = UpdateDownloadManager.instance;
      expect(manager.state.value.phase, UpdateDownloadPhase.failed);
      expect(manager.state.value.error, 'connection');
      final File part = File('${temp.path}/Anilord-v0.7.0-arm64-v8a.apk.part');
      expect(await part.exists(), isTrue);
      expect(await part.length(), 60);
      expect(verifyCalls, 0);

      // Retry resumes from the 60 bytes already on disk.
      await manager.retry();
      expect(transport.calls, 2);
      expect(manager.state.value.phase, UpdateDownloadPhase.readyToInstall);
      expect(manager.state.value.filePath, endsWith('.apk'));
      expect(manager.state.value.filePath, isNot(endsWith('.part')));
      expect(manager.state.value.percent, 100);
      final File apk = File(manager.state.value.filePath);
      expect(await apk.length(), 120);
      expect(await part.exists(), isFalse);
      expect(verifyCalls, 1);

      // The ready state is persisted so closing the app keeps it.
      final UpdateDownloadState restored = UpdateDownloadState.parse(
        prefs.getString(StorageKeys.updateDownloadState),
      );
      expect(restored.phase, UpdateDownloadPhase.readyToInstall);
      expect(restored.version, '0.7.0');
    });

    test('a hash mismatch fails before install and deletes the file', () async {
      UpdateDownloadManager.instance.configureForTest(
        preferences: prefs,
        directory: temp,
        transport: _FlakyTransport(payload)..calls = 1,
        verifier: (
          File file, {
          required int expectedSize,
          required String expectedSha256,
        }) async => ApkVerificationFailure.sha256,
      );
      final AppRelease release = releaseForTest();
      await UpdateDownloadManager.instance.start(
        release: release,
        asset: release.assets.first,
      );
      final UpdateDownloadManager manager = UpdateDownloadManager.instance;
      expect(manager.state.value.phase, UpdateDownloadPhase.failed);
      expect(manager.state.value.error, 'sha256');
      expect(
        File('${temp.path}/Anilord-v0.7.0-arm64-v8a.apk').existsSync(),
        isFalse,
      );
    });

    test('cancel removes the partial file and returns to idle', () async {
      final _FlakyTransport transport = _FlakyTransport(payload);
      UpdateDownloadManager.instance.configureForTest(
        preferences: prefs,
        directory: temp,
        transport: transport,
      );
      final AppRelease release = releaseForTest();
      await UpdateDownloadManager.instance.start(
        release: release,
        asset: release.assets.first,
      );
      expect(UpdateDownloadManager.instance.state.value.phase,
          UpdateDownloadPhase.failed);
      await UpdateDownloadManager.instance.cancel();
      expect(UpdateDownloadManager.instance.state.value.phase,
          UpdateDownloadPhase.idle);
      expect(
        File('${temp.path}/Anilord-v0.7.0-arm64-v8a.apk.part').existsSync(),
        isFalse,
      );
      expect(prefs.getString(StorageKeys.updateDownloadState), contains('idle'));
    });
  });
}
