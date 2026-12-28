// ignore_for_file: prefer_initializing_formals

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/sources/failures/anime_failure.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/sources/stream_resolver.dart';
import 'package:anilord/core/sources/support/episode_number.dart';
import 'package:anilord/features/downloads/data/download_service.dart';
import 'package:anilord/features/downloads/domain/download_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';

/// Every reason a download action can fail, each with one stable user-facing
/// code (D1–D11) shown in parentheses at the end of its short message.
///
/// The codes are documented in README.md. They are plain error codes, not a
/// diagnostic tool: the message is localized and the code only says which
/// stage failed.
enum DownloadActionFailure {
  /// D1: no network connection.
  offline,

  /// D2: the source failed or answered with an unusable error.
  sourceUnavailable,

  /// D3: no episode in the work matches the feed reference.
  episodeNotFound,

  /// D4: the episode resolved but publishes no playable stream.
  noLinks,

  /// D5: neither the preferred nor the fallback quality is published.
  qualityUnavailable,

  /// D6: not enough free storage for the file.
  noSpace,

  /// D7: Wi-Fi-only setting blocks the start on mobile data.
  wifiOnly,

  /// D8: a notification/battery/foreground-service restriction matters.
  permission,

  /// D9: the source is disabled in config or removed.
  sourceDisabled,

  /// D10: adult content hidden by the content settings.
  adultHidden,

  /// D11: last resort; still carries a code.
  unknown,
}

extension DownloadActionFailureX on DownloadActionFailure {
  /// Stable code shown in parentheses, D1 through D11.
  String get code => 'D${index + 1}';

  /// Short localized message without the code.
  String title(AppLocalizations l10n) => switch (this) {
    DownloadActionFailure.offline => l10n.downloadOffline,
    DownloadActionFailure.sourceUnavailable => l10n.downloadSourceUnavailable,
    DownloadActionFailure.episodeNotFound => l10n.downloadEpisodeNotFound,
    DownloadActionFailure.noLinks => l10n.downloadNoLinks,
    DownloadActionFailure.qualityUnavailable => l10n.downloadQualityUnavailable,
    DownloadActionFailure.noSpace => l10n.downloadStorageFull,
    DownloadActionFailure.wifiOnly => l10n.downloadWifiOnly,
    DownloadActionFailure.permission => l10n.downloadPermissionNeeded,
    DownloadActionFailure.sourceDisabled => l10n.downloadSourceDisabled,
    DownloadActionFailure.adultHidden => l10n.downloadAdultHidden,
    DownloadActionFailure.unknown => l10n.downloadUnknown,
  };

  /// Localized message ending with the stable code, e.g. «تعذّر التنزيل (D11)».
  String message(AppLocalizations l10n) => '${title(l10n)} ($code)';
}

/// Thrown by the coordinator with the precise cause of a failed action.
class DownloadActionException implements Exception {
  const DownloadActionException(this.failure);

  final DownloadActionFailure failure;

  @override
  String toString() => 'DownloadActionException(${failure.name}, ${failure.code})';
}

/// A lightweight episode reference as a feed or card carries it.
class DownloadEpisodeQuery {
  const DownloadEpisodeQuery({
    required this.episodeRef,
    required this.episodeNumber,
    String? episodeTitle,
    Duration? duration,
    String? animeTitle,
    bool isMovie = false,
  }) : episodeTitle = episodeTitle,
       duration = duration,
       animeTitle = animeTitle,
       isMovie = isMovie;

  final EpisodeRef episodeRef;
  final int episodeNumber;
  final String? episodeTitle;
  final Duration? duration;
  final String? animeTitle;
  final bool isMovie;
}

/// Parsed episode number identity: an optional season and a decimal-aware
/// episode number. Used only for tolerant matching, never for display.
class EpisodeToken {
  const EpisodeToken({this.season, this.number, this.isSpecial = false});

  final int? season;
  final double? number;
  final bool isSpecial;

  bool get isEmpty => season == null && number == null && !isSpecial;

  @override
  String toString() => 'EpisodeToken(season=$season, number=$number, special=$isSpecial)';
}

const Map<String, int> _arabicSeasons = <String, int>{
  'الاول': 1,
  'الأول': 1,
  'اول': 1,
  'أول': 1,
  'الثاني': 2,
  'الثانى': 2,
  'الثانيه': 2,
  'الثالث': 3,
  'الرابع': 4,
  'الخامس': 5,
  'السادس': 6,
  'السابع': 7,
  'الثامن': 8,
  'التاسع': 9,
  'العاشر': 10,
};

const Map<String, int> _englishSeasons = <String, int>{
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
  'ten': 10,
};

/// Reads a season/episode identity out of a key or a title.
///
/// Understands `S2E05`, `2x05`, `Season 2 Episode 5`, «الموسم الثاني الحلقة 5»,
/// decimal episodes such as `12.5`, `EP 7`, `الحلقة ١٢`, and special markers
/// such as «خاصة», `special` and `OVA`. A season offset is kept separately
/// from the number so `S2E1` never matches season 1 episode 1.
EpisodeToken parseEpisodeToken({
  String? key,
  String? title,
  String? animeTitle,
  int? number,
  bool isMovie = false,
}) {
  final String fullText = normalizeDigits(
    '${animeTitle ?? ''} ${title ?? ''} ${key ?? ''}'.trim(),
  ).toLowerCase();
  final bool special = RegExp(
    r'(?:\bspecial\b|\bova\b|\bfilm\b|\bmovie\b|خاص[هة]|أوفا|اوفا|فيلم)',
  ).hasMatch(fullText);

  EpisodeToken read(String raw) {
    final String text = normalizeDigits(raw).toLowerCase().trim();
    if (text.isEmpty) return const EpisodeToken();
    int? season;
    double? episode;
    RegExpMatch? m = RegExp(
      r'\bs\s*(\d{1,2})\s*[._ -]?\s*e\s*(\d{1,4}(?:\.\d+)?)',
    ).firstMatch(text);
    if (m != null) {
      season = int.tryParse(m.group(1)!);
      episode = double.tryParse(m.group(2)!);
    }
    m ??= RegExp(r'\b(\d{1,2})\s*x\s*(\d{1,4}(?:\.\d+)?)').firstMatch(text);
    if (m != null) {
      season ??= int.tryParse(m.group(1)!);
      episode ??= double.tryParse(m.group(2)!);
    }
    if (season == null) {
      m = RegExp(r'(?:season|الموسم)\s*#?\s*(\d{1,2})').firstMatch(text);
      if (m != null) season = int.tryParse(m.group(1)!);
      if (season == null) {
        for (final MapEntry<String, int> entry in _arabicSeasons.entries) {
          if (text.contains('الموسم ${entry.key}')) {
            season = entry.value;
            break;
          }
        }
      }
      if (season == null) {
        for (final MapEntry<String, int> entry in _englishSeasons.entries) {
          if (RegExp('season\\s+${entry.key}\\b').hasMatch(text)) {
            season = entry.value;
            break;
          }
        }
      }
    }
    if (episode == null) {
      // Prefer a labelled match with a decimal part (`الحلقة 12.5`) over a
      // shorter match at the start (`e12-5`).
      final Iterable<RegExpMatch> matches = RegExp(
        r'(?:الحلق[هة]|حلق[هة]|episode|\bep\b|\be)\s*[.:#_-]?\s*(\d{1,4}(?:\.\d+)?)',
      ).allMatches(text);
      for (final RegExpMatch match in matches) {
        final double? value = double.tryParse(match.group(1)!);
        if (value != null && (episode == null || value % 1 != 0)) {
          episode = value;
        }
      }
    }
    if (episode == null) {
      // A key that is only a number (`12`, `12.5`) or ends in one (`ep-12.5`).
      m = RegExp(r'(?:^|[^0-9])(\d{1,4}(?:\.\d+)?)\s*$').firstMatch(text);
      if (m != null) episode = double.tryParse(m.group(1)!);
    }
    return EpisodeToken(season: season, number: episode);
  }

  final EpisodeToken fromTitle = read(title ?? '');
  final EpisodeToken fromKey = read(key ?? '');
  int? season = fromTitle.season ?? fromKey.season;
  double? episode = fromTitle.number ?? fromKey.number;
  if (episode == null && number != null && number > 0) {
    episode = number.toDouble();
  }
  if (episode == null && isMovie) episode = 1;
  if (season != null && season <= 0) season = null;
  if (episode != null && episode <= 0) episode = null;
  return EpisodeToken(season: season, number: episode, isSpecial: special);
}

String _normalizeTitle(String? raw) {
  if (raw == null) return '';
  final StringBuffer out = StringBuffer();
  for (final int code in normalizeDigits(raw.toLowerCase()).runes) {
    if (code >= 0x064B && code <= 0x0652) continue;
    if (code == 0x0640) continue;
    switch (code) {
      case 0x0623:
      case 0x0625:
      case 0x0622:
        out.writeCharCode(0x0627);
      case 0x0649:
        out.writeCharCode(0x064A);
      case 0x0629:
        out.writeCharCode(0x0647);
      default:
        final bool isWord =
            (code >= 0x30 && code <= 0x39) ||
            (code >= 0x61 && code <= 0x7A) ||
            (code >= 0x0621 && code <= 0x064A);
        if (isWord) out.writeCharCode(code);
    }
  }
  return out.toString();
}

/// Title similarity from 0 to 1, tolerant of Arabic letter variants, spacing
/// and punctuation. Empty titles never match.
double episodeTitleSimilarity(String? a, String? b) {
  final String left = _normalizeTitle(a);
  final String right = _normalizeTitle(b);
  if (left.isEmpty || right.isEmpty) return 0;
  if (left == right) return 1;
  if (left.contains(right) || right.contains(left)) {
    final int shorter = left.length < right.length ? left.length : right.length;
    final int longer = left.length < right.length ? right.length : left.length;
    return 0.7 + 0.25 * (shorter / longer);
  }
  final List<String> aTokens = left
      .split(RegExp(r'[^0-9a-z\u0621-\u064A]+'))
      .where((String s) => s.length > 1)
      .toList();
  final List<String> bTokens = right
      .split(RegExp(r'[^0-9a-z\u0621-\u064A]+'))
      .where((String s) => s.length > 1)
      .toList();
  if (aTokens.isEmpty || bTokens.isEmpty) return 0;
  final Set<String> aSet = aTokens.toSet();
  final Set<String> bSet = bTokens.toSet();
  final int common = aSet.intersection(bSet).length;
  final int union = aSet.union(bSet).length;
  return union == 0 ? 0 : common / union;
}

bool _sameNumber(double? a, double? b) {
  if (a == null || b == null) return false;
  if ((a - b).abs() < 0.0001) return true;
  // A decimal special 12.5 never equals the whole episode 12 or 13.
  return false;
}

/// Finds the full episode in the work's list with tolerant matching.
///
/// Order: exact id/ref, then normalized number together with season (or a
/// decimal/special marker), then title similarity. Duplicate number candidates
/// are disambiguated by title similarity; if they still cannot be told apart
/// the lookup fails with D3 instead of silently picking a wrong episode.
Episode matchEpisodeInList(
  List<Episode> episodes, {
  required DownloadEpisodeQuery query,
  String? animeTitle,
}) {
  if (episodes.isEmpty) {
    throw const DownloadActionException(DownloadActionFailure.episodeNotFound);
  }
  final EpisodeRef wanted = query.episodeRef;

  // 1. Exact reference identity.
  for (final Episode episode in episodes) {
    if (episode.ref == wanted) return episode;
  }
  for (final Episode episode in episodes) {
    if (episode.ref.opaque == wanted.opaque) return episode;
  }
  if (wanted.key.isNotEmpty) {
    for (final Episode episode in episodes) {
      if (episode.ref.sourceId == wanted.sourceId &&
          episode.ref.key == wanted.key &&
          (episode.ref.animeKey == wanted.animeKey ||
              wanted.animeKey.isEmpty ||
              episode.ref.animeKey.isEmpty)) {
        return episode;
      }
    }
  }

  Episode withFeedExtras(Episode episode) {
    if (episode.duration == null && query.duration != null) {
      return episode.copyWith(duration: query.duration);
    }
    return episode;
  }

  final EpisodeToken qToken = parseEpisodeToken(
    key: wanted.key,
    title: query.episodeTitle,
    animeTitle: query.animeTitle ?? animeTitle,
    number: query.episodeNumber,
    isMovie: query.isMovie,
  );

  final List<Episode> sameNumber = <Episode>[];
  final List<Episode> sameSeason = <Episode>[];
  for (final Episode episode in episodes) {
    final EpisodeToken eToken = parseEpisodeToken(
      key: episode.ref.key,
      title: episode.title,
      animeTitle: animeTitle,
      number: episode.number,
      isMovie: query.isMovie,
    );
    final bool seasonKnown = qToken.season != null && eToken.season != null;
    if (seasonKnown && qToken.season != eToken.season) {
      // A different explicit season never matches, even with a close number.
      continue;
    }
    final bool numberMatch = _sameNumber(qToken.number, eToken.number) ||
        (qToken.number != null &&
            episode.number > 0 &&
            qToken.number == episode.number.toDouble());
    if (numberMatch && qToken.number != null) {
      if (seasonKnown) {
        sameSeason.add(episode);
      } else {
        sameNumber.add(episode);
      }
      continue;
    }
    // Specials without a usable number match by special marker.
    if (qToken.isSpecial && eToken.isSpecial && qToken.number == null) {
      sameSeason.add(episode);
    }
  }

  final List<Episode> candidates = sameSeason.isNotEmpty ? sameSeason : sameNumber;

  // Season offset: when the feed says season 2 episode 1 and the list's titles
  // name that season, `sameSeason` caught it via the parsed title. When the
  // list has no season marker at all but the feed has a season, only the same
  // number without a conflicting season is accepted (handled above).
  if (candidates.length == 1) return withFeedExtras(candidates.single);
  if (candidates.length > 1) {
    final Episode? picked = _disambiguateByTitle(
      candidates,
      query: query,
      animeTitle: animeTitle,
    );
    if (picked != null) return withFeedExtras(picked);
    throw const DownloadActionException(DownloadActionFailure.episodeNotFound);
  }

  // 3. Title similarity for references whose key/number carries nothing.
  final List<Episode> titled = <Episode>[];
  final String? queryTitle = query.episodeTitle;
  if (queryTitle != null && queryTitle.trim().isNotEmpty) {
    for (final Episode episode in episodes) {
      final double primary = episodeTitleSimilarity(queryTitle, episode.title);
      final double withAnime = episodeTitleSimilarity(
        '${query.animeTitle ?? animeTitle ?? ''} $queryTitle',
        '${animeTitle ?? ''} ${episode.title ?? ''}',
      );
      final double score = primary > withAnime ? primary : withAnime;
      if (score >= 0.62) titled.add(episode);
    }
  }
  if (titled.length == 1) return withFeedExtras(titled.single);
  if (titled.length > 1) {
    final Episode? picked = _disambiguateByTitle(
      titled,
      query: query,
      animeTitle: animeTitle,
    );
    if (picked != null) return withFeedExtras(picked);
    throw const DownloadActionException(DownloadActionFailure.episodeNotFound);
  }

  // 4. A film or a single-episode work with no usable identity: the sole row
  // is unambiguous. Never do this for a multi-episode series.
  final bool movieLike = query.isMovie || qToken.isSpecial;
  if (episodes.length == 1 &&
      (movieLike || qToken.number == null || animeTitle != null)) {
    final Episode only = episodes.single;
    final EpisodeToken onlyToken = parseEpisodeToken(
      key: only.ref.key,
      title: only.title,
      animeTitle: animeTitle,
      number: only.number,
      isMovie: query.isMovie,
    );
    if (!(qToken.season != null &&
        onlyToken.season != null &&
        qToken.season != onlyToken.season)) {
      return withFeedExtras(only);
    }
  }

  throw const DownloadActionException(DownloadActionFailure.episodeNotFound);
}

Episode? _disambiguateByTitle(
  List<Episode> candidates, {
  required DownloadEpisodeQuery query,
  String? animeTitle,
}) {
  final String? title = query.episodeTitle;
  if (title == null || title.trim().isEmpty) return null;
  double best = -1;
  Episode? winner;
  int ties = 0;
  for (final Episode episode in candidates) {
    final double score = episodeTitleSimilarity(title, episode.title);
    if (score > best + 0.0001) {
      best = score;
      winner = episode;
      ties = 1;
    } else if ((score - best).abs() <= 0.0001) {
      ties++;
    }
  }
  if (winner != null && best >= 0.62 && ties == 1) return winner;
  return null;
}

/// The one coordinator every download entry point routes through.
///
/// It takes a lightweight episode reference (what a Latest card or feed item
/// carries), resolves the missing details lazily, matches the episode in the
/// work's list with [matchEpisodeInList], and never depends on a widget
/// context, so the work finishes even when the popup that started it closes
/// first. Every failure is a [DownloadActionFailure] with a stable code.
class DownloadCoordinator {
  DownloadCoordinator({
    required Future<List<Episode>> Function(AnimeRef anime) loadEpisodes,
    required Future<List<ResolvedServer>> Function(EpisodeRef ref) checkServers,
    required Future<DownloadService> Function() service,
    required DownloadPreferences Function() preferences,
    Future<bool> Function()? isOnline,
    Future<bool> Function()? onWifi,
    bool Function()? hasPermission,
    bool Function(String sourceId)? sourceEnabled,
    bool Function(AnimeSummary anime)? adultHidden,
  }) : _loadEpisodes = loadEpisodes,
       _checkServers = checkServers,
       _service = service,
       _preferences = preferences,
       _isOnline = isOnline,
       _onWifi = onWifi,
       _hasPermission = hasPermission,
       _sourceEnabled = sourceEnabled,
       _adultHidden = adultHidden;

  final Future<List<Episode>> Function(AnimeRef anime) _loadEpisodes;
  final Future<List<ResolvedServer>> Function(EpisodeRef ref) _checkServers;
  final Future<DownloadService> Function() _service;
  final DownloadPreferences Function() _preferences;
  final Future<bool> Function()? _isOnline;
  final Future<bool> Function()? _onWifi;
  final bool Function()? _hasPermission;
  final bool Function(String sourceId)? _sourceEnabled;
  final bool Function(AnimeSummary anime)? _adultHidden;

  DownloadPreferences get preferences => _preferences();

  void _checkSourceAndAdult(AnimeSummary anime, String sourceId) {
    if (_sourceEnabled != null && !_sourceEnabled(sourceId)) {
      throw const DownloadActionException(DownloadActionFailure.sourceDisabled);
    }
    if (_adultHidden != null && _adultHidden(anime)) {
      throw const DownloadActionException(DownloadActionFailure.adultHidden);
    }
  }

  Future<bool> get online async {
    final Future<bool> Function()? check = _isOnline;
    if (check != null) {
      try {
        return await check();
      } on Object {
        return true;
      }
    }
    try {
      final List<ConnectivityResult> results =
          await Connectivity().checkConnectivity();
      return results.any((ConnectivityResult r) => r != ConnectivityResult.none);
    } on Object {
      return true;
    }
  }

  Future<bool> get onWifi async {
    final Future<bool> Function()? check = _onWifi;
    if (check != null) {
      try {
        return await check();
      } on Object {
        return true;
      }
    }
    try {
      final List<ConnectivityResult> results =
          await Connectivity().checkConnectivity();
      return results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
    } on Object {
      return true;
    }
  }

  Future<void> _checkNetwork({required bool allowMobileOnce}) async {
    if (!await online) {
      throw const DownloadActionException(DownloadActionFailure.offline);
    }
    final DownloadPreferences prefs = _preferences();
    if (!allowMobileOnce && prefs.wifiOnly && !await onWifi) {
      throw const DownloadActionException(DownloadActionFailure.wifiOnly);
    }
    if (_hasPermission != null && !_hasPermission()) {
      throw const DownloadActionException(DownloadActionFailure.permission);
    }
  }

  DownloadActionFailure _failureFrom(Object error) {
    if (error is DownloadActionException) return error.failure;
    if (error is RestrictedContentFailure) {
      return DownloadActionFailure.adultHidden;
    }
    if (error is NetworkFailure) return DownloadActionFailure.offline;
    if (error is NoServersFailure) return DownloadActionFailure.noLinks;
    if (error is SourceUnavailableFailure) {
      return DownloadActionFailure.sourceUnavailable;
    }
    if (error is NotFoundFailure) return DownloadActionFailure.noLinks;
    if (error is PlatformException) {
      final String text =
          '${error.code} ${error.message ?? ''}'.toLowerCase();
      if (text.contains('permission') ||
          text.contains('foreground') ||
          text.contains('battery') ||
          text.contains('security')) {
        return DownloadActionFailure.permission;
      }
    }
    final String text = error.toString().toLowerCase();
    if (text.contains('foregroundservicestartnotallowed') ||
        text.contains('securityexception') ||
        text.contains('foreground service') ||
        text.contains('battery optimization')) {
      return DownloadActionFailure.permission;
    }
    return DownloadActionFailure.unknown;
  }

  DownloadActionFailure _failureFromAnime(AnimeFailure failure) {
    if (failure is RestrictedContentFailure) {
      return DownloadActionFailure.adultHidden;
    }
    if (failure is NetworkFailure) return DownloadActionFailure.offline;
    if (failure is NoServersFailure) return DownloadActionFailure.noLinks;
    if (failure is SourceUnavailableFailure) {
      return DownloadActionFailure.sourceUnavailable;
    }
    if (failure is NotFoundFailure) {
      // The source itself is missing from the repository. A missing episode
      // inside a working source is handled by the matching stage (D3).
      return DownloadActionFailure.sourceUnavailable;
    }
    return DownloadActionFailure.sourceUnavailable;
  }

  /// Resolves the full episode from the feed's lightweight reference.
  Future<Episode> resolveEpisode({
    required EpisodeRef episodeRef,
    required AnimeRef animeRef,
    required int episodeNumber,
    String? episodeTitle,
    Duration? duration,
    AnimeSummary? anime,
    String? animeTitle,
    bool isMovie = false,
  }) async {
    if (anime != null) {
      _checkSourceAndAdult(anime, episodeRef.sourceId);
    } else if (_sourceEnabled != null &&
        !_sourceEnabled(episodeRef.sourceId)) {
      throw const DownloadActionException(DownloadActionFailure.sourceDisabled);
    }
    List<Episode> episodes;
    try {
      episodes = await _loadEpisodes(animeRef);
    } on AnimeFailure catch (failure) {
      throw DownloadActionException(_failureFromAnime(failure));
    } on DownloadActionException {
      rethrow;
    } on Object {
      throw const DownloadActionException(
        DownloadActionFailure.sourceUnavailable,
      );
    }
    return matchEpisodeInList(
      episodes,
      query: DownloadEpisodeQuery(
        episodeRef: episodeRef,
        episodeNumber: episodeNumber,
        episodeTitle: episodeTitle,
        duration: duration,
        animeTitle: animeTitle ?? anime?.title,
        isMovie: isMovie || anime?.type.name == 'movie',
      ),
      animeTitle: animeTitle ?? anime?.title,
    );
  }

  /// Resolves a whole title's episode list for the multi-episode paths.
  Future<List<Episode>> resolveEpisodes(
    AnimeRef animeRef, {
    AnimeSummary? anime,
  }) async {
    if (anime != null) {
      _checkSourceAndAdult(anime, animeRef.sourceId);
    } else if (_sourceEnabled != null && !_sourceEnabled(animeRef.sourceId)) {
      throw const DownloadActionException(DownloadActionFailure.sourceDisabled);
    }
    try {
      final List<Episode> episodes = await _loadEpisodes(animeRef);
      if (episodes.isEmpty) {
        throw const DownloadActionException(
          DownloadActionFailure.episodeNotFound,
        );
      }
      return episodes;
    } on DownloadActionException {
      rethrow;
    } on AnimeFailure catch (failure) {
      throw DownloadActionException(_failureFromAnime(failure));
    } on Object {
      throw const DownloadActionException(
        DownloadActionFailure.sourceUnavailable,
      );
    }
  }

  Future<List<ResolvedServer>> _serversFor(EpisodeRef ref) async {
    List<ResolvedServer> servers;
    try {
      servers = await _checkServers(ref);
    } on DownloadActionException {
      rethrow;
    } on AnimeFailure catch (failure) {
      throw DownloadActionException(_failureFromAnime(failure));
    } on Object {
      throw const DownloadActionException(
        DownloadActionFailure.sourceUnavailable,
      );
    }
    if (servers.isEmpty ||
        !servers.any((ResolvedServer server) => server.streams.isNotEmpty)) {
      throw const DownloadActionException(DownloadActionFailure.noLinks);
    }
    return servers;
  }

  /// Chooses the preferred quality, silently falling back to the configured
  /// fallback when allowed. Returns D5 when neither exists.
  DownloadQuality chooseDefaultQuality(
    List<ResolvedServer> servers,
    DownloadPreferences prefs,
  ) {
    final Set<int> heights = <int>{};
    bool sawUnknown = false;
    for (final ResolvedServer server in servers) {
      for (final ResolvedStream stream in server.streams) {
        if (stream.qualityRank > 0) {
          heights.add(stream.qualityRank);
        } else {
          sawUnknown = true;
        }
      }
    }
    if (heights.isEmpty) {
      if (sawUnknown) return prefs.quality;
      throw const DownloadActionException(DownloadActionFailure.noLinks);
    }
    if (heights.contains(prefs.quality.height)) return prefs.quality;
    if (heights.contains(prefs.fallbackQuality.height)) {
      return prefs.fallbackQuality;
    }
    throw const DownloadActionException(
      DownloadActionFailure.qualityUnavailable,
    );
  }

  Future<DownloadStart> _startEngine({
    required AnimeSummary anime,
    required Episode episode,
    required DownloadQuality quality,
    required bool allowMobileOnce,
    String? fileName,
    String? qualityLabel,
    int? chosenHeight,
    String? entryTag,
  }) async {
    try {
      final DownloadService service = await _service();
      final DownloadStart started = await service.start(
        anime: anime,
        episode: episode,
        quality: quality,
        fileName: fileName,
        qualityLabel: qualityLabel,
        chosenHeight: chosenHeight,
        entryTag: entryTag,
        allowMobileData: allowMobileOnce,
      );
      switch (started) {
        case DownloadStart.started:
        case DownloadStart.exists:
          return started;
        case DownloadStart.insufficientSpace:
          throw const DownloadActionException(DownloadActionFailure.noSpace);
        case DownloadStart.failed:
          throw const DownloadActionException(DownloadActionFailure.unknown);
      }
    } on DownloadActionException {
      rethrow;
    } on Object catch (error) {
      throw DownloadActionException(_failureFrom(error));
    }
  }

  /// Tap on a feed/card download button: quick download with the default
  /// quality from Settings.
  Future<DownloadStart> quickDownload({
    required AnimeSummary anime,
    required EpisodeRef episodeRef,
    required int episodeNumber,
    String? episodeTitle,
    Duration? duration,
    String? fileName,
    bool allowMobileOnce = false,
  }) async {
    try {
      _checkSourceAndAdult(anime, episodeRef.sourceId);
      await _checkNetwork(allowMobileOnce: allowMobileOnce);
      final Episode episode = await resolveEpisode(
        episodeRef: episodeRef,
        animeRef: anime.ref,
        episodeNumber: episodeNumber,
        episodeTitle: episodeTitle,
        duration: duration,
        anime: anime,
      );
      final List<ResolvedServer> servers = await _serversFor(episode.ref);
      final DownloadQuality quality = chooseDefaultQuality(
        servers,
        _preferences(),
      );
      return await _startEngine(
        anime: anime,
        episode: episode,
        quality: quality,
        allowMobileOnce: allowMobileOnce,
        fileName: fileName,
      );
    } on DownloadActionException {
      rethrow;
    } on Object catch (error) {
      throw DownloadActionException(_failureFrom(error));
    }
  }

  /// Long press: resolves the lightweight reference and hands the full
  /// episode to the options popup.
  Future<Episode> prepareOptions({
    required EpisodeRef episodeRef,
    required AnimeRef animeRef,
    required int episodeNumber,
    String? episodeTitle,
    Duration? duration,
    AnimeSummary? anime,
    String? animeTitle,
    bool isMovie = false,
  }) => resolveEpisode(
    episodeRef: episodeRef,
    animeRef: animeRef,
    episodeNumber: episodeNumber,
    episodeTitle: episodeTitle,
    duration: duration,
    anime: anime,
    animeTitle: animeTitle,
    isMovie: isMovie,
  );

  /// Starts an episode with the exact quality the options popup chose. Still
  /// checks source gates, connectivity, Wi-Fi-only and storage/start results.
  Future<DownloadStart> startChosen({
    required AnimeSummary anime,
    required Episode episode,
    required DownloadQuality quality,
    String? fileName,
    String? qualityLabel,
    int? chosenHeight,
    String? entryTag,
    bool allowMobileOnce = false,
  }) async {
    try {
      _checkSourceAndAdult(anime, episode.ref.sourceId);
      await _checkNetwork(allowMobileOnce: allowMobileOnce);
      // The episode is already resolved by the popup; verify a playable link
      // exists before creating the task, so no generic failure appears later.
      await _serversFor(episode.ref);
      return await _startEngine(
        anime: anime,
        episode: episode,
        quality: quality,
        allowMobileOnce: allowMobileOnce,
        fileName: fileName,
        qualityLabel: qualityLabel,
        chosenHeight: chosenHeight,
        entryTag: entryTag,
      );
    } on DownloadActionException {
      rethrow;
    } on Object catch (error) {
      throw DownloadActionException(_failureFrom(error));
    }
  }
}
