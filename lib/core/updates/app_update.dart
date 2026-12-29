import 'dart:async';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/router/app_navigator.dart';
import 'package:anilord/core/router/app_router.dart';
import 'package:anilord/core/sources/config/source_config.dart';
import 'package:anilord/core/sources/config/source_config_provider.dart';
import 'package:anilord/core/updates/app_update_sheet.dart';
import 'package:anilord/core/updates/update_center.dart';
import 'package:anilord/core/updates/update_logic.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/settings/data/app_update_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the interface needs to prompt for an update, if anything.
class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.currentVersion,
    required this.mandatory,
    required this.url,
  });

  final String version;

  /// The version the device runs now, shown next to [version].
  final String currentVersion;
  final bool mandatory;
  final String url;
}

/// Compares two `major.minor.patch` versions; a negative result means [a] is
/// older than [b].
int compareVersions(String a, String b) => compareAppVersions(a, b);

/// Watches the newest known release and presents the update card when a newer
/// version is available and was not deferred for this version.
final appUpdateProvider = FutureProvider<AppUpdate?>((ref) async {
  final SourceConfig config = ref.watch(sourceConfigProvider);
  final SharedPreferences prefs = ref.read(sharedPreferencesProvider);
  final UpdateCenterState center = UpdateCenter.instance.state.value;
  final String current = center.currentVersion;
  if (current.isEmpty) return null;

  final String? latest = center.latestVersion;
  final String? minimum = config.minAppVersion;
  if (minimum != null && compareAppVersions(current, minimum) < 0) {
    return AppUpdate(
      version: latest ?? minimum,
      currentVersion: current,
      mandatory: true,
      url: config.releaseUrl ?? kReleasesUrl,
    );
  }
  if (latest == null || !isNewerVersion(latest, current)) return null;
  if (prefs.getString(StorageKeys.updateDismissedVersion) == latest) {
    return null;
  }
  return AppUpdate(
    version: latest,
    currentVersion: current,
    mandatory: false,
    url: config.releaseUrl ?? kReleasesUrl,
  );
});

/// Watches the update state and presents one clean card. It also opens
/// «ما الجديد» once after an update, with the short confetti celebration.
class AppUpdateGate extends ConsumerStatefulWidget {
  const AppUpdateGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends ConsumerState<AppUpdateGate> {
  bool _showing = false;
  bool _whatsNewShowing = false;
  String? _lastPresented;

  @override
  void initState() {
    super.initState();
    UpdateCenter.instance.state.addListener(_onCenterChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onCenterChanged();
    });
  }

  @override
  void dispose() {
    UpdateCenter.instance.state.removeListener(_onCenterChanged);
    super.dispose();
  }

  void _onCenterChanged() {
    if (!mounted) return;
    final UpdateCenterState center = UpdateCenter.instance.state.value;
    if (center.whatsNewPending) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openWhatsNew());
    }
    if (center.updateAvailable) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _presentIfNeeded());
    }
  }

  Future<BuildContext?> _waitForHost() async {
    for (int attempt = 0; attempt < 40; attempt++) {
      final BuildContext? overlay =
          appNavigatorKey.currentState?.overlay?.context;
      if (overlay != null) return overlay;
      if (!mounted) return null;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return null;
  }

  Future<void> _openWhatsNew() async {
    if (_whatsNewShowing || !mounted) return;
    final UpdateCenterState center = UpdateCenter.instance.state.value;
    if (!center.whatsNewPending) return;
    _whatsNewShowing = true;
    try {
      if (await _waitForHost() == null) return;
      if (!mounted) return;
      final BuildContext? navigatorContext = appNavigatorKey.currentContext;
      if (navigatorContext == null || !navigatorContext.mounted) return;
      GoRouter.of(navigatorContext).go('${AppRoutes.whatsNew}?celebrate=1');
      await UpdateCenter.instance.markWhatsNewShown();
    } on Object {
      // It stays pending for the next open.
    } finally {
      _whatsNewShowing = false;
    }
  }

  Future<void> _presentIfNeeded() async {
    if (_showing || !mounted) return;
    final UpdateCenterState center = UpdateCenter.instance.state.value;
    if (!center.updateAvailable) return;
    final String version = center.latestVersion ?? '';
    if (version.isEmpty) return;
    final SharedPreferences prefs = ref.read(sharedPreferencesProvider);
    final SourceConfig config = ref.read(sourceConfigProvider);
    final bool mandatory =
        config.minAppVersion != null &&
        compareAppVersions(center.currentVersion, config.minAppVersion!) < 0;
    if (!mandatory &&
        prefs.getString(StorageKeys.updateDismissedVersion) == version) {
      return;
    }
    if (_lastPresented == version && !mandatory) return;
    _showing = true;
    AppUpdateOutcome? outcome;
    try {
      AppRelease? release = center.latestRelease;
      if (release == null ||
          compareAppVersions(release.version, version) != 0) {
        release = await AppUpdateService.instance.releaseForVersion(version);
      }
      if (!mounted) return;
      if (await _waitForHost() == null || !mounted) return;
      final AppUpdate update = AppUpdate(
        version: displayVersion(version),
        currentVersion: center.currentVersion,
        mandatory: mandatory,
        url: config.releaseUrl ?? kReleasesUrl,
      );
      _lastPresented = version;
      outcome = await AppUpdateSheet.show(update: update, release: release);
    } on Object {
      // A missing navigator or a failed lookup simply tries again later.
    } finally {
      _showing = false;
    }
    if (!mounted || outcome == null) return;
    if (mandatory) {
      if (outcome != AppUpdateOutcome.installed) unawaited(_presentAgain());
      return;
    }
    if (outcome == AppUpdateOutcome.later ||
        outcome == AppUpdateOutcome.dismissed) {
      await ref
          .read(sharedPreferencesProvider)
          .setString(StorageKeys.updateDismissedVersion, version);
      // The green dot and the highlighted row stay until the install.
      ref.invalidate(appUpdateProvider);
    }
    if (outcome == AppUpdateOutcome.later && mounted) {
      // Keep helping the user remember in the app; the periodic reminder
      // keeps the notification card up to date.
      unawaited(Future<void>.delayed(const Duration(seconds: 1)));
    }
  }

  Future<void> _presentAgain() async {
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    _lastPresented = null;
    if (mounted) unawaited(_presentIfNeeded());
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

