import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/video_stream.dart';
import 'package:flutter/foundation.dart';

/// What went wrong, in the few kinds the player can explain to the user.
enum PlaybackErrorKind {
  offline,
  noLinks,
  geoBlocked,
  linkExpired,
  decode,
  serverFailed,
  stalled,
}

/// Maps a raw player or resolver message to one generic kind.
///
/// The message never reaches the interface; only this kind does. Source names
/// and hosts are never read from it.
PlaybackErrorKind classifyPlaybackError({
  required bool online,
  String? message,
  bool allServersFailed = false,
  int? statusCode,
}) {
  if (!online) return PlaybackErrorKind.offline;
  final String text = (message ?? '').toLowerCase();
  final int? code =
      statusCode ??
      int.tryParse(RegExp(r'\b(?:http\s*(?:error)?\s*)?([45]\d\d)\b').firstMatch(text)?.group(1) ?? '');
  if (code == 404 || code == 410 || code == 401) {
    return PlaybackErrorKind.linkExpired;
  }
  if (code == 403) return PlaybackErrorKind.geoBlocked;
  if (code == 451) return PlaybackErrorKind.geoBlocked;
  if (text.contains('geo') ||
      text.contains('region') ||
      text.contains('country') ||
      text.contains('blocked') ||
      text.contains('forbidden')) {
    return PlaybackErrorKind.geoBlocked;
  }
  if (text.contains('decode') ||
      text.contains('codec') ||
      text.contains('could not open') ||
      text.contains('failed to open') ||
      text.contains('invalid data')) {
    return PlaybackErrorKind.decode;
  }
  if (text.contains('expired') || text.contains('410')) {
    return PlaybackErrorKind.linkExpired;
  }
  return PlaybackErrorKind.serverFailed;
}

/// Maps one engine `stream.error` event to an immediate failure, or null when
/// it must not stop playback.
///
/// Once the first frame is on screen, engine errors are often recoverable
/// noise (a failed subtitle fetch, a skipped segment, a decoder warning).
/// They never end playback; the stall watchdog fails the stream only when
/// position really stops moving. Before the first frame the error means the
/// source could not be opened.
PlaybackErrorKind? immediateFailureForStreamError({
  required bool online,
  required String message,
  required bool ready,
}) {
  if (ready) return null;
  return classifyPlaybackError(online: online, message: message);
}

/// The position a server or quality switch resumes from, or null when there
/// is nothing worth seeking to.
Duration? switchKeepPosition(Duration position) =>
    position > const Duration(seconds: 1) ? position : null;

/// The server sheet needs a fresh probe when the list is empty or has only
/// one entry, so the user is not stuck with a single dead choice.
bool needsServerRefetch(int serverCount) => serverCount <= 1;

/// Choosing a server from a failed state must start playback again, even
/// though the old stream had already started before it failed.
bool shouldAutoplayAfterServerChoice({
  required bool playing,
  required bool started,
  required bool failed,
}) => playing || !started || failed;

/// Whether a seek landed within [tolerance] of its target. A switch counts as
/// complete only when the new stream really reached the saved position.
bool seekLanded({
  required Duration position,
  required Duration target,
  Duration tolerance = const Duration(seconds: 2),
}) => (position - target).abs() <= tolerance;

/// Keeps only the latest server choice while a switch is already running.
///
/// Rapid taps never open two streams at once: the running switch finishes,
/// then the newest choice (and nothing older) runs.
class LatestSwitchQueue {
  bool _busy = false;
  int? _pending;
  int? _current;

  bool get busy => _busy;
  int? get current => _current;

  /// Starts a switch to [target] and returns it, or stores it as the newest
  /// pending choice and returns null while another switch is running.
  int? request(int target) {
    if (_busy) {
      _pending = target;
      return null;
    }
    _busy = true;
    _current = target;
    return target;
  }

  /// Called when a switch finishes: returns the newest queued target, or null
  /// when the queue is now idle.
  int? takeNext() {
    final int? next = _pending;
    _pending = null;
    if (next == null) {
      _busy = false;
      _current = null;
      return null;
    }
    _current = next;
    return next;
  }

  void clear() {
    _busy = false;
    _pending = null;
    _current = null;
  }
}

/// The episode number the player shows: the catalogue's episode first, then
/// the number the card passed, then the saved progress. An opaque source key
/// is never read as a number.
int playerEpisodeNumber({int? fromEpisode, int? fromLaunch, int? fromSaved}) {
  if (fromEpisode != null && fromEpisode > 0) return fromEpisode;
  if (fromLaunch != null && fromLaunch > 0) return fromLaunch;
  if (fromSaved != null && fromSaved > 0) return fromSaved;
  return 0;
}

/// A known opening sequence inside the episode.
@immutable
class IntroWindow {
  const IntroWindow({required this.start, required this.end});

  final Duration start;
  final Duration end;

  bool contains(Duration position) => position >= start && position < end;

  @override
  bool operator ==(Object other) =>
      other is IntroWindow && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// The fallback intro window when the source publishes none: the opening
/// seconds only.
const Duration skipIntroWindow = Duration(seconds: 10);

/// The fallback outro window when the source publishes no credits data.
const Duration skipOutroWindow = Duration(seconds: 30);

/// The window in which the next-episode card may appear: the last two minutes.
const Duration nextEpisodeWindow = Duration(minutes: 2);

/// Whether the skip-intro pill belongs on screen right now.
///
/// With a known intro window it shows only inside that window. Without one it
/// shows only during [skipIntroWindow] (the first ten seconds), never all the
/// time and never after it was used for this episode.
bool shouldOfferSkipIntro({
  required bool enabled,
  required bool isMovie,
  required bool used,
  required Duration position,
  IntroWindow? window,
}) {
  if (!enabled || isMovie || used) return false;
  if (window != null) return window.contains(position);
  return position >= Duration.zero && position < skipIntroWindow;
}

/// Where «تخطّي المقدمة» jumps: the end of the known intro, or the fallback
/// mark, never past the episode duration.
Duration skipIntroTarget({Duration? duration, IntroWindow? window}) {
  const Duration fallback = Duration(seconds: 85);
  final Duration target = window?.end ?? fallback;
  if (duration != null && duration > Duration.zero && target > duration) {
    return duration;
  }
  return target;
}

/// Whether the skip-outro pill belongs on screen right now.
bool shouldOfferSkipOutro({
  required bool enabled,
  required bool isMovie,
  required bool used,
  required Duration position,
  required Duration duration,
  IntroWindow? window,
}) {
  if (!enabled || isMovie || used || duration <= Duration.zero) return false;
  if (window != null) return window.contains(position);
  final Duration remaining = duration - position;
  return remaining > Duration.zero && remaining <= skipOutroWindow;
}

/// Whether the next-episode card belongs on screen: only in the last two
/// minutes or once the known credits start, never at the beginning.
bool shouldShowNextCard({
  required Duration position,
  required Duration duration,
  required bool hasNext,
  required bool dismissed,
  Duration? creditsStart,
}) {
  if (!hasNext || dismissed || duration <= Duration.zero) return false;
  final Duration remaining = duration - position;
  if (remaining <= Duration.zero) return true;
  if (creditsStart != null && position >= creditsStart) return true;
  return remaining <= nextEpisodeWindow;
}

/// Seconds left on the next-episode countdown, inside the last-two-minutes
/// window.
int nextEpisodeCountdown({
  required Duration position,
  required Duration duration,
}) {
  final int remaining = (duration - position).inSeconds;
  if (remaining < 0) return 0;
  return remaining > nextEpisodeWindow.inSeconds
      ? nextEpisodeWindow.inSeconds
      : remaining;
}

/// The one floating card the video surface may show at a time.
///
/// Only one card is drawn, in one fixed position above the progress bar.
/// The next-episode card wins every conflict; the skip cards come before the
/// resting «last episode» chip.
enum PlayerFloatingPrompt { nextEpisode, skipOutro, skipIntro, lastEpisode }

/// Chooses the single floating card to show, or null for none.
///
/// [surfaceVisible] is false while the screen is locked, a panel or sheet is
/// open, PiP is active or playback failed: no card ever covers those.
PlayerFloatingPrompt? resolveFloatingPrompt({
  required bool surfaceVisible,
  required bool nextEpisodeVisible,
  required bool skipOutroVisible,
  required bool skipIntroVisible,
  required bool lastEpisodeVisible,
}) {
  if (!surfaceVisible) return null;
  if (nextEpisodeVisible) return PlayerFloatingPrompt.nextEpisode;
  if (skipOutroVisible) return PlayerFloatingPrompt.skipOutro;
  if (skipIntroVisible) return PlayerFloatingPrompt.skipIntro;
  if (lastEpisodeVisible) return PlayerFloatingPrompt.lastEpisode;
  return null;
}

/// An episode counts as watched once half of it was seen.
bool isWatchedAt({required Duration position, required Duration duration}) {
  if (duration <= Duration.zero) return false;
  return position.inMilliseconds >= duration.inMilliseconds / 2;
}

/// Where playback should resume, or `null` to start from the beginning.
///
/// Short saves and episodes that are nearly finished start over instead.
Duration? resumeTarget({
  required Duration? saved,
  required Duration duration,
  required bool enabled,
}) {
  if (!enabled || saved == null) return null;
  if (saved < const Duration(seconds: 10)) return null;
  if (duration > Duration.zero &&
      saved.inMilliseconds > duration.inMilliseconds * 0.9) {
    return null;
  }
  return saved;
}

/// Throttles progress saves to one per interval, except on pause, exit and
/// app background where the caller forces a save.
class ProgressThrottle {
  ProgressThrottle({this.interval = const Duration(seconds: 5)});

  final Duration interval;
  DateTime? _lastAt;
  Duration? _lastSaved;

  Duration? get lastSaved => _lastSaved;

  bool shouldSave({
    required Duration position,
    required DateTime now,
    bool force = false,
  }) {
    if (position < const Duration(seconds: 2)) return false;
    if (!force) {
      if (_lastAt != null && now.difference(_lastAt!) < interval) return false;
    }
    _lastAt = now;
    _lastSaved = position;
    return true;
  }

  void reset() {
    _lastAt = null;
    _lastSaved = null;
  }
}

// ---------------------------------------------------------------- qualities

/// Real qualities only, derived from each stream's own height, highest first.
///
/// Streams whose height is unknown are left out of the quality list unless no
/// stream publishes a height at all.
List<int> realQualityHeights(List<VideoStream> streams) {
  final Set<int> heights = <int>{};
  for (final VideoStream stream in streams) {
    final int rank = stream.qualityRank;
    if (rank > 0) heights.add(rank);
  }
  if (heights.isEmpty && streams.isNotEmpty) {
    return <int>[0];
  }
  final List<int> sorted = heights.toList()
    ..sort((int a, int b) => b.compareTo(a));
  return sorted;
}

String qualityLabel(int height) => height > 0 ? '${height}p' : '';

/// Chooses one stream index from [streams] (sorted highest height first).
///
/// Order of trust: exact default height, exact fallback height, nearest lower
/// than the default, nearest above it, then the highest available. This is
/// used only at selection time; playback never changes quality by itself.
int pickQualityIndex({
  required List<VideoStream> streams,
  String? preferredQuality,
  String? fallbackQuality,
  bool dataSaver = false,
}) {
  if (streams.isEmpty) return -1;
  final int target = VideoStream.rankOf(preferredQuality ?? '');
  if (target <= 0) {
    // No default quality: the highest available (capped by data saver).
    if (dataSaver) return _matchHeight(streams, 480);
    return 0;
  }
  final int exact = _exactHeight(streams, target);
  if (exact >= 0) return exact;
  final int fallback = VideoStream.rankOf(fallbackQuality ?? '');
  if (fallback > 0) {
    final int fallbackExact = _exactHeight(streams, fallback);
    if (fallbackExact >= 0) return fallbackExact;
  }
  final int lower = _nearestBelow(streams, target);
  if (lower >= 0) return lower;
  final int above = _nearestAbove(streams, target);
  if (above >= 0) return above;
  return 0;
}

/// Chooses one quality entry index for the quality-as-server catalogue.
///
/// [qualities] are the declared labels in display order (highest first).
/// The default quality wins when present, then the fallback quality, then the
/// nearest lower, then the nearest above, then the highest.
int pickQualityServerIndex({
  required List<String> qualities,
  String? preferredQuality,
  String? fallbackQuality,
  bool dataSaver = false,
}) {
  if (qualities.isEmpty) return -1;
  final List<VideoStream> proxies = <VideoStream>[
    for (int i = 0; i < qualities.length; i++)
      VideoStream(
        url: '$i',
        quality: qualities[i],
        format: VideoFormat.other,
      ),
  ];
  return pickQualityIndex(
    streams: proxies,
    preferredQuality: preferredQuality,
    fallbackQuality: fallbackQuality,
    dataSaver: dataSaver,
  );
}

/// Labels for the quality-as-server list: normalised quality labels in the
/// given order, with « (2)», « (3)» added when the same quality repeats.
List<String> qualityServerLabels(List<String> rawQualities) {
  final Map<String, int> counts = <String, int>{};
  return <String>[
    for (final String raw in rawQualities)
      () {
        final String base = normalizedQualityLabel(raw).isEmpty
            ? 'auto'
            : normalizedQualityLabel(raw);
        final int count = (counts[base] ?? 0) + 1;
        counts[base] = count;
        return count == 1 ? base : '$base ($count)';
      }(),
  ];
}

int _exactHeight(List<VideoStream> streams, int height) {
  for (int i = 0; i < streams.length; i++) {
    if (streams[i].qualityRank == height) return i;
  }
  return -1;
}

int _nearestBelow(List<VideoStream> streams, int target) {
  int best = -1;
  int bestRank = -1;
  for (int i = 0; i < streams.length; i++) {
    final int rank = streams[i].qualityRank;
    if (rank <= 0 || rank >= target) continue;
    if (rank > bestRank) {
      bestRank = rank;
      best = i;
    }
  }
  return best;
}

int _nearestAbove(List<VideoStream> streams, int target) {
  int best = -1;
  int bestRank = 1 << 30;
  for (int i = 0; i < streams.length; i++) {
    final int rank = streams[i].qualityRank;
    if (rank <= target) continue;
    if (rank < bestRank) {
      bestRank = rank;
      best = i;
    }
  }
  return best;
}

int _matchHeight(List<VideoStream> streams, int target) {
  final int exact = _exactHeight(streams, target);
  if (exact >= 0) return exact;
  final int lower = _nearestBelow(streams, target);
  if (lower >= 0) return lower;
  final int above = _nearestAbove(streams, target);
  if (above >= 0) return above;
  return 0;
}

/// The index in [streams] for a chosen real quality height; keeps the first
/// stream with that height.
int streamIndexForHeight(List<VideoStream> streams, int height) {
  if (height <= 0) return streams.isEmpty ? -1 : 0;
  final int exact = _exactHeight(streams, height);
  return exact >= 0 ? exact : pickQualityIndex(streams: streams, preferredQuality: '${height}p');
}

// ------------------------------------------------------------------ servers

/// When playback stops moving for this long it counts as a stall and the
/// player shows the stalled state with a retry action. It never switches.
const Duration stallThreshold = Duration(seconds: 8);

/// Where a long-press boost settles after it is held: x2 first, then x3.
const double boostStepOne = 2;
const double boostStepTwo = 3;
const Duration boostSecondStepAfter = Duration(milliseconds: 900);

/// Whether the player controls belong on screen right now.
bool shouldShowControls({
  required bool overlay,
  required bool playing,
  required bool ready,
  required bool loading,
  required bool buffering,
  required bool error,
  required bool locked,
}) {
  if (locked) return false;
  return overlay || !playing || !ready || loading || buffering || error;
}

double nextBoostRate(double heldForMs, {bool secondStep = true}) =>
    secondStep && heldForMs >= boostSecondStepAfter.inMilliseconds
    ? boostStepTwo
    : boostStepOne;
