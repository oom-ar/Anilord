import 'dart:async';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/sources/failures/anime_failure.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/sources/stream_resolver.dart';
import 'package:anilord/features/downloads/data/download_coordinator.dart';
import 'package:anilord/features/downloads/data/download_service.dart';
import 'package:anilord/features/downloads/domain/download_item.dart';
import 'package:anilord/features/downloads/domain/download_preferences.dart';
import 'package:anilord/features/downloads/domain/download_rules.dart';
import 'package:anilord/features/downloads/presentation/download_actions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const AnimeSummary _catalogueAnime = AnimeSummary(
  ref: AnimeRef(sourceId: 'catalogue', key: 'anime-123', path: '/anime/one'),
  title: 'قاتل الشياطين',
  coverUrl: '',
);

const AnimeSummary _cartoonAnime = AnimeSummary(
  ref: AnimeRef(sourceId: 'cartoon-sp', key: 'work-88'),
  title: 'مغامرات الكرتون',
  coverUrl: '',
);

const EpisodeRef _catalogueFeedRef = EpisodeRef(
  sourceId: 'catalogue',
  animeKey: 'anime-123',
  key: 'episode-7-id',
  animePath: '/anime/one',
);

const EpisodeRef _cartoonFeedRef = EpisodeRef(
  sourceId: 'cartoon-sp',
  animeKey: 'work-88',
  key: 'ep-55',
);

ResolvedServer _server(List<String> qualities) => ResolvedServer(
  streams: <ResolvedStream>[
    for (final String quality in qualities)
      ResolvedStream(
        url: 'https://media.invalid/$quality.mp4',
        quality: quality,
        format: VideoFormat.mp4,
        headers: const <String, String>{},
      ),
  ],
);

class _FakeService implements DownloadService {
  DownloadStart result = DownloadStart.started;
  Object? error;
  final List<Map<String, Object?>> calls = <Map<String, Object?>>[];

  @override
  Future<DownloadStart> start({
    required AnimeSummary anime,
    required Episode episode,
    DownloadQuality? quality,
    String? fileName,
    String? qualityLabel,
    int? chosenHeight,
    String? entryTag,
    bool allowMobileData = false,
  }) async {
    calls.add(<String, Object?>{
      'episode': episode.ref.opaque,
      'quality': quality,
      'fileName': fileName,
      'allowMobileData': allowMobileData,
    });
    if (error != null) throw error!;
    return result;
  }

  @override
  List<DownloadItem> get items => const <DownloadItem>[];

  @override
  Stream<List<DownloadItem>> watch() => const Stream<List<DownloadItem>>.empty();

  @override
  Future<void> restore() async {}
  @override
  Future<void> startMany({
    required AnimeSummary anime,
    required List<Episode> episodes,
    DownloadQuality? quality,
    Map<String, String>? fileNames,
  }) async {}
  @override
  Future<void> pause(String id) async {}
  @override
  Future<void> resume(String id) async {}
  @override
  Future<void> cancel(String id) async {}
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> deleteGroup(AnimeRef anime) async {}
  @override
  Future<void> deleteEverything() async {}
  @override
  Future<void> pauseAll() async {}
  @override
  Future<void> resumeAll() async {}
  @override
  Future<void> onEpisodeWatched(EpisodeRef episode) async {}
  @override
  DownloadItem? completedFor(EpisodeRef episode) => null;
  @override
  Future<int> usedBytes() async => 0;
  @override
  void applyPreferences(DownloadPreferences preferences) {}
  @override
  Future<void> begin() async {}

  @override
  Future<void> checkSmartQueue() async {}
  @override
  void dispose() {}
}

DownloadCoordinator _coordinator({
  required _FakeService service,
  List<Episode> episodes = const <Episode>[],
  List<ResolvedServer>? servers,
  DownloadPreferences prefs = const DownloadPreferences(
    quality: DownloadQuality.p1080,
    fallbackQuality: DownloadQuality.p480,
    wifiOnly: false,
  ),
  bool online = true,
  bool wifi = true,
  bool? permitted,
  bool sourceEnabled = true,
  bool adultHidden = false,
  Future<List<Episode>> Function(AnimeRef anime)? loadEpisodes,
  Future<List<ResolvedServer>> Function(EpisodeRef ref)? checkServers,
}) => DownloadCoordinator(
  loadEpisodes: loadEpisodes ?? (AnimeRef _) async => episodes,
  checkServers:
      checkServers ??
      (EpisodeRef _) async =>
          servers ?? <ResolvedServer>[_server(<String>['1080p', '480p'])],
  service: () async => service,
  preferences: () => prefs,
  isOnline: () async => online,
  onWifi: () async => wifi,
  hasPermission: permitted == null ? null : () => permitted,
  sourceEnabled: (String _) => sourceEnabled,
  adultHidden: (AnimeSummary _) => adultHidden,
);

DownloadEpisodeActions _actions(
  DownloadCoordinator coordinator,
  AnimeSummary anime,
  EpisodeRef ref,
  int number, {
  List<DownloadActionFailure>? errors,
  List<DownloadStart>? results,
  void Function()? onStarted,
}) => DownloadEpisodeActions(
  resolve: () => coordinator.prepareOptions(
    episodeRef: ref,
    animeRef: anime.ref,
    episodeNumber: number,
    anime: anime,
  ),
  quickDownload: (Episode episode, bool allowMobileOnce) =>
      coordinator.quickDownload(
        anime: anime,
        episodeRef: episode.ref,
        episodeNumber: episode.number,
        allowMobileOnce: allowMobileOnce,
      ),
  openOptions: (Episode episode) async {
    results?.add(DownloadStart.started);
  },
  onLoading: () {},
  onError: (DownloadActionFailure failure, VoidCallback? _) =>
      errors?.add(failure),
  onStarted: () {
    onStarted?.call();
  },
  onExists: () {},
);

void main() {
  final AppLocalizations ar = lookupAppLocalizations(const Locale('ar'));

  group('Latest fixtures from both sources through the whole coordinator', () {
    test('catalogue feed ref resolves by tolerant number match on tap', () async {
      final _FakeService service = _FakeService();
      final DownloadCoordinator coordinator = _coordinator(
        service: service,
        episodes: <Episode>[
          const Episode(
            ref: EpisodeRef(
              sourceId: 'catalogue',
              animeKey: 'anime-123',
              key: 'doc-99',
              animePath: '/anime/one',
            ),
            number: 7,
            title: 'الحلقة السابعة',
          ),
        ],
      );
      int started = 0;
      await _actions(
        coordinator,
        _catalogueAnime,
        _catalogueFeedRef,
        7,
        onStarted: () => started++,
      ).tap();
      expect(started, 1);
      expect(service.calls, hasLength(1));
      expect(service.calls.single['quality'], DownloadQuality.p1080);
    });

    test('cartoon-sp feed ref resolves on tap with default quality', () async {
      final _FakeService service = _FakeService();
      final DownloadCoordinator coordinator = _coordinator(
        service: service,
        episodes: <Episode>[
          const Episode(
            ref: EpisodeRef(sourceId: 'cartoon-sp', animeKey: 'work-88', key: 'e55'),
            number: 55,
            title: 'الحلقة 55',
          ),
        ],
      );
      await _actions(
        coordinator,
        _cartoonAnime,
        _cartoonFeedRef,
        55,
      ).tap();
      expect(service.calls.single['episode'], isNotNull);
    });

    test('long press opens options only after tolerant resolution', () async {
      final _FakeService service = _FakeService();
      final DownloadCoordinator coordinator = _coordinator(
        service: service,
        episodes: <Episode>[
          const Episode(
            ref: EpisodeRef(sourceId: 'catalogue', animeKey: 'anime-123', key: 'doc-7'),
            number: 7,
            title: 'الحلقة 7',
          ),
        ],
      );
      final List<DownloadStart> opened = <DownloadStart>[];
      await _actions(
        coordinator,
        _catalogueAnime,
        _catalogueFeedRef,
        7,
        results: opened,
      ).longPress();
      expect(opened, hasLength(1));
      expect(service.calls, isEmpty);
    });

    test('work finishes after the popup closes during async lookup', () async {
      final Completer<List<Episode>> episodes = Completer<List<Episode>>();
      final _FakeService service = _FakeService();
      final DownloadCoordinator coordinator = _coordinator(
        service: service,
        loadEpisodes: (AnimeRef _) => episodes.future,
      );
      int started = 0;
      final List<DownloadActionFailure> errors = <DownloadActionFailure>[];
      final DownloadEpisodeActions actions = _actions(
        coordinator,
        _catalogueAnime,
        _catalogueFeedRef,
        7,
        errors: errors,
        onStarted: () => started++,
      );
      final Future<DownloadStart?> pending = actions.tap();
      // The popup is already closed; nothing in the action holds its context.
      episodes.complete(<Episode>[
        const Episode(
          ref: EpisodeRef(sourceId: 'catalogue', animeKey: 'anime-123', key: 'doc-7'),
          number: 7,
        ),
      ]);
      await pending;
      expect(started, 1);
      expect(errors, isEmpty);
      expect(service.calls, hasLength(1));
    });

    test('double tap while resolving is ignored', () async {
      final Completer<List<Episode>> episodes = Completer<List<Episode>>();
      final _FakeService service = _FakeService();
      final DownloadCoordinator coordinator = _coordinator(
        service: service,
        loadEpisodes: (AnimeRef _) => episodes.future,
      );
      final DownloadEpisodeActions actions = _actions(
        coordinator,
        _catalogueAnime,
        _catalogueFeedRef,
        7,
      );
      final Future<DownloadStart?> first = actions.tap();
      expect(await actions.tap(), isNull);
      episodes.complete(<Episode>[
        const Episode(
          ref: EpisodeRef(sourceId: 'catalogue', animeKey: 'anime-123', key: 'doc-7'),
          number: 7,
        ),
      ]);
      await first;
      expect(service.calls, hasLength(1));
    });
  });

  group('tolerant episode matching', () {
    Episode ep(String key, int number, [String? title]) => Episode(
      ref: EpisodeRef(sourceId: 'catalogue', animeKey: 'anime-123', key: key),
      number: number,
      title: title,
    );
    DownloadEpisodeQuery q({
      String key = 'feed',
      int number = 1,
      String? title,
      bool isMovie = false,
    }) => DownloadEpisodeQuery(
      episodeRef: EpisodeRef(
        sourceId: 'catalogue',
        animeKey: 'anime-123',
        key: key,
      ),
      episodeNumber: number,
      episodeTitle: title,
      isMovie: isMovie,
    );

    test('exact id match wins over duplicate numbers', () {
      final Episode matched = matchEpisodeInList(
        <Episode>[
          ep('feed', 7, 'الحلقة 7'),
          ep('other', 7, 'الحلقة 7 أخرى'),
        ],
        query: q(key: 'other', number: 7),
      );
      expect(matched.ref.key, 'other');
    });

    test('decimal episode 12.5 matches from title or key', () {
      final List<Episode> list = <Episode>[
        ep('e12', 12, 'الحلقة 12'),
        ep('e12-5', 12, 'الحلقة 12.5'),
      ];
      final Episode fromKey = matchEpisodeInList(
        list,
        query: q(key: 'feed-12.5', number: 12),
      );
      expect(fromKey.ref.key, 'e12-5');
      final Episode fromTitle = matchEpisodeInList(
        list,
        query: q(key: 'opaque', number: 12, title: 'الحلقة 12.5'),
      );
      expect(fromTitle.ref.key, 'e12-5');
    });

    test('season offset matches the right season episode', () {
      final List<Episode> list = <Episode>[
        ep('s1e1', 1, 'الموسم الأول الحلقة 1'),
        ep('s2e1', 13, 'الموسم الثاني الحلقة 1'),
      ];
      final Episode matched = matchEpisodeInList(
        list,
        query: q(key: 's2e1-feed', number: 1),
      );
      expect(matched.ref.key, 's2e1');
    });

    test('specials match by special marker and never a normal episode', () {
      final List<Episode> list = <Episode>[
        ep('normal', 5, 'الحلقة 5'),
        ep('special', 5, 'حلقة خاصة OVA'),
      ];
      final Episode matched = matchEpisodeInList(
        list,
        query: q(key: 'feed-special', number: 5, title: 'حلقة خاصة'),
      );
      expect(matched.ref.key, 'special');
    });

    test('movie matches the sole episode', () {
      final Episode matched = matchEpisodeInList(
        <Episode>[ep('movie', 1, 'الفيلم')],
        query: q(key: 'feed-opaque', number: 1, isMovie: true),
      );
      expect(matched.ref.key, 'movie');
    });

    test('duplicate numbers are disambiguated by title or fail D3', () {
      final List<Episode> list = <Episode>[
        ep('a', 7, 'المعركة الأولى'),
        ep('b', 7, 'المعركة الثانية'),
      ];
      final Episode matched = matchEpisodeInList(
        list,
        query: q(key: 'feed', number: 7, title: 'المعركة الثانية'),
      );
      expect(matched.ref.key, 'b');
      expect(
        () => matchEpisodeInList(list, query: q(key: 'feed', number: 7)),
        throwsA(
          isA<DownloadActionException>().having(
            (DownloadActionException e) => e.failure,
            'failure',
            DownloadActionFailure.episodeNotFound,
          ),
        ),
      );
    });

    test('missing episode fails D3 and never picks a wrong row', () {
      expect(
        () => matchEpisodeInList(
          <Episode>[ep('e1', 1, 'الحلقة 1'), ep('e2', 2, 'الحلقة 2')],
          query: q(key: 'feed', number: 9, title: 'الحلقة 9'),
        ),
        throwsA(
          isA<DownloadActionException>().having(
            (DownloadActionException e) => e.failure.code,
            'code',
            'D3',
          ),
        ),
      );
    });
  });

  group('each failure maps to its own message and stable code', () {
    Future<DownloadActionFailure> failureFor({
      _FakeService? fake,
      bool online = true,
      bool wifi = true,
      bool? permitted,
      bool sourceEnabled = true,
      bool adultHidden = false,
      DownloadPreferences prefs = const DownloadPreferences(
        quality: DownloadQuality.p1080,
        fallbackQuality: DownloadQuality.p480,
        wifiOnly: false,
      ),
      Future<List<Episode>> Function(AnimeRef anime)? loadEpisodes,
      Future<List<ResolvedServer>> Function(EpisodeRef ref)? checkServers,
    }) async {
      final DownloadCoordinator coordinator = _coordinator(
        service: fake ?? _FakeService(),
        episodes: <Episode>[
          const Episode(
            ref: EpisodeRef(sourceId: 'catalogue', animeKey: 'anime-123', key: 'doc-7'),
            number: 7,
          ),
        ],
        online: online,
        wifi: wifi,
        permitted: permitted,
        sourceEnabled: sourceEnabled,
        adultHidden: adultHidden,
        prefs: prefs,
        loadEpisodes: loadEpisodes,
        checkServers: checkServers,
      );
      final List<DownloadActionFailure> errors = <DownloadActionFailure>[];
      await _actions(
        coordinator,
        _catalogueAnime,
        _catalogueFeedRef,
        7,
        errors: errors,
      ).tap();
      return errors.single;
    }

    test('D1 offline', () async {
      expect(await failureFor(online: false), DownloadActionFailure.offline);
    });

    test('D2 source unavailable', () async {
      expect(
        await failureFor(
          loadEpisodes: (AnimeRef _) async =>
              throw const SourceUnavailableFailure(),
        ),
        DownloadActionFailure.sourceUnavailable,
      );
    });

    test('D3 episode not found', () async {
      expect(
        await failureFor(loadEpisodes: (AnimeRef _) async => <Episode>[]),
        DownloadActionFailure.episodeNotFound,
      );
    });

    test('D4 no playable link', () async {
      expect(
        await failureFor(
          checkServers: (EpisodeRef _) async => <ResolvedServer>[],
        ),
        DownloadActionFailure.noLinks,
      );
      expect(
        await failureFor(
          checkServers: (EpisodeRef _) async => throw const NoServersFailure(),
        ),
        DownloadActionFailure.noLinks,
      );
    });

    test('D5 quality unavailable and silent fallback when allowed', () async {
      expect(
        await failureFor(
          checkServers: (EpisodeRef _) async => <ResolvedServer>[
            _server(<String>['720p']),
          ],
        ),
        DownloadActionFailure.qualityUnavailable,
      );
      final _FakeService fake = _FakeService();
      final DownloadCoordinator coordinator = _coordinator(
        service: fake,
        episodes: <Episode>[
          const Episode(
            ref: EpisodeRef(sourceId: 'catalogue', animeKey: 'anime-123', key: 'doc-7'),
            number: 7,
          ),
        ],
        servers: <ResolvedServer>[_server(<String>['480p'])],
      );
      await _actions(
        coordinator,
        _catalogueAnime,
        _catalogueFeedRef,
        7,
      ).tap();
      expect(fake.calls.single['quality'], DownloadQuality.p480);
    });

    test('D6 not enough storage', () async {
      final _FakeService fake = _FakeService()
        ..result = DownloadStart.insufficientSpace;
      expect(await failureFor(fake: fake), DownloadActionFailure.noSpace);
    });

    test('D7 Wi-Fi only blocks once and mobile continuation is allowed', () async {
      const DownloadPreferences wifiOnly = DownloadPreferences(wifiOnly: true);
      expect(
        await failureFor(wifi: false, prefs: wifiOnly),
        DownloadActionFailure.wifiOnly,
      );
      final _FakeService fake = _FakeService();
      final DownloadCoordinator coordinator = _coordinator(
        service: fake,
        episodes: <Episode>[
          const Episode(
            ref: EpisodeRef(sourceId: 'catalogue', animeKey: 'anime-123', key: 'doc-7'),
            number: 7,
          ),
        ],
        wifi: false,
        prefs: wifiOnly,
      );
      final List<DownloadActionFailure> errors = <DownloadActionFailure>[];
      final DownloadEpisodeActions actions = _actions(
        coordinator,
        _catalogueAnime,
        _catalogueFeedRef,
        7,
        errors: errors,
      );
      await actions.tap();
      expect(errors.single, DownloadActionFailure.wifiOnly);
      await actions.tap(allowMobileOnce: true);
      expect(fake.calls.single['allowMobileData'], isTrue);
    });

    test('D8 notification/battery/foreground restriction', () async {
      expect(
        await failureFor(permitted: false),
        DownloadActionFailure.permission,
      );
      final _FakeService fake = _FakeService()
        ..error = PlatformException(
          code: 'ForegroundServiceStartNotAllowedException',
        );
      expect(
        await failureFor(fake: fake),
        DownloadActionFailure.permission,
      );
    });

    test('D9 disabled or removed source', () async {
      expect(
        await failureFor(sourceEnabled: false),
        DownloadActionFailure.sourceDisabled,
      );
    });

    test('D10 adult content hidden', () async {
      expect(
        await failureFor(adultHidden: true),
        DownloadActionFailure.adultHidden,
      );
    });

    test('D11 unknown still carries a code', () async {
      final _FakeService fake = _FakeService()..error = StateError('boom');
      expect(await failureFor(fake: fake), DownloadActionFailure.unknown);
    });

    test('codes are stable D1..D11 and messages end with the code', () {
      expect(DownloadActionFailure.values, hasLength(11));
      for (int i = 0; i < DownloadActionFailure.values.length; i++) {
        final DownloadActionFailure failure = DownloadActionFailure.values[i];
        expect(failure.code, 'D${i + 1}');
        final String message = failure.message(ar);
        expect(message, endsWith('(${failure.code})'));
        expect(message, isNot(contains('تعذّر الإتمام')));
        expect(message, isNot(contains('تعذر تنفيذ الإجراء')));
        expect(message, isNot(contains('تعذّر إتمام الإجراء')));
      }
    });

    test('existing completed duplicate is not a failure', () async {
      final _FakeService fake = _FakeService()..result = DownloadStart.exists;
      final DownloadCoordinator coordinator = _coordinator(
        service: fake,
        episodes: <Episode>[
          const Episode(
            ref: EpisodeRef(sourceId: 'catalogue', animeKey: 'anime-123', key: 'doc-7'),
            number: 7,
          ),
        ],
      );
      final DownloadStart started = await coordinator.quickDownload(
        anime: _catalogueAnime,
        episodeRef: _catalogueFeedRef,
        episodeNumber: 7,
      );
      expect(started, DownloadStart.exists);
    });
  });

  group('guards and manifest', () {
    test('the generic failure key is not used by any download path', () {
      final List<FileSystemEntity> files = <FileSystemEntity>[
        ...Directory('lib/features/downloads').listSync(recursive: true),
        File('lib/core/widgets/card_actions.dart'),
        File('lib/features/latest/presentation/widgets/episode_action_sheet.dart'),
      ];
      for (final FileSystemEntity entity in files) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (entity.path.endsWith('download_coordinator.dart')) continue;
        final String text = entity.readAsStringSync();
        if (entity.path.endsWith('card_actions.dart')) {
          final int start = text.indexOf('Future<void> _download(');
          expect(start, greaterThan(0));
          final int end = text.indexOf('Future<void> _share(', start);
          final String downloadPart = text.substring(start, end);
          expect(downloadPart, isNot(contains('actionFailed')));
          expect(downloadPart, isNot(contains('ToastKey.actionFailed')));
        } else {
          expect(text, isNot(contains('ToastKey.actionFailed')));
          expect(text, isNot(contains('l10n.actionFailed')));
        }
      }
      final String coordinator =
          File('lib/features/downloads/data/download_coordinator.dart')
              .readAsStringSync();
      expect(coordinator, isNot(contains('actionFailed')));
      expect(coordinator, isNot(contains('ToastKey.actionFailed')));
    });

    test('manifest declares dataSync service and required permissions', () {
      final String manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(
        manifest,
        contains('android.permission.FOREGROUND_SERVICE'),
      );
      expect(
        manifest,
        contains('android.permission.FOREGROUND_SERVICE_DATA_SYNC'),
      );
      expect(manifest, contains('android.permission.POST_NOTIFICATIONS'));
      expect(manifest, contains('android:name=".DownloadForegroundService"'));
      expect(manifest, contains('android:foregroundServiceType="dataSync"'));
      expect(manifest, contains('android:exported="false"'));
      final String service = File(
        'android/app/src/main/kotlin/com/anilord/app/DownloadForegroundService.kt',
      ).readAsStringSync();
      expect(service, contains('FOREGROUND_SERVICE_TYPE_DATA_SYNC'));
      expect(service, contains('startForeground('));
      expect(service, contains('Channel'));
    });

    test('file name builder handles illegal characters, long Arabic and films', () {
      final String illegal = buildDownloadFileName(
        title: 'اسم/فاسد:*?"<>|',
        episodeNumber: 3,
        isMovie: false,
      );
      expect(illegal, isNot(matches(RegExp(r'[/\\:*?"<>|]'))));
      expect(illegal, endsWith('.mp4'));

      final String longTitle = 'قصة ' * 80;
      final String longName = buildDownloadFileName(
        title: longTitle,
        episodeNumber: 12,
        isMovie: false,
      );
      expect(longName, endsWith('.mp4'));
      final String base = longName.substring(0, longName.length - 4);
      expect(base.length, lessThanOrEqualTo(110));
      expect(base.trim(), isNotEmpty);

      final String movie = buildDownloadFileName(
        title: 'فيلم الأنمي',
        episodeNumber: 0,
        isMovie: true,
      );
      expect(movie, 'فيلم الأنمي 🍿.mp4');

      final String duplicate = buildDownloadFileName(
        title: 'عمل',
        episodeNumber: 1,
        isMovie: false,
        existingNames: <String>['عمل 1.mp4'],
      );
      expect(duplicate, 'عمل 1 (2).mp4');

      final String empty = buildDownloadFileName(
        title: '   ',
        episodeNumber: 1,
        isMovie: false,
      );
      expect(empty, endsWith('.mp4'));
      expect(empty.length, greaterThan(4));
    });
  });
}
