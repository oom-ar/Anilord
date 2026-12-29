import 'package:anilord/core/sources/models/anime_details.dart';
import 'package:anilord/core/sources/models/anime_filters.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/sources/models/latest_episode.dart';
import 'package:anilord/core/sources/models/paged_result.dart';
import 'package:anilord/core/sources/models/video_stream.dart';

/// One catalogue behind the app's single content contract.
///
/// The interface never sees which catalogue answered: every screen works with
/// the unified models only.
abstract interface class AnimeSource {
  /// Internal identifier used to route a handle back to its catalogue.
  String get id;

  /// Which filters this catalogue applies itself.
  FilterCapabilities get filterCapabilities;

  /// Whether [url] is a real cover for this catalogue, not an empty value or
  /// a generic placeholder image the source serves instead of artwork.
  bool isRealCover(String? url);

  Future<PagedResult<LatestEpisode>> getLatestEpisodes(int page);

  /// Popular titles, used for the hero and the suggestions.
  Future<PagedResult<AnimeSummary>> getFeatured(int page);

  Future<PagedResult<AnimeSummary>> search(
    String query,
    AnimeFilters filters,
    int page,
  );

  Future<AnimeDetails> getDetails(AnimeRef ref);

  Future<List<Episode>> getEpisodes(AnimeRef ref);

  Future<List<VideoServer>> getServers(EpisodeRef ref);
}

/// A catalogue whose works stay out of the newest-episodes feed while still
/// taking part in the hero, search, details and recommendations.
abstract interface class NoLatestFeedSource {}

/// A catalogue where each declared quality entry is its own server.
///
/// The adapter lists every entry as published, without extracting or probing
/// its link. A link is expanded and verified only when the user selects it (or
/// when the default quality is chosen at start).
abstract interface class DeclaredStreamSource {
  /// Bumped whenever the declared-list reading changes, so caches built by an
  /// older adapter are dropped.
  int get adapterVersion;

  /// Expands one declared entry into playable streams. An empty answer means
  /// this entry could not be resolved; the entry stays in the list.
  Future<List<VideoStream>> expandDeclared(EpisodeRef ref, VideoStream stream);
}
