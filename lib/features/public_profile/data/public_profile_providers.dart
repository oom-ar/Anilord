import 'package:anilord/core/session/session_providers.dart';
import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/library/data/library_providers.dart';
import 'package:anilord/features/public_profile/data/public_profile_service.dart';
import 'package:anilord/features/watch_stats/data/watch_stats_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One public profile service per account scope, so a session change rebuilds
/// it with the new account's local repositories. The backend readiness is
/// watched too: a service built while Firebase was missing is replaced with a
/// ready one as soon as Firebase starts.
final publicProfileServiceProvider = Provider<PublicProfileService>((ref) {
  ref.watch(sessionScopeProvider);
  backendReadyOf(ref);
  return PublicProfileService(
    Backend.firestoreOrNull,
    ref.read(libraryRepositoryProvider),
    ref.read(watchStatsRepositoryProvider),
    preferences: ref.read(sharedPreferencesProvider),
  );
});
