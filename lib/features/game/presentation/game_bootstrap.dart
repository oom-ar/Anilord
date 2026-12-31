import 'package:anilord/features/auth/domain/app_user.dart';
import 'package:anilord/features/auth/presentation/auth_controller.dart';
import 'package:anilord/features/game/data/game_service.dart';
import 'package:anilord/features/library/data/library_providers.dart';
import 'package:anilord/features/library/domain/library_entry.dart';
import 'package:anilord/features/library/domain/watch_progress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Watches the local library and watch progress and mirrors new events into
/// the game counters. Every write is idempotent: the service keeps one log
/// document per episode, film or library addition, so replays count once.
class GameBootstrap extends ConsumerStatefulWidget {
  const GameBootstrap({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<GameBootstrap> createState() => _GameBootstrapState();
}

class _GameBootstrapState extends ConsumerState<GameBootstrap> {
  String? _uid;
  final Set<String> _started = <String>{};
  final Set<String> _seenEpisodes = <String>{};
  final Set<String> _seenLibrary = <String>{};
  final Set<String> _seenMovies = <String>{};

  Future<void> _start(String uid) async {
    if (_started.contains(uid)) return;
    _started.add(uid);
    try {
      await ref.read(gameServiceProvider).ensureBase(uid);
      await ref.read(gameServiceProvider).recordLogin(uid);
    } on Object {
      _started.remove(uid);
    }
  }

  void _onLibrary(List<LibraryEntry> entries) {
    final String? uid = _uid;
    if (uid == null) return;
    final GameService service = ref.read(gameServiceProvider);
    for (final LibraryEntry entry in entries) {
      final String key =
          '${entry.animeRef.sourceId}:${entry.animeRef.key}';
      if (!_seenLibrary.add(key)) continue;
      service.recordLibraryAdd(uid: uid, animeKey: key).catchError((Object _) => false);
    }
  }

  void _onProgress(List<WatchProgress> progress, Map<String, LibraryEntry> library) {
    final String? uid = _uid;
    if (uid == null) return;
    final GameService service = ref.read(gameServiceProvider);
    final DateTime now = DateTime.now();
    final bool night = now.hour >= 22 || now.hour < 5;
    for (final WatchProgress item in progress) {
      if (!item.isWatched) continue;
      final String animeKey = '${item.animeRef.sourceId}:${item.animeRef.key}';
      final String episodeKey = '${item.episodeRef.sourceId}:${item.episodeRef.key}';
      if (!_seenEpisodes.add(episodeKey)) continue;
      final LibraryEntry? entry = library[animeKey];
      final snapshot = entry?.snapshot;
      final List<String> genres = snapshot?.genres ?? const <String>[];
      final bool cartoon = genres.any(
        (String g) => g.toLowerCase() == 'cartoon' || g == 'كرتون',
      );
      final bool dubbed = snapshot?.dubbed ?? false;
      final bool movie = snapshot?.totalEpisodes == 1 || item.episodeNumber < 1;
      final int seconds = item.durationMs > 0
          ? (item.durationMs ~/ 1000).clamp(1, 14400)
          : 0;
      if (movie && _seenMovies.add(animeKey)) {
        service
            .recordMovie(uid: uid, movieKey: animeKey, seconds: seconds)
            .catchError((Object _) => false);
        continue;
      }
      final int? total = snapshot?.totalEpisodes;
      final bool completed = total != null && total > 0 && item.episodeNumber >= total;
      service
          .recordEpisode(
            uid: uid,
            episodeKey: episodeKey,
            animeKey: animeKey,
            seconds: seconds,
            genres: genres.take(4).toList(growable: false),
            dubbed: dubbed,
            cartoon: cartoon,
            night: night,
            completedWork: completed,
          )
          .catchError((Object _) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AppUser?>>(authControllerProvider, (
      AsyncValue<AppUser?>? previous,
      AsyncValue<AppUser?> next,
    ) {
      final AppUser? user = next.asData?.value;
      if (user == null || user.isGuest) {
        _uid = null;
        return;
      }
      _uid = user.id;
      _start(user.id);
    });
    final AppUser? user = ref.read(authControllerProvider).asData?.value;
    if (user != null && !user.isGuest) {
      _uid = user.id;
      _start(user.id);
    }
    ref.listen<AsyncValue<List<LibraryEntry>>>(libraryEntriesProvider, (
      AsyncValue<List<LibraryEntry>>? previous,
      AsyncValue<List<LibraryEntry>> next,
    ) {
      final List<LibraryEntry> entries =
          next.asData?.value ?? const <LibraryEntry>[];
      _onLibrary(entries);
    });
    ref.listen<AsyncValue<List<WatchProgress>>>(watchProgressProvider, (
      AsyncValue<List<WatchProgress>>? previous,
      AsyncValue<List<WatchProgress>> next,
    ) {
      final List<WatchProgress> progress =
          next.asData?.value ?? const <WatchProgress>[];
      final List<LibraryEntry> entries =
          ref.read(libraryEntriesProvider).asData?.value ??
          const <LibraryEntry>[];
      _onProgress(progress, <String, LibraryEntry>{
        for (final LibraryEntry e in entries)
          '${e.animeRef.sourceId}:${e.animeRef.key}': e,
      });
    });
    return widget.child;
  }
}
