import 'package:anilord/core/startup/backend.dart';
import 'package:anilord/core/startup/startup_providers.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/posts/data/post_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final postServiceProvider = Provider<PostService>((ref) {
  backendReadyOf(ref);
  return PostService(
    firestore: Backend.firestoreOrNull,
    prefs: ref.watch(sharedPreferencesProvider),
  );
});
