import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/diagnostics/diagnostics_log.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/updates/update_logic.dart';
import 'package:anilord/features/notifications/data/notification_service.dart';
import 'package:anilord/features/notifications/domain/notification_preferences.dart';
import 'package:anilord/features/settings/data/app_update_service.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The result of asking the system to install the downloaded APK.
enum UpdateInstallResult { opened, permissionRequested, failed }

/// Moves bytes from the network into the partial APK file. Tests replace it
/// with a fake that fails, pauses or completes on demand.
abstract interface class UpdateDownloadTransport {
  Future<void> fetch({
    required String url,
    required File part,
    required CancelToken cancel,
    required void Function(int received, int total) onProgress,
  });
}

/// The production transport: resumable HTTP download with a Range header.
class DioUpdateTransport implements UpdateDownloadTransport {
  DioUpdateTransport([Dio? dio])
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(minutes: 20),
              followRedirects: true,
              headers: const <String, String>{
                'Accept': 'application/octet-stream',
              },
            ),
          );

  final Dio _dio;

  @override
  Future<void> fetch({
    required String url,
    required File part,
    required CancelToken cancel,
    required void Function(int received, int total) onProgress,
  }) async {
    final int existing = await part.exists() ? await part.length() : 0;
    final Response<ResponseBody> response = await _dio.get<ResponseBody>(
      url,
      cancelToken: cancel,
      options: Options(
        responseType: ResponseType.stream,
        followRedirects: true,
        headers: <String, Object?>{
          if (existing > 0) 'Range': 'bytes=$existing-',
        },
      ),
    );
    final int status = response.statusCode ?? 0;
    // A server that ignores the Range header sends the whole file: restart
    // from zero instead of appending a second copy.
    final bool append = existing > 0 && status == 206;
    final int offset = append ? existing : 0;
    final int totalHeader = int.tryParse(
          response.headers.value(Headers.contentLengthHeader) ?? '',
        ) ??
        -1;
    final int total = totalHeader > 0 ? totalHeader + offset : -1;
    final ResponseBody body = response.data!;
    final IOSink sink = part.openWrite(
      mode: append ? FileMode.append : FileMode.write,
    );
    int received = offset;
    try {
      await for (final List<int> chunk in body.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, total);
      }
    } finally {
      await sink.flush();
      await sink.close();
    }
  }
}

/// Checks the downloaded file before the installer sees it. Tests replace it.
typedef ApkVerifier =
    Future<ApkVerificationFailure> Function(
      File file, {
      required int expectedSize,
      required String expectedSha256,
    });

/// Owns the update download for the whole app.
///
/// The state is persisted on every meaningful change, so closing the sheet,
/// closing the app or losing the connection resumes from the partial file.
/// The download is independent of the update sheet: the sheet only observes
/// [state].
class UpdateDownloadManager {
  UpdateDownloadManager._();

  static final UpdateDownloadManager instance = UpdateDownloadManager._();

  final ValueNotifier<UpdateDownloadState> state =
      ValueNotifier<UpdateDownloadState>(const UpdateDownloadState());

  static const MethodChannel _channel = MethodChannel(
    'com.anilord.app/settings',
  );

  SharedPreferences? _prefs;
  Directory? _directory;
  UpdateDownloadTransport _transport = DioUpdateTransport();
  ApkVerifier? _verifier;
  CancelToken? _cancel;
  bool _running = false;
  _CancelIntent _intent = _CancelIntent.none;
  int _lastNotifiedPercent = -1;

  /// Optional hook fired once when a download becomes ready to install, so
  /// the app can raise the «ready» notification and update its UI.
  Future<void> Function(UpdateDownloadState state)? onReady;

  /// Optional hook fired when a download fails or is cancelled.
  Future<void> Function(UpdateDownloadState state)? onChanged;

  bool get isBusy => state.value.isActive;

  /// Clears the singleton between tests.
  @visibleForTesting
  void debugReset() {
    _prefs = null;
    _directory = null;
    _transport = DioUpdateTransport();
    _verifier = null;
    _cancel = null;
    _running = false;
    _intent = _CancelIntent.none;
    _lastNotifiedPercent = -1;
    onReady = null;
    onChanged = null;
    state.value = const UpdateDownloadState();
  }

  /// Test seam: swaps the file directory, transport and verifier.
  void configureForTest({
    required SharedPreferences preferences,
    required Directory directory,
    UpdateDownloadTransport? transport,
    ApkVerifier? verifier,
  }) {
    _prefs = preferences;
    _directory = directory;
    if (transport != null) _transport = transport;
    _verifier = verifier;
  }

  Future<void> initialize(
    SharedPreferences preferences, {
    String? installedVersion,
  }) async {
    _prefs = preferences;
    final UpdateDownloadState restored = UpdateDownloadState.parse(
      preferences.getString(StorageKeys.updateDownloadState),
    );
    state.value = restored;
    if (installedVersion != null && installedVersion.isNotEmpty) {
      await cleanupAfterUpdate(installedVersion);
    }
    // A download that was running when the app closed picks itself up again.
    if (state.value.shouldResumeOnStart &&
        state.value.url.isNotEmpty &&
        !state.value.isReady) {
      unawaited(resume());
    }
  }

  Future<Directory> _updatesDirectory() async {
    final Directory? injected = _directory;
    if (injected != null) return injected;
    final Directory support = await getApplicationSupportDirectory();
    final Directory folder = Directory('${support.path}/updates');
    if (!await folder.exists()) await folder.create(recursive: true);
    _directory = folder;
    return folder;
  }

  Future<File> _partFile(UpdateDownloadState current) async {
    final Directory folder = await _updatesDirectory();
    return File('${folder.path}/${current.fileName}.part');
  }

  Future<File> _targetFile(UpdateDownloadState current) async {
    final Directory folder = await _updatesDirectory();
    return File('${folder.path}/${current.fileName}');
  }

  Future<void> _persist() async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;
    await prefs.setString(
      StorageKeys.updateDownloadState,
      jsonEncode(state.value.toJson()),
    );
  }

  AppLocalizations get _l10n {
    final String? code = _prefs?.getString(StorageKeys.locale);
    return lookupAppLocalizations(
      code == 'en' ? const Locale('en') : const Locale('ar'),
    );
  }

  /// Starts (or restarts) the download of [asset] for [release].
  Future<void> start({
    required AppRelease release,
    required AppAsset asset,
  }) async {
    final UpdateDownloadState current = state.value;
    if (current.version == release.version &&
        current.url == asset.url &&
        (current.isReady || current.isActive)) {
      // Already downloaded or in flight for this exact build: never restart.
      if (current.isReady && await _readyFileStillExists(current)) return;
      if (current.isActive) return;
    }
    _intent = _CancelIntent.none;
    _lastNotifiedPercent = -1;
    state.value = UpdateDownloadState(
      phase: UpdateDownloadPhase.downloading,
      version: release.version,
      url: asset.url,
      fileName: asset.name.isEmpty ? 'anilord-update.apk' : asset.name,
      expectedSize: asset.size,
      expectedSha256: release.sha256For(asset) ?? '',
    );
    await _persist();
    await _showProgress();
    await _run();
  }

  Future<bool> _readyFileStillExists(UpdateDownloadState current) async {
    if (current.filePath.isEmpty) return false;
    try {
      return await File(current.filePath).exists();
    } on Object {
      return false;
    }
  }

  /// Continues a paused, failed or interrupted download from its partial file.
  Future<void> resume() async {
    if (_running) return;
    final UpdateDownloadState current = state.value;
    if (current.url.isEmpty || current.isReady) return;
    if (current.phase == UpdateDownloadPhase.idle) return;
    _intent = _CancelIntent.none;
    state.value = current.copyWith(
      phase: UpdateDownloadPhase.downloading,
      error: 'connection',
    );
    await _persist();
    await _run();
  }

  /// Stops the network but keeps the partial file for [resume].
  Future<void> pause() async {
    if (!state.value.isDownloading) return;
    _intent = _CancelIntent.pause;
    state.value = state.value.copyWith(phase: UpdateDownloadPhase.paused);
    _cancel?.cancel('paused');
    await _persist();
    await _showProgress();
  }

  /// Stops and deletes the partial file. A later attempt starts over.
  Future<void> cancel() async {
    _intent = _CancelIntent.cancel;
    _cancel?.cancel('cancelled');
    final UpdateDownloadState current = state.value;
    try {
      final File part = await _partFile(current);
      if (await part.exists()) await part.delete();
      final File target = await _targetFile(current);
      if (await target.exists()) await target.delete();
    } on Object {
      // A file already gone is fine.
    }
    state.value = const UpdateDownloadState();
    await _persist();
    await NotificationService.instance.cancelDownload(
      NotificationService.updateDownloadNotificationId,
    );
    await onChanged?.call(state.value);
  }

  Future<void> retry() => resume();

  Future<void> _run() async {
    if (_running) return;
    _running = true;
    final CancelToken cancel = CancelToken();
    _cancel = cancel;
    final UpdateDownloadState current = state.value;
    final File part = await _partFile(current);
    final File target = await _targetFile(current);
    try {
      if (!await part.parent.exists()) await part.parent.create(recursive: true);
      // A resumed download counts what is already on disk.
      final int existing = await part.exists() ? await part.length() : 0;
      if (existing != current.received) {
        state.value = state.value.copyWith(received: existing);
      }
      await _transport.fetch(
        url: current.url,
        part: part,
        cancel: cancel,
        onProgress: (int received, int total) {
          if (_intent != _CancelIntent.none) return;
          final int known = total > 0 ? total : state.value.expectedSize;
          state.value = state.value.copyWith(
            phase: UpdateDownloadPhase.downloading,
            received: received,
            total: known,
          );
          _notifyProgressThrottled();
        },
      );
      if (_intent != _CancelIntent.none) {
        await _afterCancel(part, current);
        return;
      }
      // 100% of bytes received; verify before the file becomes the target.
      state.value = state.value.copyWith(
        phase: UpdateDownloadPhase.verifying,
        received: await part.length(),
      );
      await _persist();
      await _showProgress();
      if (await target.exists()) await target.delete();
      await part.rename(target.path);

      final UpdateDownloadState verifying = state.value;
      final ApkVerificationFailure failure = await _verify(target, verifying);
      if (failure != ApkVerificationFailure.none) {
        if (await target.exists()) await target.delete();
        await _fail(_errorCode(failure));
        return;
      }
      state.value = verifying.copyWith(
        phase: UpdateDownloadPhase.readyToInstall,
        filePath: target.path,
        received: await target.length(),
        total: verifying.expectedSize > 0
            ? verifying.expectedSize
            : await target.length(),
        error: '',
      );
      await _persist();
      await _showProgress();
      await onReady?.call(state.value);
    } on Object catch (error) {
      if (_intent != _CancelIntent.none) {
        await _afterCancel(part, current);
        return;
      }
      DiagnosticsLog.instance.event('update', 'download failed: $error');
      await _fail('connection');
    } finally {
      _running = false;
      if (identical(_cancel, cancel)) _cancel = null;
    }
  }

  Future<void> _afterCancel(File part, UpdateDownloadState current) async {
    if (_intent == _CancelIntent.cancel) {
      if (await part.exists()) await part.delete();
      state.value = const UpdateDownloadState();
      await _persist();
      await NotificationService.instance.cancelDownload(
        NotificationService.updateDownloadNotificationId,
      );
      await onChanged?.call(state.value);
      return;
    }
    _intent = _CancelIntent.none;
    final int existing = await part.exists() ? await part.length() : 0;
    state.value = state.value.copyWith(
      phase: UpdateDownloadPhase.paused,
      received: existing,
    );
    await _persist();
    await _showProgress();
    await onChanged?.call(state.value);
  }

  Future<void> _fail(String error) async {
    state.value = state.value.copyWith(
      phase: UpdateDownloadPhase.failed,
      error: error,
    );
    await _persist();
    await _showProgress();
    await onChanged?.call(state.value);
  }

  String _errorCode(ApkVerificationFailure failure) => switch (failure) {
    ApkVerificationFailure.size => 'size',
    ApkVerificationFailure.sha256 => 'sha256',
    ApkVerificationFailure.signature => 'signature',
    ApkVerificationFailure.none => 'connection',
  };

  Future<ApkVerificationFailure> _verify(
    File file,
    UpdateDownloadState current,
  ) async {
    final ApkVerifier? injected = _verifier;
    if (injected != null) {
      return injected(
        file,
        expectedSize: current.expectedSize,
        expectedSha256: current.expectedSha256,
      );
    }
    final int actualSize = await file.length();
    String? actualHash;
    if (current.expectedSha256.isNotEmpty) {
      actualHash = (await sha256.bind(file.openRead()).first).toString();
    }
    final ApkVerificationResult bytes = verifyApkBytes(
      actualSize: actualSize,
      expectedSize: current.expectedSize,
      expectedSha256: current.expectedSha256.isEmpty
          ? null
          : current.expectedSha256,
      actualSha256: actualHash,
    );
    if (!bytes.ok) return bytes.reason;
    // The APK must carry the same certificate as the installed app, so a
    // tampered or differently signed file never reaches the installer.
    try {
      final bool same =
          await _channel.invokeMethod<bool>('verifyApkSignature', <String, Object?>{
            'path': file.path,
          }) ??
          false;
      if (!same) return ApkVerificationFailure.signature;
    } on Object {
      return ApkVerificationFailure.signature;
    }
    return ApkVerificationFailure.none;
  }

  void _notifyProgressThrottled() {
    final int? percent = state.value.percent;
    if (percent == null) {
      if (_lastNotifiedPercent == -1) {
        _lastNotifiedPercent = -2;
        unawaited(_showProgress());
      }
      return;
    }
    if (percent == _lastNotifiedPercent) return;
    if (_lastNotifiedPercent >= 0 && (percent - _lastNotifiedPercent).abs() < 2) {
      return;
    }
    _lastNotifiedPercent = percent;
    unawaited(_showProgress());
    unawaited(onChanged?.call(state.value));
  }

  Future<void> _showProgress() async {
    final UpdateDownloadState current = state.value;
    final SharedPreferences? prefs = _prefs;
    // The update notification switch controls every update card: reminders,
    // download progress and «ready to install».
    if (current.phase != UpdateDownloadPhase.idle &&
        prefs != null &&
        !NotificationPreferences.load(prefs).updateReminders) {
      return;
    }
    final AppLocalizations l10n = _l10n;
    switch (current.phase) {
      case UpdateDownloadPhase.idle:
        await NotificationService.instance.cancelDownload(
          NotificationService.updateDownloadNotificationId,
        );
      case UpdateDownloadPhase.downloading:
        await NotificationService.instance.showUpdateDownloadProgress(
          title: l10n.updateSheetTitle,
          body: current.version.isEmpty
              ? l10n.updateDownloadingLabel
              : 'Anilord ${displayVersion(current.version)}',
          percent: current.percent,
          cancelLabel: l10n.cancel,
          pauseLabel: l10n.pause,
        );
      case UpdateDownloadPhase.paused:
        await NotificationService.instance.showUpdateDownloadProgress(
          title: l10n.updateSheetTitle,
          body: l10n.downloadPaused,
          percent: current.percent,
          paused: true,
          cancelLabel: l10n.cancel,
          resumeLabel: l10n.updateResumeAction,
        );
      case UpdateDownloadPhase.verifying:
        await NotificationService.instance.showUpdateDownloadProgress(
          title: l10n.updateSheetTitle,
          body: l10n.updateVerifying,
          percent: null,
          cancelLabel: l10n.cancel,
        );
      case UpdateDownloadPhase.readyToInstall:
        await NotificationService.instance.showUpdateDownloadProgress(
          title: l10n.updateReadyNotificationTitle,
          body: l10n.updateDownloadReadyBody(displayVersion(current.version)),
          percent: 100,
          ready: true,
        );
      case UpdateDownloadPhase.failed:
        await NotificationService.instance.showUpdateDownloadProgress(
          title: l10n.updateSheetTitle,
          body: l10n.updateDownloadFailed,
          percent: null,
          paused: true,
          cancelLabel: l10n.cancel,
          resumeLabel: l10n.updateRetryAction,
        );
    }
  }

  /// Asks the system installer to open the downloaded file.
  ///
  /// The install permission is requested here, after the download finished,
  /// never before. When the permission is missing the result tells the caller
  /// to wait for the system screen; [resumePendingInstall] finishes the job
  /// on resume without downloading again.
  Future<UpdateInstallResult> install() async {
    final UpdateDownloadState current = state.value;
    if (!current.isReady || current.filePath.isEmpty) {
      return UpdateInstallResult.failed;
    }
    if (!await File(current.filePath).exists()) {
      await _fail('connection');
      return UpdateInstallResult.failed;
    }
    bool allowed;
    try {
      allowed =
          await _channel.invokeMethod<bool>('canInstallPackages') ?? true;
    } on Object {
      allowed = true;
    }
    if (!allowed) {
      try {
        await _channel.invokeMethod<void>('requestInstallPermission');
      } on Object {
        // The settings page still opens on the next attempt.
      }
      await _prefs?.setBool(StorageKeys.updatePendingInstallVersion, true);
      return UpdateInstallResult.permissionRequested;
    }
    return _openInstaller(current);
  }

  /// Called when the app comes back from the permission screen. When the
  /// user granted install permission, the already-downloaded file is opened.
  Future<UpdateInstallResult?> resumePendingInstall() async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return null;
    if (prefs.getBool(StorageKeys.updatePendingInstallVersion) != true) {
      return null;
    }
    final UpdateDownloadState current = state.value;
    if (!current.isReady || current.filePath.isEmpty) {
      await prefs.setBool(StorageKeys.updatePendingInstallVersion, false);
      return null;
    }
    bool allowed;
    try {
      allowed =
          await _channel.invokeMethod<bool>('canInstallPackages') ?? true;
    } on Object {
      allowed = true;
    }
    if (!allowed) return UpdateInstallResult.permissionRequested;
    await prefs.setBool(StorageKeys.updatePendingInstallVersion, false);
    return _openInstaller(current);
  }

  Future<UpdateInstallResult> _openInstaller(UpdateDownloadState current) async {
    try {
      final bool opened =
          await _channel.invokeMethod<bool>('installApk', <String, Object?>{
            'path': current.filePath,
          }) ??
          false;
      return opened ? UpdateInstallResult.opened : UpdateInstallResult.failed;
    } on Object {
      return UpdateInstallResult.failed;
    }
  }

  /// Handles an update action pressed in the notification shade.
  Future<void> handleNotificationAction(String action) async {
    switch (action) {
      case 'update:cancel':
        await cancel();
      case 'update:pause':
        await pause();
      case 'update:resume':
        await resume();
    }
  }

  /// After the new build is installed, remove the downloaded APK and every
  /// trace of the finished update. Also stops the reminders.
  Future<void> cleanupAfterUpdate(String installedVersion) async {
    final UpdateDownloadState current = state.value;
    if (current.version.isEmpty) return;
    if (isNewerVersion(current.version, installedVersion)) return;
    try {
      if (current.filePath.isNotEmpty) {
        final File file = File(current.filePath);
        if (await file.exists()) await file.delete();
      }
      final File part = await _partFile(current);
      if (await part.exists()) await part.delete();
      final File target = await _targetFile(current);
      if (await target.exists()) await target.delete();
    } on Object {
      // Nothing left to delete.
    }
    state.value = const UpdateDownloadState();
    await _persist();
    await _prefs?.remove(StorageKeys.updatePendingInstallVersion);
    await NotificationService.instance.cancelUpdateNotifications();
  }

  /// Deletes any leftover APK of a build that is no longer newer than the
  /// installed one, including files from an interrupted older version.
  Future<void> purgeStaleFiles(String installedVersion) async {
    try {
      final Directory folder = await _updatesDirectory();
      if (!await folder.exists()) return;
      await for (final FileSystemEntity entity in folder.list()) {
        if (entity is! File) continue;
        final String name = entity.uri.pathSegments.last;
        if (!name.endsWith('.apk') && !name.endsWith('.part')) continue;
        final RegExpMatch? version = RegExp(
          r'v(\d+(?:\.\d+)+)',
        ).firstMatch(name);
        if (version == null) continue;
        if (!isNewerVersion(version.group(1)!, installedVersion)) {
          await entity.delete();
        }
      }
    } on Object {
      // Cleanup is best effort.
    }
  }
}

enum _CancelIntent { none, pause, cancel }
