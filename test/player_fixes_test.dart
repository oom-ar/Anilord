import 'dart:async';
import 'dart:typed_data';

import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/video_stream.dart';
import 'package:anilord/core/sources/stream_resolver.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/features/downloads/data/download_providers.dart';
import 'package:anilord/features/downloads/domain/download_item.dart';
import 'package:anilord/features/player/domain/playback_rules.dart';
import 'package:anilord/features/player/domain/playback_ui_state.dart';
import 'package:anilord/features/player/presentation/widgets/player_download_button.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.routes);

  final Map<String, ResponseBody Function(RequestOptions)> routes;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    final ResponseBody Function(RequestOptions)? route = routes[options.uri.path];
    if (route == null) return ResponseBody.fromString('', 404);
    return route(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _media() => ResponseBody.fromString(
  '',
  200,
  headers: <String, List<String>>{
    Headers.contentTypeHeader: <String>['video/mp4'],
    Headers.contentLengthHeader: <String>['1000'],
    'accept-ranges': <String>['bytes'],
  },
);

ResponseBody _html() => ResponseBody.fromString(
  '<html><body>Error</body></html>',
  200,
  headers: <String, List<String>>{
    Headers.contentTypeHeader: <String>['text/html; charset=utf-8'],
  },
);

const EpisodeRef _episode = EpisodeRef(sourceId: 's', animeKey: 'a', key: 'p1');

VideoServer _declared(String quality, String path) => VideoServer(
  streams: <VideoStream>[
    VideoStream(
      url: 'https://m.test$path',
      quality: quality,
      format: VideoFormat.mp4,
      unresolved: true,
    ),
  ],
);

const AnimeSummary _anime = AnimeSummary(
  ref: AnimeRef(sourceId: 's', key: 'a'),
  title: 'أنمي',
  coverUrl: '',
);

DownloadItem _item(DownloadStatus status, {double progress = 0.42}) =>
    DownloadItem(
      id: 'ep_1',
      anime: _anime,
      episodeRef: _episode,
      episodeNumber: 1,
      episodeTitle: null,
      quality: '720p',
      status: status,
      progress: progress,
    );

Future<ProviderContainer> _pumpDownloadButton(
  WidgetTester tester, {
  required Stream<List<DownloadItem>> stream,
  required VoidCallback onStart,
}) async {
  final ProviderContainer container = ProviderContainer(
    overrides: <dynamic>[
      downloadItemsProvider.overrideWith((Ref ref) => stream),
    ].cast(),
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: PlayerDownloadButton(
              episodeRef: _episode,
              onStart: onStart,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  return container;
}

void main() {
  group('viewing verification of declared qualities', () {
    test(
      'dead entries are dropped, every working quality arrives, order is quality then speed',
      () async {
        final _Adapter adapter = _Adapter(
          <String, ResponseBody Function(RequestOptions)>{
            '/1080.mp4': (RequestOptions options) => _media(),
            '/720.mp4': (RequestOptions options) => _html(),
            '/480.mp4': (RequestOptions options) => _media(),
          },
        );
        final Dio dio = Dio(BaseOptions(baseUrl: 'https://media.test'));
        dio.httpClientAdapter = adapter;
        final StreamResolver resolver = StreamResolver(
          load: (EpisodeRef ref) async => <VideoServer>[
            _declared('1080p', '/1080'),
            _declared('720p', '/720'),
            _declared('480p', '/480'),
          ],
          expand: (EpisodeRef ref, VideoStream stream) async => <VideoStream>[
            VideoStream(
              url: '${stream.url}.mp4',
              quality: stream.quality,
              format: VideoFormat.mp4,
            ),
          ],
          dio: dio,
        );

        final Completer<List<ResolvedServer>> finished =
            Completer<List<ResolvedServer>>();
        final List<List<ResolvedServer>> updates = <List<ResolvedServer>>[];
        final List<ResolvedServer> first = await resolver.resolve(
          _episode,
          verifyDeclared: true,
          onUpdate: (List<ResolvedServer> partial, bool done) {
            updates.add(partial);
            if (done && !finished.isCompleted) finished.complete(partial);
          },
        );
        final List<ResolvedServer> all = await finished.future.timeout(
          const Duration(seconds: 3),
        );

        // Playback can start on the first verified entry.
        expect(first, isNotEmpty);
        for (final ResolvedServer server in first) {
          expect(server.streams.single.quality, isNot('720p'));
        }
        // Final list: only working entries, ordered by quality, with timings.
        expect(all, hasLength(2));
        expect(
          all.map((ResolvedServer s) => s.streams.single.quality).toList(),
          <String>['1080p', '480p'],
        );
        expect(all.every((ResolvedServer s) => s.probeMs > 0), isTrue);
        expect(updates.last, hasLength(2));

        // Cached for minutes: a second call does not probe again.
        final int before = adapter.calls;
        await resolver.resolve(_episode, verifyDeclared: true);
        expect(adapter.calls, before);

        // A refresh re-extracts and re-probes the same entries.
        final List<ResolvedServer> refreshed = await resolver.resolve(
          _episode,
          verifyDeclared: true,
          refresh: true,
        );
        expect(refreshed, isNotEmpty);
        expect(adapter.calls, greaterThan(before));
      },
    );

    test('a declared entry that serves HTML is never offered', () async {
      final _Adapter adapter = _Adapter(
        <String, ResponseBody Function(RequestOptions)>{
          '/dead.mp4': (RequestOptions options) => _html(),
        },
      );
      final Dio dio = Dio(BaseOptions(baseUrl: 'https://media.test'));
      dio.httpClientAdapter = adapter;
      final StreamResolver resolver = StreamResolver(
        load: (EpisodeRef ref) async => <VideoServer>[
          _declared('1080p', '/dead'),
        ],
        expand: (EpisodeRef ref, VideoStream stream) async => <VideoStream>[
          VideoStream(
            url: '${stream.url}.mp4',
            quality: stream.quality,
            format: VideoFormat.mp4,
          ),
        ],
        dio: dio,
      );
      expect(
        await resolver.resolve(_episode, verifyDeclared: true),
        isEmpty,
      );
    });

    test('download path stays unchanged: declared list is returned unprobed', () async {
      final _Adapter adapter = _Adapter(<String, ResponseBody Function(RequestOptions)>{
        '/1080.mp4': (RequestOptions options) => _media(),
      });
      final Dio dio = Dio(BaseOptions(baseUrl: 'https://media.test'));
      dio.httpClientAdapter = adapter;
      final StreamResolver resolver = StreamResolver(
        load: (EpisodeRef ref) async => <VideoServer>[
          _declared('1080p', '/1080'),
          _declared('720p', '/720'),
          _declared('480p', '/480'),
        ],
        expand: (EpisodeRef ref, VideoStream stream) async => <VideoStream>[
          VideoStream(
            url: '${stream.url}.mp4',
            quality: stream.quality,
            format: VideoFormat.mp4,
          ),
        ],
        dio: dio,
      );
      final List<ResolvedServer> servers = await resolver.resolve(_episode);
      expect(servers, hasLength(3));
      expect(
        servers.every((ResolvedServer s) => s.streams.single.unresolved),
        isTrue,
      );
      expect(adapter.calls, 0);
    });
  });

  group('error classification and recovery', () {
    test('engine errors while video is playing are non-fatal', () {
      expect(
        immediateFailureForStreamError(
          online: true,
          message: '403 Forbidden',
          ready: true,
        ),
        isNull,
      );
      expect(
        immediateFailureForStreamError(
          online: true,
          message: 'decoder error',
          ready: true,
        ),
        isNull,
      );
    });

    test('before the first frame an error fails at once with its kind', () {
      expect(
        immediateFailureForStreamError(
          online: true,
          message: 'HTTP 410 Gone',
          ready: false,
        ),
        PlaybackErrorKind.linkExpired,
      );
      expect(
        immediateFailureForStreamError(
          online: false,
          message: 'failed to open',
          ready: false,
        ),
        PlaybackErrorKind.offline,
      );
    });

    test('a real stall fails after the timeout and recovery clears the message', () {
      final PlaybackUiStateMachine machine = PlaybackUiStateMachine();
      final DateTime start = DateTime(2026, 12, 28, 12);
      machine.beginOpening();
      machine.onPlaying(true, generation: machine.generation, now: start);
      machine.tick(now: start.add(stallThreshold + const Duration(seconds: 1)));
      expect(machine.state.error, PlaybackErrorKind.stalled);
      expect(machine.state.showFailure, isTrue);
      expect(machine.state.showSpinner, isFalse);

      machine.onRecovered();
      expect(machine.state.error, isNull);
      expect(machine.state.showFailure, isFalse);
    });
  });

  group('position keeping and server switching', () {
    test('switch keeps the current position and never maps it to zero', () {
      expect(switchKeepPosition(Duration.zero), isNull);
      expect(switchKeepPosition(const Duration(seconds: 1)), isNull);
      expect(
        switchKeepPosition(const Duration(minutes: 12, seconds: 30)),
        const Duration(minutes: 12, seconds: 30),
      );
    });

    test('seek target is verified within two seconds', () {
      const Duration target = Duration(minutes: 5);
      expect(
        seekLanded(position: const Duration(minutes: 5, seconds: 2), target: target),
        isTrue,
      );
      expect(
        seekLanded(position: const Duration(minutes: 5, seconds: 3), target: target),
        isFalse,
      );
      expect(seekLanded(position: Duration.zero, target: target), isFalse);
    });

    test('rapid server taps keep only the last choice', () {
      final LatestSwitchQueue queue = LatestSwitchQueue();
      expect(queue.request(1), 1);
      expect(queue.busy, isTrue);
      expect(queue.request(2), isNull);
      expect(queue.request(3), isNull);
      expect(queue.request(4), isNull);
      expect(queue.takeNext(), 4);
      expect(queue.takeNext(), isNull);
      expect(queue.busy, isFalse);
      expect(queue.request(2), 2);
    });

    test('switching state finishes without waiting for playback', () {
      final PlaybackUiStateMachine machine = PlaybackUiStateMachine();
      machine.beginSwitching();
      expect(machine.state.status, PlaybackUiStatus.switching);
      expect(machine.state.preparing, isTrue);
      machine.finishSwitching();
      expect(machine.state.status, isNot(PlaybackUiStatus.switching));
      expect(machine.state.firstFrame, isTrue);
    });
  });

  group('player download icon states', () {
    testWidgets('follows live download state of the current episode', (
      WidgetTester tester,
    ) async {
      final StreamController<List<DownloadItem>> controller =
          StreamController<List<DownloadItem>>();
      addTearDown(controller.close);
      int starts = 0;
      await _pumpDownloadButton(
        tester,
        stream: controller.stream,
        onStart: () => starts++,
      );

      // Not downloaded yet.
      expect(find.byIcon(AppIcons.downloadSimple), findsOneWidget);
      await tester.tap(find.byIcon(AppIcons.downloadSimple));
      await tester.pump();
      expect(starts, 1);

      Future<void> push(DownloadItem? item) async {
        controller.add(<DownloadItem>[?item]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
      }

      // Preparing.
      await push(_item(DownloadStatus.preparing));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Downloading with live percentage.
      await push(_item(DownloadStatus.downloading, progress: 0.12));
      expect(find.text('12'), findsOneWidget);
      await push(_item(DownloadStatus.downloading, progress: 0.67));
      expect(find.text('67'), findsOneWidget);

      // Paused.
      await push(_item(DownloadStatus.paused, progress: 0.67));
      expect(find.byIcon(AppIcons.pauseFill), findsOneWidget);

      // Completed.
      await push(_item(DownloadStatus.completed, progress: 1));
      expect(find.byIcon(AppIcons.checkCircleFill), findsOneWidget);

      // Failed with retry.
      await push(_item(DownloadStatus.failed));
      expect(find.byIcon(AppIcons.arrowClockwise), findsOneWidget);
      await tester.tap(find.byIcon(AppIcons.arrowClockwise));
      await tester.pump();
      expect(starts, 2);
    });

    testWidgets('different episode shows its own state; touch target is 48dp', (
      WidgetTester tester,
    ) async {
      await _pumpDownloadButton(
        tester,
        stream: Stream<List<DownloadItem>>.value(<DownloadItem>[
          _item(DownloadStatus.completed, progress: 1),
        ]),
        onStart: () {},
      );
      expect(find.byIcon(AppIcons.checkCircleFill), findsOneWidget);
      final Size size = tester.getSize(find.byType(PlayerDownloadButton));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });
  });
}
