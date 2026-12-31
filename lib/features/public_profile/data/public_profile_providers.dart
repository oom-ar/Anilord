import 'package:anilord/core/session/session_providers.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/library/data/library_providers.dart';
import 'package:anilord/features/public_profile/data/public_profile_service.dart';
import 'package:anilord/features/watch_stats/data/watch_stats_providers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One public profile service per account scope, so a session change rebuilds
/// it with the new account's local repositories.
final publicProfileServiceProvider = Provider<PublicProfileService>((ref) {
  ref.watch(sessionScopeProvider);
  return PublicProfileService(
    firestore: FirebaseFirestore.instance,
    library: ref.read(libraryRepositoryProvider),
    stats: ref.read(watchStatsRepositoryProvider),
    preferences: ref.read(sharedPreferencesProvider),
  );
});
