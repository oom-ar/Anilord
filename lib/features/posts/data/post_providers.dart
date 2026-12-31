import 'package:anilord/core/utils/preferences.dart';
import 'package:anilord/features/posts/data/post_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final postServiceProvider = Provider<PostService>((ref) {
  return PostService(prefs: ref.watch(sharedPreferencesProvider));
});
