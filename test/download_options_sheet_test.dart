import 'package:anilord/core/format/app_numbers.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/settings/data_saver.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/features/downloads/data/download_probe.dart';
import 'package:anilord/features/downloads/domain/download_format.dart';
import 'package:anilord/features/downloads/domain/download_preferences.dart';
import 'package:anilord/features/downloads/presentation/widgets/download_options_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const AnimeSummary _anime = AnimeSummary(
  ref: AnimeRef(sourceId: 's1', key: 'a1', path: '/anime/a1'),
  title: 'قاتل الشياطين',
  coverUrl: '',
);

Episode _episode(int number) => Episode(
  ref: EpisodeRef(sourceId: 's1', animeKey: 'a1', key: 'e$number'),
  number: number,
);

DownloadEstimate _estimate({
  int height = 720,
  int? bytes = 245 * 1024 * 1024,
  Duration? duration = const Duration(minutes: 23, seconds: 40),
}) => DownloadEstimate(
  qualities: <ProbedQuality>[
    if (bytes != null)
      ProbedQuality(height: height, label: '${height}p', bytes: bytes)
    else
      ProbedQuality(height: height, label: '${height}p'),
    ProbedQuality(
      height: 480,
      label: '480p',
      bytes: bytes == null ? null : bytes ~/ 2,
    ),
  ],
  duration: duration,
);

Future<void> _pumpSheet(
  WidgetTester tester, {
  required List<Episode> episodes,
  required Map<String, DownloadEstimate> estimates,
  AnimeSummary anime = _anime,
  int freeBytes = 10 * 1024 * 1024 * 1024,
  DownloadStarter? onStart,
  DetailedDownloadStarter? onStartDetailed,
}) async {
  tester.view.physicalSize = const Size(1200, 2800);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [dataSaverActiveProvider.overrideWithValue(false)],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: DownloadOptionsSheet(
            anime: anime,
            episodes: episodes,
            defaultQuality: DownloadQuality.p720,
            fallbackQuality: DownloadQuality.p480,
            loadEstimate: (Episode episode) async =>
                estimates[episode.ref.opaque] ?? DownloadEstimate.empty,
            loadFreeBytes: () async => freeBytes,
            onStartDetailed: onStartDetailed,
            onStart:
                onStart ??
                (
                  Map<String, DownloadQuality> qualityByRef,
                  Map<String, String> namesByRef,
                ) async {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('the estimate picks the exact height, then the nearest', () {
    final DownloadEstimate estimate = _estimate();
    expect(estimate.pick(720)?.height, 720);
    expect(estimate.pick(1080)?.height, 720);
    expect(estimate.pick(360)?.height, 480);
    expect(estimate.pick(500)?.height, 480);
  });

  test('the total only counts the renditions it knows', () {
    const DownloadEstimate known = DownloadEstimate(
      qualities: <ProbedQuality>[
        ProbedQuality(height: 720, label: '720p', bytes: 100),
        ProbedQuality(height: 480, label: '480p'),
      ],
    );
    expect(known.totalBytes, 100);
    expect(DownloadEstimate.empty.totalBytes, isNull);
  });

  test('Arabic counts every plural form it needs', () {
    final AppLocalizations ar = lookupAppLocalizations(const Locale('ar'));
    expect(ar.downloadEpisodesCount(1), 'حلقة واحدة');
    expect(ar.downloadEpisodesCount(2), 'حلقتان');
    expect(ar.downloadEpisodesCount(3), '3 حلقات');
    expect(ar.downloadEpisodesCount(11), '11 حلقة');
    expect(ar.downloadEpisodesCount(100), '100 حلقة');
  });

  test('sizes and clocks read at a glance', () {
    final AppLocalizations l10n = lookupAppLocalizations(const Locale('ar'));
    const AppNumbers numbers = AppNumbers(languageCode: 'ar');
    expect(formatFileSize(l10n, numbers, 245 * 1024 * 1024), contains('245'));
    expect(
      formatFileSize(l10n, numbers, (1.2 * 1024 * 1024 * 1024).round()),
      contains('1.2'),
    );
    expect(formatFileSize(l10n, numbers, 0), isEmpty);
    expect(
      formatClock(const Duration(minutes: 23, seconds: 40), numbers),
      '23:40',
    );
    expect(formatClock(const Duration(hours: 1, minutes: 5), numbers), '1:05');
    expect(formatClock(null, numbers), isEmpty);
  });

  testWidgets('one episode shows its size and length, and can be downloaded', (
    WidgetTester tester,
  ) async {
    final Episode episode = _episode(7);
    await _pumpSheet(
      tester,
      episodes: <Episode>[episode],
      estimates: <String, DownloadEstimate>{episode.ref.opaque: _estimate()},
    );

    expect(find.textContaining('قاتل الشياطين 7'), findsWidgets);
    expect(find.textContaining('245'), findsWidgets);
    expect(find.textContaining('23:40'), findsWidgets);

    final FilledButton button = tester.widget<FilledButton>(
      find.byType(FilledButton),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('an unknown size still allows the download', (
    WidgetTester tester,
  ) async {
    final Episode episode = _episode(7);
    await _pumpSheet(
      tester,
      episodes: <Episode>[episode],
      estimates: <String, DownloadEstimate>{
        episode.ref.opaque: _estimate(bytes: null),
      },
    );

    final FilledButton button = tester.widget<FilledButton>(
      find.byType(FilledButton),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('not enough room disables the red button', (
    WidgetTester tester,
  ) async {
    final Episode episode = _episode(7);
    await _pumpSheet(
      tester,
      episodes: <Episode>[episode],
      estimates: <String, DownloadEstimate>{episode.ref.opaque: _estimate()},
      freeBytes: 10 * 1024 * 1024,
    );

    final FilledButton button = tester.widget<FilledButton>(
      find.byType(FilledButton),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('several episodes add up, each with its own name', (
    WidgetTester tester,
  ) async {
    final List<Episode> episodes = <Episode>[
      _episode(1),
      _episode(2),
      _episode(3),
    ];
    await _pumpSheet(
      tester,
      episodes: episodes,
      estimates: <String, DownloadEstimate>{
        for (final Episode episode in episodes) episode.ref.opaque: _estimate(),
      },
    );

    expect(find.text('قاتل الشياطين 1'), findsOneWidget);
    expect(find.text('قاتل الشياطين 3'), findsOneWidget);
    expect(find.textContaining('Download (3)'), findsOneWidget);
  });

  testWidgets(
    'the fastest quality gets the mark without changing the default choice',
    (WidgetTester tester) async {
      final Episode episode = _episode(8);
      const DownloadEstimate fast = DownloadEstimate(
        qualities: <ProbedQuality>[
          ProbedQuality(
            height: 720,
            label: '720p',
            bytes: 200 * 1024 * 1024,
            speedBps: 1000000,
          ),
          ProbedQuality(
            height: 480,
            label: '480p',
            bytes: 100 * 1024 * 1024,
            speedBps: 4000000,
          ),
        ],
        duration: Duration(minutes: 23, seconds: 40),
      );
      DownloadChoice? started;
      await _pumpSheet(
        tester,
        episodes: <Episode>[episode],
        estimates: <String, DownloadEstimate>{episode.ref.opaque: fast},
        onStartDetailed: (Map<String, DownloadChoice> choices) async {
          started = choices[episode.ref.opaque];
        },
      );
      expect(find.text('Fastest'), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(started, isNotNull);
      expect(started!.label, '720p');
      expect(started!.height, 720);
    },
  );

  testWidgets(
    'each quality appears once, with the best server behind it',
    (WidgetTester tester) async {
      final Episode episode = _episode(9);
      const DownloadEstimate declared = DownloadEstimate(
        qualities: <ProbedQuality>[
          ProbedQuality(
            height: 1080,
            label: '1080p (2)',
            entryTag: 'slow',
            speedBps: 500000,
          ),
          ProbedQuality(
            height: 1080,
            label: '1080p',
            entryTag: 'fast',
            speedBps: 4000000,
          ),
          ProbedQuality(height: 720, label: '720p', entryTag: 't3'),
        ],
        duration: Duration(minutes: 23, seconds: 40),
      );
      DownloadChoice? started;
      await _pumpSheet(
        tester,
        episodes: <Episode>[episode],
        estimates: <String, DownloadEstimate>{episode.ref.opaque: declared},
        onStartDetailed: (Map<String, DownloadChoice> choices) async {
          started = choices[episode.ref.opaque];
        },
      );
      // «1080p (2)» is gone: one row for each quality.
      expect(find.textContaining('(2)'), findsNothing);
      expect(find.text('1080p'), findsOneWidget);
      expect(find.text('720p'), findsOneWidget);
      expect(find.text('480p'), findsNothing);
      await tester.tap(find.text('1080p'));
      await tester.pump();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(started, isNotNull);
      expect(started!.height, 1080);
      // The faster server of the two 1080p entries is chosen automatically.
      expect(started!.entryTag, 'fast');
    },
  );

  for (final Brightness brightness in Brightness.values) {
    testWidgets('360dp with large text and ${brightness.name} theme never '
        'overflows or clips', (WidgetTester tester) async {
      final List<Episode> episodes = <Episode>[_episode(1), _episode(2)];
      tester.view.physicalSize = const Size(360 * 3, 740 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [dataSaverActiveProvider.overrideWithValue(false)],
          child: MaterialApp(
            theme: ThemeData(brightness: brightness),
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ar'),
            builder: (BuildContext context, Widget? child) =>
                MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(1.6),
                  ),
                  child: child!,
                ),
            home: Scaffold(
              body: DownloadOptionsSheet(
                anime: _anime,
                episodes: episodes,
                defaultQuality: DownloadQuality.p720,
                fallbackQuality: DownloadQuality.p480,
                loadEstimate: (Episode episode) async =>
                    _estimate(bytes: 367 * 1024 * 1024),
                loadFreeBytes: () async => 10 * 1024 * 1024 * 1024,
                onStart: (
                  Map<String, DownloadQuality> qualityByRef,
                  Map<String, String> namesByRef,
                ) async {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The row line reads «الحلقة 1 · 367 …» in Arabic, right to left.
      expect(find.textContaining('الحلقة 1 · '), findsOneWidget);
    });
  }

  testWidgets('an episode missing the chosen quality shows the real one', (
    WidgetTester tester,
  ) async {
    final Episode first = _episode(1);
    final Episode second = _episode(2);
    await _pumpSheet(
      tester,
      episodes: <Episode>[first, second],
      estimates: <String, DownloadEstimate>{
        first.ref.opaque: _estimate(),
        second.ref.opaque: const DownloadEstimate(
          qualities: <ProbedQuality>[
            ProbedQuality(height: 480, label: '480p', bytes: 100 * 1024 * 1024),
          ],
          duration: Duration(minutes: 23, seconds: 40),
        ),
      },
    );
    // The sheet defaults to 720p, which the second episode does not have:
    // its row says 480p, the quality it really serves, not the chosen 720p.
    // 720p: the quality row + episode 1 row. 480p: the quality row +
    // episode 2 row.
    expect(find.text('720p'), findsNWidgets(2));
    expect(find.text('480p'), findsNWidgets(2));
  });

  testWidgets('an episode row reads «Episode 1 · size» and keeps a clean name',
      (WidgetTester tester) async {
    final List<Episode> episodes = <Episode>[_episode(1), _episode(2)];
    const AnimeSummary anime = AnimeSummary(
      ref: AnimeRef(sourceId: 's1', key: 'a1', path: '/anime/a1'),
      title: 'Dr. Stone: Ryuusui',
      coverUrl: '',
    );
    await _pumpSheet(
      tester,
      episodes: episodes,
      estimates: <String, DownloadEstimate>{
        for (final Episode episode in episodes) episode.ref.opaque: _estimate(),
      },
      anime: anime,
    );
    expect(find.textContaining('Episode 1 · '), findsOneWidget);
    expect(find.textContaining('Episode 2 · '), findsOneWidget);
    // A colon is not a legal file name character: it is removed.
    expect(find.text('Dr. Stone Ryuusui 1'), findsOneWidget);
    expect(find.text('Dr. Stone Ryuusui 2'), findsOneWidget);
    expect(find.text('Dr. Stone: Ryuusui 1'), findsNothing);
    expect(find.text('Dr. Stone: Ryuusui 2'), findsNothing);
  });

  test('the default file name drops forbidden characters', () {
    final Episode episode = _episode(3);
    const AnimeSummary anime = AnimeSummary(
      ref: AnimeRef(sourceId: 's1', key: 'a1', path: '/anime/a1'),
      title: 'Re:Zero / Part 2',
      coverUrl: '',
    );
    final String name = defaultDownloadName(anime, episode);
    expect(name, isNot(contains(':')));
    expect(name, isNot(contains('/')));
    expect(name, contains('3'));
  });
}
