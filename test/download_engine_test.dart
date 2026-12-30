import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:anilord/core/constants/storage_keys.dart';
import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/sources/anime_repository.dart';
import 'package:anilord/core/sources/anime_source.dart';
import 'package:anilord/core/sources/failures/anime_failure.dart';
import 'package:anilord/core/sources/models/anime_details.dart';
import 'package:anilord/core/sources/models/anime_filters.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/anime_summary.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/sources/models/latest_episode.dart';
import 'package:anilord/core/sources/models/paged_result.dart';
import 'package:anilord/core/sources/models/video_stream.dart';
import 'package:anilord/core/sources/stream_resolver.dart';
import 'package:anilord/features/downloads/data/download_notifications.dart';
import 'package:anilord/features/downloads/data/download_service.dart';
import 'package:anilord/features/downloads/data/download_store.dart';
import 'package:anilord/features/downloads/data/media_library.dart';
import 'package:anilord/features/downloads/domain/download_item.dart';
import 'package:anilord/features/downloads/domain/download_preferences.dart';
import 'package:anilord/features/downloads/domain/download_rules.dart';
import 'package:anilord/features/notifications/data/notification_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

final AppLocalizations _ar = lookupAppLocalizations(const Locale('ar'));

DownloadPreferences _prefs({
  bool wifiOnly = false,
  int concurrent = 1,
  bool notifications = false,
}) => DownloadPreferences(
  quality: DownloadQuality.p720,
  fallbackQuality: DownloadQuality.p480,
  wifiOnly: wifiOnly,
  concurrentDownloads: concurrent,
  showInGallery: false,
  notifications: notifications,
  autoResume: true,
);

Uint8List makeMp4(int size, {int salt = 1}) {
  final Uint8List bytes = Uint8List(size);
  // A valid MP4 `ftyp` box signature at offset 4.
  const List<int> head = <int>[
    0,
    0,
    0,
    0x18,
    0x66,
    0x74,
    0x79,
    0x70,
    0x69,
    0x73,
    0x6f,
    0x6d,
  ];
  for (int i = 0; i < size; i++) {
    bytes[i] = i < head.length ? head[i] : ((i * 31 + 7 + salt) & 0xff);
  }
  return bytes;
}

int checksum(List<int> bytes) {
  int hash = 0xcbf29ce484222325;
  for (final int b in bytes) {
    hash ^= b;
    hash = (hash * 0x100000001b3) & 0xffffffffffffffff;
  }
  return hash;
}

class _FakeMediaLibrary extends MediaLibrary {
  const _FakeMediaLibrary();

  @override
  Future<bool> requestAccess() async => true;

  @override
  Future<LibraryFile?> publish({
    required String path,
    required String displayName,
    required String title,
    required String mimeType,
    required String album,
  }) async => LibraryFile(uri: 'content://test', path: path);

  @override
  Future<bool> remove(String? uri) async => true;

  @override
  Future<bool> mergeSegments({
    required String outputPath,
    required List<HlsSegmentSource> segments,
    String? initPath,
  }) async {
    final IOSink sink = File(outputPath).openWrite();
    try {
      if (initPath != null) {
        final File init = File(initPath);
        if (await init.exists()) await sink.addStream(init.openRead());
      }
      for (final HlsSegmentSource segment in segments) {
        final File file = File(segment.path);
        if (!await file.exists()) return false;
        await sink.addStream(file.openRead());
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    return true;
  }
}

class _TestServer {
  _TestServer._(this._server, this.handler);

  final HttpServer _server;
  final Future<void> Function(HttpRequest request) handler;
  final List<String> ranges = <String>[];
  final List<String> paths = <String>[];

  String get base => 'http://127.0.0.1:${_server.port}';

  static Future<_TestServer> start(
    Future<void> Function(HttpRequest request) handler,
  ) async {
    final HttpServer server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    late final _TestServer wrapper;
    wrapper = _TestServer._(server, handler);
    server.listen((HttpRequest request) async {
      final String? range = request.headers.value(HttpHeaders.rangeHeader);
      if (range != null) wrapper.ranges.add(range);
      wrapper.paths.add(request.uri.path);
      try {
        await handler(request);
      } on Object {
        try {
          await request.response.close();
        } on Object {
          // The client may have cancelled the request.
        }
      }
    });
    return wrapper;
  }

  Future<void> close() => _server.close(force: true);
}

Future<void> _serveRange(
  HttpRequest request,
  List<int> body, {
  bool ranges = true,
  Duration delay = Duration.zero,
  int chunk = 64 * 1024,
  int? maxBytes,
  Random? random,
  int maxJitterMs = 0,
}) async {
  final String? rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
  int start = 0;
  int end = body.length - 1;
  bool partial = false;
  if (ranges &&
      rangeHeader != null &&
      rangeHeader.startsWith('bytes=') &&
      rangeHeader.contains('-')) {
    final List<String> parts = rangeHeader
        .substring('bytes='.length)
        .split('-');
    final int? requestedStart = int.tryParse(parts[0]);
    final int? requestedEnd = parts.length > 1 && parts[1].isNotEmpty
        ? int.tryParse(parts[1])
        : body.length - 1;
    if (requestedStart != null && requestedEnd != null) {
      start = requestedStart.clamp(0, body.length - 1);
      end = requestedEnd.clamp(start, body.length - 1);
      partial = true;
    }
  }
  int count = end - start + 1;
  if (maxBytes != null && count > maxBytes) count = maxBytes;
  request.response.statusCode = partial ? HttpStatus.partialContent : 200;
  request.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
  request.response.headers.set(HttpHeaders.contentTypeHeader, 'video/mp4');
  if (partial) {
    request.response.headers.set(
      HttpHeaders.contentRangeHeader,
      'bytes $start-$end/${body.length}',
    );
  }
  // Announce the full requested length so an early close is detected as a
  // truncated response by the client.
  request.response.headers.set(
    HttpHeaders.contentLengthHeader,
    (end - start + 1).toString(),
  );
  final IOSink sink = request.response;
  int written = 0;
  try {
    for (
      int offset = start;
      offset <= end && written < count;
      offset += chunk
    ) {
      final int until = min(end + 1, min(offset + chunk, start + count));
      sink.add(body.sublist(offset, until));
      written += until - offset;
      await sink.flush();
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      if (random != null && maxJitterMs > 0) {
        await Future<void>.delayed(
          Duration(milliseconds: random.nextInt(maxJitterMs + 1)),
        );
      }
    }
    await sink.close();
  } on Object {
    // A cancelled request closes the socket; nothing else to clean.
  }
}

/// Serves a complete 0-0 probe, then sends [headBytes] of a range request and
/// waits on [gate]. This makes "pause while ranges are partial" deterministic
/// instead of depending on how fast the test machine is.
Future<void> _serveGated(
  HttpRequest request,
  List<int> body, {
  required int headBytes,
  required Future<void> gate,
}) async {
  final String? rangeHeader = request.headers.value(HttpHeaders.rangeHeader);
  if (rangeHeader == null || !rangeHeader.startsWith('bytes=')) {
    await _serveRange(request, body);
    return;
  }
  final List<String> parts = rangeHeader.substring('bytes='.length).split('-');
  final int start = int.parse(parts[0]).clamp(0, body.length - 1);
  final int end =
      (parts.length > 1 && parts[1].isNotEmpty
              ? int.parse(parts[1])
              : body.length - 1)
          .clamp(start, body.length - 1);
  request.response.statusCode = HttpStatus.partialContent;
  request.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
  request.response.headers.set(HttpHeaders.contentTypeHeader, 'video/mp4');
  request.response.headers.set(
    HttpHeaders.contentRangeHeader,
    'bytes $start-$end/${body.length}',
  );
  request.response.headers.set(
    HttpHeaders.contentLengthHeader,
    (end - start + 1).toString(),
  );
  final int headEnd = min(end + 1, start + headBytes);
  request.response.add(body.sublist(start, headEnd));
  await request.response.flush();
  await gate;
  try {
    await request.response.close();
  } on Object {
    // The client already paused and closed the socket.
  }
}

class _DeclaredSource implements AnimeSource, DeclaredStreamSource {
  _DeclaredSource({required this.entries, required this.onExpand});

  final List<VideoStream> entries;
  final Future<List<VideoStream>> Function(EpisodeRef, VideoStream) onExpand;
  final List<String> expanded = <String>[];

  @override
  String get id => 'catalogue';

  @override
  int get adapterVersion => 1;

  @override
  FilterCapabilities get filterCapabilities => const FilterCapabilities();

  @override
  bool isRealCover(String? url) => false;

  @override
  Future<PagedResult<LatestEpisode>> getLatestEpisodes(int page) =>
      throw UnimplementedError();

  @override
  Future<PagedResult<AnimeSummary>> getFeatured(int page) =>
      throw UnimplementedError();

  @override
  Future<PagedResult<AnimeSummary>> search(
    String query,
    AnimeFilters filters,
    int page,
  ) => throw UnimplementedError();

  @override
  Future<AnimeDetails> getDetails(AnimeRef ref) => throw UnimplementedError();

  @override
  Future<List<Episode>> getEpisodes(AnimeRef ref) => throw UnimplementedError();

  @override
  Future<List<VideoServer>> getServers(EpisodeRef ref) async => <VideoServer>[
    for (final VideoStream entry in entries)
      VideoServer(
        streams: <VideoStream>[
          VideoStream(
            url: entry.url,
            quality: entry.quality,
            format: entry.format,
            unresolved: true,
          ),
        ],
      ),
  ];

  @override
  Future<List<VideoStream>> expandDeclared(EpisodeRef ref, VideoStream stream) {
    expanded.add(stream.url);
    return onExpand(ref, stream);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late Box<dynamic> box;
  late DownloadStore store;
  final List<_TestServer> servers = <_TestServer>[];
  final List<DownloadItem> seededItems = <DownloadItem>[];

  setUp(() async {
    // TestWidgetsFlutterBinding installs a mock HttpClient that returns 400;
    // these tests use a real local in-process server on loopback only.
    HttpOverrides.global = null;
    dir = await Directory.systemTemp.createTemp('download_engine_test');
    Hive.init(dir.path);
    box = await Hive.openBox<dynamic>('downloads');
    store = DownloadStore(box, dir);
    SharedPreferences.setMockInitialValues(<String, Object>{
      downloadIntegrityCheckKey: true,
    });
    seededItems.clear();
  });

  tearDown(() async {
    for (final _TestServer server in servers) {
      await server.close();
    }
    servers.clear();
    try {
      store.dispose();
    } on Object {
      // A test may have disposed it already.
    }
    await Hive.close();
    try {
      await dir.delete(recursive: true);
    } on Object {
      // The temporary folder may already be gone.
    }
  });

  Episode episode(String key, {int number = 1}) => Episode(
    ref: EpisodeRef(sourceId: 's', animeKey: 'a', key: key),
    number: number,
  );

  AnimeSummary anime() => const AnimeSummary(
    ref: AnimeRef(sourceId: 's', key: 'a'),
    title: 'Anime',
    coverUrl: '',
    bannerUrl: null,
  );

  ResolvedStream stream(
    String url, {
    required int length,
    bool ranges = true,
    VideoFormat format = VideoFormat.mp4,
    String etag = '',
  }) => ResolvedStream(
    url: url,
    quality: '720p',
    format: format,
    headers: const <String, String>{},
    length: length,
    supportsRanges: ranges,
    etag: etag,
  );

  HttpDownloadService buildService({
    required DownloadResolver resolver,
    DownloadStore? withStore,
    DownloadPreferences? preferences,
    DownloadPreferences Function()? preferencesReader,
    MediaLibrary media = const _FakeMediaLibrary(),
    Duration Function(int attempt)? refreshDelay,
  }) {
    return HttpDownloadService(
      store: withStore ?? store,
      repository: () => throw UnimplementedError(),
      preferences: preferencesReader ?? () => preferences ?? _prefs(),
      localize: () => _ar,
      mediaLibrary: media,
      resolveOverride: resolver,
      refreshDelay: refreshDelay,
    );
  }

  Future<_TestServer> server(
    Future<void> Function(HttpRequest request) handler,
  ) async {
    final _TestServer started = await _TestServer.start(handler);
    servers.add(started);
    return started;
  }

  Future<void> waitFor(
    bool Function() condition, {
    Duration timeout = const Duration(seconds: 25),
    String reason = 'condition',
  }) async {
    final DateTime end = DateTime.now().add(timeout);
    while (!condition()) {
      if (DateTime.now().isAfter(end)) fail('Timed out waiting for $reason');
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
  }

  DownloadItem? find(DownloadService service, String id) {
    for (final DownloadItem item in service.items) {
      if (item.id == id) return item;
    }
    return null;
  }

  group('DOWN-01 split correctness', () {
    test('8 MB split with 4 workers equals the source byte for byte, with random timing', () async {
      final Uint8List body = makeMp4(8 * 1024 * 1024);
      final Random random = Random(11);
      final _TestServer http = await server((HttpRequest request) {
        return _serveRange(
          request,
          body,
          delay: const Duration(milliseconds: 1),
          chunk: 64 * 1024,
          random: random,
          maxJitterMs: 2,
        );
      });
      final HttpDownloadService service = buildService(
        resolver: (EpisodeRef ref, {bool refresh = false}) async =>
            <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream('${http.base}/video.mp4', length: body.length),
                ],
              ),
            ],
      );
      addTearDown(service.dispose);
      final Episode ep = episode('split-1');
      final String id = downloadIdFor(ep.ref);
      await service.start(anime: anime(), episode: ep);
      await waitFor(
        () => find(service, id)?.status == DownloadStatus.completed,
        reason: 'split completion',
      );
      final DownloadItem done = find(service, id)!;
      final Uint8List out = await File(done.localPath!).readAsBytes();
      expect(out.length, body.length);
      expect(checksum(out), checksum(body));
      expect(done.ranges.length, 4);
      for (final DownloadRange range in done.ranges) {
        expect(range.done, range.length);
      }
      expect(
        http.ranges.where((String r) => r.startsWith('bytes=')).length,
        greaterThanOrEqualTo(4),
      );
    }, timeout: const Timeout(Duration(seconds: 40)));
  });

  group('DOWN-01/DOWN-02 kill, resume and range bookkeeping', () {
    test(
      'pause mid-transfer resumes each partial range at its exact byte',
      () async {
        final Uint8List body = makeMp4(8 * 1024 * 1024, salt: 3);
        final Completer<void> release = Completer<void>();
        bool gated = true;
        final _TestServer http = await server((HttpRequest request) {
          if (gated) {
            return _serveGated(
              request,
              body,
              headBytes: 256 * 1024,
              gate: release.future,
            );
          }
          return _serveRange(request, body, chunk: 64 * 1024);
        });
        final HttpDownloadService service = buildService(
          resolver: (EpisodeRef ref, {bool refresh = false}) async =>
              <ResolvedServer>[
                ResolvedServer(
                  streams: <ResolvedStream>[
                    stream('${http.base}/v.mp4', length: body.length),
                  ],
                ),
              ],
        );
        final Episode ep = episode('range-resume');
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: anime(), episode: ep);
        await waitFor(() {
          for (int i = 0; i < 4; i++) {
            final File part = File('${store.folderFor(id).path}/video.part.$i');
            if (!part.existsSync() || part.lengthSync() < 64 * 1024) {
              return false;
            }
          }
          return true;
        }, reason: 'partial range part files');
        // Pause while all ranges are still in flight.
        await service.pause(id);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        release.complete();
        final DownloadItem paused = find(service, id)!;
        expect(paused.status, DownloadStatus.paused);
        final List<DownloadRange> layout = paused.ranges;
        expect(layout.length, 4);
        final Map<int, int> partialSizes = <int, int>{};
        for (int i = 0; i < layout.length; i++) {
          final File part = File('${store.folderFor(id).path}/video.part.$i');
          final int size = await part.exists() ? await part.length() : 0;
          expect(size, lessThanOrEqualTo(layout[i].length));
          if (size > 0) partialSizes[i] = size;
        }
        expect(partialSizes.length, 4);
        gated = false;
        service.dispose();
        final int firstHalfRanges = http.ranges.length;
        final DownloadStore nextStore = DownloadStore(box, dir);
        store = nextStore;
        final HttpDownloadService resumed = buildService(
          withStore: nextStore,
          resolver: (EpisodeRef ref, {bool refresh = false}) async =>
              <ResolvedServer>[
                ResolvedServer(
                  streams: <ResolvedStream>[
                    stream('${http.base}/v.mp4', length: body.length),
                  ],
                ),
              ],
        );
        addTearDown(resumed.dispose);
        await resumed.begin();
        await resumed.resume(id);
        await waitFor(
          () => find(resumed, id)?.status == DownloadStatus.completed,
          reason: 'resumed completion',
        );
        final Uint8List out = await File(find(resumed, id)!.localPath!)
            .readAsBytes();
        expect(checksum(out), checksum(body));
        final List<String> secondHalf = http.ranges
            .skip(firstHalfRanges)
            .toList();
        for (final MapEntry<int, int> entry in partialSizes.entries) {
          final DownloadRange range = layout[entry.key];
          if (entry.value >= range.length) continue;
          final int expectedStart = range.start + entry.value;
          expect(
            secondHalf.any(
              (String header) => header == 'bytes=$expectedStart-${range.end}',
            ),
            isTrue,
            reason: 'range ${entry.key} should resume at $expectedStart',
          );
        }
        final DownloadItem done = find(resumed, id)!;
        expect(done.ranges.length, 4);
        for (final DownloadRange range in done.ranges) {
          expect(range.done, range.length);
        }
      },
      timeout: const Timeout(Duration(seconds: 40)),
    );

    test('hard stop with no cleanup resumes from the part files and matches the source', () async {
      final Uint8List body = makeMp4(4 * 1024 * 1024, salt: 5);
      final Completer<void> never = Completer<void>();
      final _TestServer slow = await server((HttpRequest request) {
        return _serveGated(
          request,
          body,
          headBytes: 256 * 1024,
          gate: never.future.timeout(
            const Duration(seconds: 2),
            onTimeout: () {},
          ),
        );
      });
      final Episode ep = episode('hard-stop');
      final String id = downloadIdFor(ep.ref);
      final HttpDownloadService first = buildService(
        resolver: (EpisodeRef ref, {bool refresh = false}) async =>
            <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream('${slow.base}/v.mp4', length: body.length),
                ],
              ),
            ],
      );
      await first.start(anime: anime(), episode: ep);
      await waitFor(() {
        for (int i = 0; i < 2; i++) {
          final File part = File('${store.folderFor(id).path}/video.part.$i');
          if (!part.existsSync() || part.lengthSync() < 64 * 1024) {
            return false;
          }
        }
        return true;
      }, reason: 'partial data before hard stop');
      // Simulate process death: no pause state write, no cleanup.
      first.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      final _TestServer fast = await server((HttpRequest request) {
        return _serveRange(request, body);
      });
      final DownloadStore nextStore = DownloadStore(box, dir);
      store = nextStore;
      final HttpDownloadService second = buildService(
        withStore: nextStore,
        resolver: (EpisodeRef ref, {bool refresh = false}) async =>
            <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream('${fast.base}/v.mp4', length: body.length),
                ],
              ),
            ],
      );
      addTearDown(second.dispose);
      await second.begin();
      await waitFor(
        () => find(second, id)?.status == DownloadStatus.completed,
        reason: 'hard-stop resume completion',
      );
      final Uint8List out = await File(find(second, id)!.localPath!)
          .readAsBytes();
      expect(checksum(out), checksum(body));
      final DownloadItem done = find(second, id)!;
      expect(done.ranges.every((DownloadRange r) => r.isComplete), isTrue);
    }, timeout: const Timeout(Duration(seconds: 40)));

    test('a preallocated full-length part full of zeros is never accepted as complete', () async {
      final Uint8List body = makeMp4(4 * 1024 * 1024, salt: 9);
      final Episode ep = episode('prealloc');
      final String id = downloadIdFor(ep.ref);
      final DownloadItem queued =
          newDownloadItem(
            anime: anime(),
            episode: ep,
            quality: '720p',
          ).copyWith(
            status: DownloadStatus.downloading,
            totalBytes: body.length,
            downloadedBytes: body.length,
            progress: 1,
          );
      await store.put(queued);
      final Directory folder = store.folderFor(id);
      await folder.create(recursive: true);
      // Old buggy engine: full-length preallocated file with zeros.
      await File('${folder.path}/video.part')
          .writeAsBytes(Uint8List(body.length), flush: true);
      final _TestServer http = await server((HttpRequest request) {
        return _serveRange(request, body);
      });
      final DownloadStore nextStore = DownloadStore(box, dir);
      store = nextStore;
      final HttpDownloadService service = buildService(
        withStore: nextStore,
        resolver: (EpisodeRef ref, {bool refresh = false}) async =>
            <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream('${http.base}/v.mp4', length: body.length),
                ],
              ),
            ],
      );
      addTearDown(service.dispose);
      await service.begin();
      await waitFor(
        () => find(service, id)?.status == DownloadStatus.completed,
        reason: 'preallocated re-download',
      );
      final Uint8List out = await File(find(service, id)!.localPath!)
          .readAsBytes();
      expect(out.length, body.length);
      expect(checksum(out), checksum(body));
      expect(checksum(out), isNot(checksum(Uint8List(body.length))));
    }, timeout: const Timeout(Duration(seconds: 40)));
  });

  group('server without range support', () {
    test(
      'falls back to one stream and resume restarts only that file',
      () async {
        final Uint8List body = makeMp4(4 * 1024 * 1024, salt: 13);
        bool heldFirstStream = false;
        final Completer<void> release = Completer<void>();
        addTearDown(() {
          if (!release.isCompleted) release.complete();
        });
        final _TestServer http = await server((HttpRequest request) async {
          final String? range = request.headers.value(HttpHeaders.rangeHeader);
          final bool isRangeProbe = range != null && range.startsWith('bytes=');
          if (!isRangeProbe && !heldFirstStream) {
            // Hold the first full transfer after some bytes so the pause always
            // happens while the file is partial, independent of machine speed.
            heldFirstStream = true;
            request.response.statusCode = HttpStatus.ok;
            request.response.headers.set(
              HttpHeaders.acceptRangesHeader,
              'bytes',
            );
            request.response.headers.set(
              HttpHeaders.contentTypeHeader,
              'video/mp4',
            );
            request.response.headers.set(
              HttpHeaders.contentLengthHeader,
              body.length.toString(),
            );
            request.response.add(body.sublist(0, 512 * 1024));
            await request.response.flush();
            // Hold the response until the test has seen the partial file and
            // paused, so a fast runner cannot finish and rename it first.
            await release.future;
            try {
              request.response.add(body.sublist(512 * 1024));
              await request.response.close();
            } on Object {
              // The client paused and closed the socket.
            }
            return;
          }
          return _serveRange(request, body, ranges: false);
        });
        final Episode ep = episode('no-range');
        final String id = downloadIdFor(ep.ref);
        final HttpDownloadService service = buildService(
          resolver: (EpisodeRef ref, {bool refresh = false}) async =>
              <ResolvedServer>[
                ResolvedServer(
                  streams: <ResolvedStream>[
                    // Claims range support, but the server ignores the header.
                    stream('${http.base}/v.mp4', length: body.length),
                  ],
                ),
              ],
        );
        addTearDown(service.dispose);
        await service.start(anime: anime(), episode: ep);
        final File part = File('${store.folderFor(id).path}/video.part');
        await waitFor(() {
          final DownloadItem? item = find(service, id);
          return item != null &&
              (item.status == DownloadStatus.downloading ||
                  item.status == DownloadStatus.preparing) &&
              part.existsSync() &&
              part.lengthSync() > 0;
        }, reason: 'single stream partial part');
        expect(find(service, id)!.ranges, isEmpty);
        await service.pause(id);
        await Future<void>.delayed(const Duration(milliseconds: 60));
        final DownloadItem paused = find(service, id)!;
        expect(paused.status, DownloadStatus.paused);
        expect(paused.ranges, isEmpty);
        final int oldSize = part.existsSync() ? part.lengthSync() : 0;
        expect(oldSize, greaterThan(0));
        if (!release.isCompleted) release.complete();
        await service.resume(id);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.completed,
          reason: 'no-range completion',
        );
        final Uint8List out = await File(find(service, id)!.localPath!)
            .readAsBytes();
        expect(checksum(out), checksum(body));
        // Only the range probe carried a Range header; the actual transfer(s)
        // fetched the file again from byte zero as one stream.
        expect(http.ranges.every((String r) => r == 'bytes=0-0'), isTrue);
        expect(http.paths.length, greaterThanOrEqualTo(2));
      },
      timeout: const Timeout(Duration(seconds: 40)),
    );
  });

  group('DOWN-03 HLS segments', () {
    test('truncated segment is discarded, complete segment is kept, merge is ordered', () async {
      final List<Uint8List> segments = <Uint8List>[
        Uint8List.fromList(<int>[
          0x47,
          ...List<int>.generate(64 * 1024, (int i) => (i + 1) & 0xff),
        ]),
        Uint8List.fromList(<int>[
          0x47,
          ...List<int>.generate(64 * 1024, (int i) => (i + 3) & 0xff),
        ]),
        Uint8List.fromList(<int>[
          0x47,
          ...List<int>.generate(64 * 1024, (int i) => (i + 5) & 0xff),
        ]),
      ];
      bool slowMiddle = true;
      final _TestServer http = await server((HttpRequest request) async {
        final String path = request.uri.path;
        if (path == '/media.m3u8') {
          final String playlist = <String>[
            '#EXTM3U',
            '#EXT-X-VERSION:3',
            '#EXT-X-TARGETDURATION:2',
            '#EXTINF:2,',
            'seg0.ts',
            '#EXTINF:2,',
            'seg1.ts',
            '#EXTINF:2,',
            'seg2.ts',
            '#EXT-X-ENDLIST',
          ].join('\n');
          request.response.headers.set(
            HttpHeaders.contentTypeHeader,
            'application/vnd.apple.mpegurl',
          );
          request.response.write(playlist);
          await request.response.close();
          return;
        }
        final int index = int.parse(
          RegExp(r'seg(\d+)\.ts').firstMatch(path)!.group(1)!,
        );
        if (index == 1 && slowMiddle) {
          request.response.statusCode = 200;
          request.response.headers.set(
            HttpHeaders.contentLengthHeader,
            segments[index].length.toString(),
          );
          // Send only the first half, then wait to be paused/killed.
          request.response.add(segments[index].sublist(0, 16 * 1024));
          await request.response.flush();
          await Future<void>.delayed(const Duration(seconds: 2));
          try {
            request.response.add(segments[index].sublist(16 * 1024));
            await request.response.close();
          } on Object {
            // Paused request.
          }
          return;
        }
        if (index == 2 && slowMiddle) {
          await Future<void>.delayed(const Duration(milliseconds: 400));
        }
        request.response.statusCode = 200;
        request.response.headers.set(
          HttpHeaders.contentLengthHeader,
          segments[index].length.toString(),
        );
        request.response.add(segments[index]);
        await request.response.close();
      });
      final Episode ep = episode('hls');
      final String id = downloadIdFor(ep.ref);
      final HttpDownloadService service = buildService(
        resolver: (EpisodeRef ref, {bool refresh = false}) async =>
            <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream(
                    '${http.base}/media.m3u8',
                    length: 0,
                    ranges: false,
                    format: VideoFormat.hls,
                  ),
                ],
              ),
            ],
      );
      addTearDown(service.dispose);
      await service.start(anime: anime(), episode: ep);
      await waitFor(() {
        final DownloadItem? item = find(service, id);
        return item != null && item.completedSegments.contains(0);
      }, reason: 'first complete HLS segment');
      await service.pause(id);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final DownloadItem paused = find(service, id)!;
      expect(paused.status, DownloadStatus.paused);
      final Directory folder = store.folderFor(id);
      expect(File('${folder.path}/seg_00000.ts').existsSync(), isTrue);
      expect(File('${folder.path}/seg_00001.ts').existsSync(), isFalse);
      expect(File('${folder.path}/seg_00001.ts.tmp').existsSync(), isFalse);
      // Simulate a hard kill leaving a truncated temp and an untracked final
      // segment; both must be discarded on resume.
      await File('${folder.path}/seg_00002.ts.tmp')
          .writeAsBytes(segments[2].sublist(0, 100), flush: true);
      await File('${folder.path}/seg_00001.ts')
          .writeAsBytes(segments[1].sublist(0, 100), flush: true);
      slowMiddle = false;
      await service.resume(id);
      await waitFor(
        () => find(service, id)?.status == DownloadStatus.completed,
        reason: 'HLS completion',
      );
      final DownloadItem done = find(service, id)!;
      expect(done.completedSegments, <int>[0, 1, 2]);
      final Uint8List out = await File(done.localPath!).readAsBytes();
      final BytesBuilder expected = BytesBuilder();
      for (final Uint8List segment in segments) {
        expected.add(segment);
      }
      expect(done.localPath!.endsWith('.ts'), isTrue);
      expect(checksum(out), checksum(expected.takeBytes()));
      expect(File('${folder.path}/seg_00002.ts.tmp').existsSync(), isFalse);
    }, timeout: const Timeout(Duration(seconds: 40)));
  });

  group('DOWN-06 expired links', () {
    test(
      '403 after N bytes re-resolves the same server first and keeps ranges',
      () async {
        final Uint8List body = makeMp4(8 * 1024 * 1024, salt: 21);
        const int expiry = 512 * 1024;
        final _TestServer expired = await server((HttpRequest request) async {
          final String? range = request.headers.value(HttpHeaders.rangeHeader);
          final int start = int.parse(
            RegExp(r'bytes=(\d+)-').firstMatch(range!)!.group(1)!,
          );
          final int end = int.parse(
            RegExp(r'bytes=\d+-(\d+)').firstMatch(range)!.group(1)!,
          );
          if (start > 0) {
            request.response.statusCode = 403;
            await request.response.close();
            return;
          }
          // Range 0 (and the 0-0 probe) starts; serve only N bytes, then
          // close early so the next request sees the expired 403.
          final int serve = min(expiry, end - start + 1);
          await _serveRange(request, body, maxBytes: serve, chunk: 32 * 1024);
        });
        final _TestServer fresh = await server((HttpRequest request) {
          return _serveRange(request, body);
        });
        final List<bool> refreshes = <bool>[];
        final HttpDownloadService service = buildService(
          resolver: (EpisodeRef ref, {bool refresh = false}) async {
            refreshes.add(refresh);
            return <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream(
                    '${(refresh ? fresh : expired).base}/v.mp4',
                    length: body.length,
                  ),
                ],
              ),
            ];
          },
        );
        addTearDown(service.dispose);
        final Episode ep = episode('expired-same');
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: anime(), episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.completed,
          timeout: const Duration(seconds: 35),
          reason: 'expired-link completion',
        );
        expect(refreshes, contains(true));
        final Uint8List out = await File(find(service, id)!.localPath!)
            .readAsBytes();
        expect(checksum(out), checksum(body));
        // Range 0 continued after the bytes already stored on the old link.
        expect(
          fresh.ranges.any((String r) => r.startsWith('bytes=$expiry-')),
          isTrue,
          reason: 'completed range bytes must be kept, got ${fresh.ranges}',
        );
      },
      timeout: const Timeout(Duration(seconds: 40)),
    );

    test(
      'a refreshed link with a different total restarts only that file',
      () async {
        final Uint8List oldBody = makeMp4(8 * 1024 * 1024, salt: 25);
        final Uint8List newBody = makeMp4(6 * 1024 * 1024, salt: 27);
        const int expiry = 512 * 1024;
        final _TestServer expired = await server((HttpRequest request) async {
          final String? range = request.headers.value(HttpHeaders.rangeHeader);
          final int start = int.parse(
            RegExp(r'bytes=(\d+)-').firstMatch(range!)!.group(1)!,
          );
          final int end = int.parse(
            RegExp(r'bytes=\d+-(\d+)').firstMatch(range)!.group(1)!,
          );
          if (start > 0) {
            request.response.statusCode = 410;
            await request.response.close();
            return;
          }
          await _serveRange(
            request,
            oldBody,
            maxBytes: min(expiry, end - start + 1),
            chunk: 32 * 1024,
          );
        });
        final _TestServer fresh = await server((HttpRequest request) {
          return _serveRange(request, newBody);
        });
        final HttpDownloadService service = buildService(
          resolver: (EpisodeRef ref, {bool refresh = false}) async =>
              <ResolvedServer>[
                ResolvedServer(
                  streams: <ResolvedStream>[
                    stream(
                      '${(refresh ? fresh : expired).base}/v.mp4',
                      length: refresh ? newBody.length : oldBody.length,
                    ),
                  ],
                ),
              ],
        );
        addTearDown(service.dispose);
        final Episode ep = episode('expired-diff');
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: anime(), episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.completed,
          timeout: const Duration(seconds: 35),
          reason: 'different-total completion',
        );
        final DownloadItem done = find(service, id)!;
        final Uint8List out = await File(done.localPath!).readAsBytes();
        expect(out.length, newBody.length);
        expect(checksum(out), checksum(newBody));
        expect(checksum(out), isNot(checksum(oldBody)));
        expect(done.totalBytes, newBody.length);
        expect(
          done.ranges.fold<int>(
            0,
            (int sum, DownloadRange r) => sum + r.length,
          ),
          newBody.length,
        );
      },
      timeout: const Timeout(Duration(seconds: 40)),
    );
  });

  group('manual server/quality selection for downloads', () {
    test('declared source uses fallback only at selection and downloads that entry', () async {
      final Uint8List high = makeMp4(1024 * 1024, salt: 41);
      final Uint8List low = makeMp4(1024 * 1024, salt: 43);
      final _TestServer http = await server((HttpRequest request) async {
        if (request.method == 'HEAD') {
          final List<int> body = request.uri.path == '/one.mp4' ? high : low;
          request.response.statusCode = 200;
          request.response.headers.set(
            HttpHeaders.contentTypeHeader,
            'video/mp4',
          );
          request.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
          request.response.headers.set(
            HttpHeaders.contentLengthHeader,
            body.length.toString(),
          );
          await request.response.close();
          return;
        }
        await _serveRange(request, request.uri.path == '/one.mp4' ? high : low);
      });
      final _DeclaredSource source = _DeclaredSource(
        entries: <VideoStream>[
          VideoStream(
            url: '${http.base}/one.mp4',
            quality: '1080p',
            format: VideoFormat.mp4,
          ),
          VideoStream(
            url: '${http.base}/two.mp4',
            quality: '480p',
            format: VideoFormat.mp4,
          ),
        ],
        onExpand: (EpisodeRef ref, VideoStream stream) async => <VideoStream>[
          VideoStream(
            url: stream.url,
            quality: stream.quality,
            format: VideoFormat.mp4,
          ),
        ],
      );
      final AnimeRepository repository = AnimeRepository(
        sources: <AnimeSource>[source],
      );
      final HttpDownloadService service = HttpDownloadService(
        store: store,
        repository: () => repository,
        preferences: _prefs,
        localize: () => _ar,
        mediaLibrary: const _FakeMediaLibrary(),
      );
      addTearDown(service.dispose);
      const Episode ep = Episode(
        ref: EpisodeRef(
          sourceId: 'catalogue',
          animeKey: 'a',
          key: 'declared-fallback',
        ),
        number: 1,
      );
      const AnimeSummary declaredAnime = AnimeSummary(
        ref: AnimeRef(sourceId: 'catalogue', key: 'a'),
        title: 'Anime',
        coverUrl: '',
      );
      final String id = downloadIdFor(ep.ref);
      await service.start(anime: declaredAnime, episode: ep);
      await waitFor(
        () => find(service, id)?.status == DownloadStatus.completed,
        timeout: const Duration(seconds: 30),
        reason: 'declared fallback completion',
      );
      final DownloadItem done = find(service, id)!;
      expect(done.quality, '480p');
      expect(done.height, 480);
      final Uint8List out = await File(done.localPath!).readAsBytes();
      expect(checksum(out), checksum(low));
      // Only the chosen entry was expanded and fetched.
      expect(source.expanded, <String>['${http.base}/two.mp4']);
      expect(http.paths.toSet(), contains('/two.mp4'));
      expect(http.paths, isNot(contains('/one.mp4')));
    }, timeout: const Timeout(Duration(seconds: 40)));

    test(
      'declared link refresh keeps the same entry and never switches quality',
      () async {
        final Uint8List body = makeMp4(1024 * 1024, salt: 47);
        const int expiry = 128 * 1024;
        final _TestServer expired = await server((HttpRequest request) async {
          if (request.method == 'HEAD') {
            request.response.statusCode = 200;
            request.response.headers.set(
              HttpHeaders.contentTypeHeader,
              'video/mp4',
            );
            request.response.headers.set(
              HttpHeaders.acceptRangesHeader,
              'bytes',
            );
            request.response.headers.set(
              HttpHeaders.contentLengthHeader,
              body.length.toString(),
            );
            await request.response.close();
            return;
          }
          final String? range = request.headers.value(HttpHeaders.rangeHeader);
          if (range == null || !range.startsWith('bytes=')) {
            await _serveRange(
              request,
              body,
              maxBytes: expiry,
              chunk: 32 * 1024,
            );
            return;
          }
          final int start = int.parse(
            RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!,
          );
          final int end = int.parse(
            RegExp(r'bytes=\d+-(\d+)').firstMatch(range)!.group(1)!,
          );
          if (start > 0) {
            request.response.statusCode = 403;
            await request.response.close();
            return;
          }
          await _serveRange(
            request,
            body,
            maxBytes: min(expiry, end - start + 1),
            chunk: 32 * 1024,
          );
        });
        final _TestServer fresh = await server((HttpRequest request) async {
          if (request.method == 'HEAD') {
            request.response.statusCode = 200;
            request.response.headers.set(
              HttpHeaders.contentTypeHeader,
              'video/mp4',
            );
            request.response.headers.set(
              HttpHeaders.acceptRangesHeader,
              'bytes',
            );
            request.response.headers.set(
              HttpHeaders.contentLengthHeader,
              body.length.toString(),
            );
            await request.response.close();
            return;
          }
          await _serveRange(request, body);
        });
        int expands = 0;
        final _DeclaredSource source = _DeclaredSource(
          entries: <VideoStream>[
            VideoStream(
              url: '${expired.base}/entry.mp4',
              quality: '720p',
              format: VideoFormat.mp4,
            ),
            VideoStream(
              url: '${fresh.base}/other.mp4',
              quality: '480p',
              format: VideoFormat.mp4,
            ),
          ],
          onExpand: (EpisodeRef ref, VideoStream stream) async {
            expands++;
            return <VideoStream>[
              VideoStream(
                url: expands == 1
                    ? '${expired.base}/entry.mp4'
                    : '${fresh.base}/entry.mp4',
                quality: stream.quality,
                format: VideoFormat.mp4,
              ),
            ];
          },
        );
        final AnimeRepository repository = AnimeRepository(
          sources: <AnimeSource>[source],
        );
        final HttpDownloadService service = HttpDownloadService(
          store: store,
          repository: () => repository,
          preferences: _prefs,
          localize: () => _ar,
          mediaLibrary: const _FakeMediaLibrary(),
        );
        addTearDown(service.dispose);
        const Episode ep = Episode(
          ref: EpisodeRef(
            sourceId: 'catalogue',
            animeKey: 'a',
            key: 'declared-refresh',
          ),
          number: 1,
        );
        const AnimeSummary declaredAnime = AnimeSummary(
          ref: AnimeRef(sourceId: 'catalogue', key: 'a'),
          title: 'Anime',
          coverUrl: '',
        );
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: declaredAnime, episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.completed,
          timeout: const Duration(seconds: 35),
          reason: 'declared refresh completion',
        );
        final DownloadItem done = find(service, id)!;
        expect(done.quality, '720p');
        expect(done.height, 720);
        expect(expands, greaterThanOrEqualTo(2));
        expect(fresh.paths, contains('/entry.mp4'));
        expect(fresh.paths, isNot(contains('/other.mp4')));
        expect(expired.paths, isNot(contains('/other.mp4')));
        final Uint8List out = await File(done.localPath!).readAsBytes();
        expect(checksum(out), checksum(body));
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );

    test(
      'refreshing a plain server never substitutes another server or quality',
      () async {
        final Uint8List body = makeMp4(1024 * 1024, salt: 51);
        final Uint8List otherBody = makeMp4(1024 * 1024, salt: 53);
        final _TestServer expired = await server((HttpRequest request) async {
          final String? range = request.headers.value(HttpHeaders.rangeHeader);
          final int start = range == null
              ? 0
              : int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
          if (request.method != 'HEAD' && start > 0) {
            request.response.statusCode = 403;
            await request.response.close();
            return;
          }
          await _serveRange(
            request,
            body,
            maxBytes: request.method == 'HEAD' ? null : 64 * 1024,
            chunk: 16 * 1024,
          );
        });
        final _TestServer wrong = await server((HttpRequest request) async {
          await _serveRange(request, otherBody);
        });
        final HttpDownloadService service = buildService(
          resolver: (EpisodeRef ref, {bool refresh = false}) async =>
              <ResolvedServer>[
                if (!refresh)
                  ResolvedServer(
                    streams: <ResolvedStream>[
                      stream('${expired.base}/v.mp4', length: body.length),
                    ],
                  )
                else
                  ResolvedServer(
                    streams: <ResolvedStream>[
                      ResolvedStream(
                        url: '${wrong.base}/other.mp4',
                        quality: '480p',
                        format: VideoFormat.mp4,
                        headers: const <String, String>{},
                        length: otherBody.length,
                      ),
                    ],
                  ),
              ],
        );
        addTearDown(service.dispose);
        final Episode ep = episode('no-switch-refresh');
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: anime(), episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.failed,
          timeout: const Duration(seconds: 30),
          reason: 'fails instead of switching',
        );
        final DownloadItem failed = find(service, id)!;
        expect(failed.failureReason, DownloadFailureReason.linkExpired);
        expect(failed.quality, '720p');
        expect(wrong.paths, isEmpty);
      },
      timeout: const Timeout(Duration(seconds: 40)),
    );
  });

  group('network transitions', () {
    test('Wi-Fi-only and network loss pause into waitingForWifi and resume without burning retries', () async {
      final Uint8List body = makeMp4(4 * 1024 * 1024, salt: 31);
      final Completer<void> release = Completer<void>();
      bool gated = true;
      final _TestServer http = await server((HttpRequest request) {
        if (gated) {
          return _serveGated(
            request,
            body,
            headBytes: 256 * 1024,
            gate: release.future,
          );
        }
        return _serveRange(request, body, chunk: 64 * 1024);
      });
      final Episode ep = episode('network');
      final String id = downloadIdFor(ep.ref);
      final HttpDownloadService service = buildService(
        preferences: _prefs(wifiOnly: true),
        resolver: (EpisodeRef ref, {bool refresh = false}) async =>
            <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream('${http.base}/v.mp4', length: body.length),
                ],
              ),
            ],
      );
      addTearDown(service.dispose);
      await service.start(anime: anime(), episode: ep);
      await waitFor(() {
        for (int i = 0; i < 2; i++) {
          final File part = File('${store.folderFor(id).path}/video.part.$i');
          if (!part.existsSync() || part.lengthSync() < 64 * 1024) {
            return false;
          }
        }
        return true;
      }, reason: 'partial download before network change');
      service.debugSetNetwork(online: true, wifi: false);
      await waitFor(
        () => find(service, id)?.status == DownloadStatus.waitingForWifi,
        reason: 'wifi-only pause',
      );
      expect(find(service, id)!.failureReason, isNull);
      service.debugSetNetwork(online: false, wifi: false);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(find(service, id)!.status, DownloadStatus.waitingForWifi);
      expect(find(service, id)!.failureReason, isNull);
      // Mobile returns, but Wi-Fi-only keeps it paused.
      service.debugSetNetwork(online: true, wifi: false);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(find(service, id)!.status, DownloadStatus.waitingForWifi);
      expect(find(service, id)!.failureReason, isNull);
      release.complete();
      gated = false;
      service.debugSetNetwork(online: true, wifi: true);
      await waitFor(
        () => find(service, id)?.status == DownloadStatus.completed,
        reason: 'network resume completion',
      );
      final Uint8List out = await File(find(service, id)!.localPath!)
          .readAsBytes();
      expect(checksum(out), checksum(body));
    }, timeout: const Timeout(Duration(seconds: 40)));
  });

  group('DOWN-05 notification actions after cold launch', () {
    test(
      'launch details action id is parsed and pending action is consumed',
      () async {
        expect(
          parseDownloadAction('pause:ep_1')?.action,
          DownloadNotificationAction.pause,
        );
        expect(
          parseDownloadAction('retry:ep_1')?.action,
          DownloadNotificationAction.retry,
        );
        expect(parseDownloadAction('watch'), isNull);
        SharedPreferences.setMockInitialValues(<String, Object>{});
        await notificationTapBackground(
          const NotificationResponse(
            notificationResponseType:
                NotificationResponseType.selectedNotificationAction,
            actionId: 'cancel:ep_42',
          ),
        );
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(pendingDownloadActionKey), contains('ep_42'));
        final DownloadNotificationIntent? pending =
            await consumePendingDownloadAction();
        expect(pending?.action, DownloadNotificationAction.cancel);
        expect(pending?.downloadId, 'ep_42');

        downloadNotificationIntent.value = null;
        NotificationService.instance.debugConfigure(
          ready: true,
          enabled: true,
          launch: () async => const NotificationAppLaunchDetails(
            true,
            notificationResponse: NotificationResponse(
              notificationResponseType:
                  NotificationResponseType.selectedNotificationAction,
              actionId: 'pause:ep_7',
            ),
          ),
        );
        await NotificationService.instance.consumeLaunch();
        final DownloadNotificationIntent? launched =
            downloadNotificationIntent.value;
        expect(launched?.action, DownloadNotificationAction.pause);
        expect(launched?.downloadId, 'ep_7');
        downloadNotificationIntent.value = null;
        NotificationService.instance.debugConfigure(
          ready: false,
          enabled: false,
          launch: null,
        );
      },
    );

    test('the launched action changes only the addressed task', () async {
      final DownloadItem a = DownloadItem(
        id: 'ep_a',
        anime: anime(),
        episodeRef: episode('a').ref,
        episodeNumber: 1,
        episodeTitle: null,
        quality: '720p',
        status: DownloadStatus.downloading,
        createdAt: DateTime(2026, 1, 1),
      );
      final DownloadItem b = DownloadItem(
        id: 'ep_b',
        anime: anime(),
        episodeRef: episode('b').ref,
        episodeNumber: 2,
        episodeTitle: null,
        quality: '720p',
        status: DownloadStatus.downloading,
        createdAt: DateTime(2026, 1, 2),
      );
      await store.put(a);
      await store.put(b);
      final HttpDownloadService service = buildService(
        resolver: (EpisodeRef ref, {bool refresh = false}) async =>
            const <ResolvedServer>[],
      );
      addTearDown(service.dispose);
      final DownloadNotificationIntent? intent = parseDownloadAction(
        'pause:ep_b',
      );
      expect(intent, isNotNull);
      // Same mapping the app listener applies.
      switch (intent!.action) {
        case DownloadNotificationAction.pause:
          await service.pause(intent.downloadId);
        case DownloadNotificationAction.resume:
        case DownloadNotificationAction.retry:
          await service.resume(intent.downloadId);
        case DownloadNotificationAction.cancel:
          await service.cancel(intent.downloadId);
      }
      expect(find(service, 'ep_a')?.status, DownloadStatus.downloading);
      expect(find(service, 'ep_b')?.status, DownloadStatus.paused);
    });
  });

  group('state machine and queue', () {
    test(
      'only legal transitions exist and the queue honours limit and order',
      () {
        expect(
          canTransition(DownloadStatus.completed, DownloadStatus.downloading),
          isFalse,
        );
        expect(
          canTransition(DownloadStatus.cancelled, DownloadStatus.completed),
          isFalse,
        );
        expect(
          canTransition(DownloadStatus.failed, DownloadStatus.downloading),
          isFalse,
        );
        expect(
          canTransition(DownloadStatus.paused, DownloadStatus.completed),
          isFalse,
        );
        final List<DownloadItem> items = <DownloadItem>[
          for (int i = 3; i >= 1; i--)
            DownloadItem(
              id: 'ep_$i',
              anime: anime(),
              episodeRef: episode('queue$i').ref,
              episodeNumber: i,
              episodeTitle: null,
              quality: '720p',
              status: DownloadStatus.queued,
              createdAt: DateTime(2026, 1, 1, 0, i),
            ),
        ];
        expect(nextStartableIds(items, limit: 2), <String>['ep_1', 'ep_2']);
        expect(
          nextStartableIds(items, limit: 2, wifiOnly: true, onWifi: false),
          isEmpty,
        );
      },
    );

    test(
      'engine starts queued tasks in order and never exceeds the limit',
      () async {
        final Map<String, Completer<void>> gates = <String, Completer<void>>{
          '/e1.mp4': Completer<void>(),
          '/e2.mp4': Completer<void>(),
          '/e3.mp4': Completer<void>(),
        };
        final List<String> started = <String>[];
        final _TestServer http = await server((HttpRequest request) async {
          started.add(request.uri.path);
          await gates[request.uri.path]!.future;
          final Uint8List body = makeMp4(64 * 1024);
          request.response.headers.set(
            HttpHeaders.contentLengthHeader,
            body.length.toString(),
          );
          request.response.add(body);
          await request.response.close();
        });
        final HttpDownloadService service = buildService(
          preferences: _prefs(concurrent: 2),
          resolver: (EpisodeRef ref, {bool refresh = false}) async {
            final String key = ref.key;
            return <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream(
                    '${http.base}/$key.mp4',
                    length: 64 * 1024,
                    ranges: false,
                  ),
                ],
              ),
            ];
          },
        );
        addTearDown(service.dispose);
        await service.start(anime: anime(), episode: episode('e1', number: 1));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await service.start(anime: anime(), episode: episode('e2', number: 2));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await service.start(anime: anime(), episode: episode('e3', number: 3));
        await waitFor(
          () => started.length >= 2,
          reason: 'two concurrent starts',
        );
        expect(started.take(2).toList(), <String>['/e1.mp4', '/e2.mp4']);
        expect(
          find(service, downloadIdFor(episode('e3').ref))!.status,
          DownloadStatus.queued,
        );
        gates['/e1.mp4']!.complete();
        gates['/e2.mp4']!.complete();
        await waitFor(() => started.length >= 3, reason: 'third start');
        expect(started[2], '/e3.mp4');
        gates['/e3.mp4']!.complete();
        await waitFor(
          () => service.items.every(
            (DownloadItem i) => i.status == DownloadStatus.completed,
          ),
          reason: 'queue completion',
        );
      },
    );

    test('a failed task hands the queue to the next one', () async {
      final Uint8List body = makeMp4(64 * 1024);
      final _TestServer http = await server((HttpRequest request) async {
        request.response.headers.set(
          HttpHeaders.contentLengthHeader,
          body.length.toString(),
        );
        request.response.add(body);
        await request.response.close();
      });
      final HttpDownloadService service = buildService(
        preferences: _prefs(concurrent: 1),
        resolver: (EpisodeRef ref, {bool refresh = false}) async {
          if (ref.key == 'bad') return const <ResolvedServer>[];
          return <ResolvedServer>[
            ResolvedServer(
              streams: <ResolvedStream>[
                stream(
                  '${http.base}/${ref.key}.mp4',
                  length: body.length,
                  ranges: false,
                ),
              ],
            ),
          ];
        },
      );
      addTearDown(service.dispose);
      final Episode bad = episode('bad', number: 1);
      final Episode good = episode('good', number: 2);
      await service.start(anime: anime(), episode: bad);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await service.start(anime: anime(), episode: good);
      await waitFor(
        () =>
            find(service, downloadIdFor(bad.ref))?.status ==
                DownloadStatus.failed &&
            find(service, downloadIdFor(good.ref))?.status ==
                DownloadStatus.completed,
        reason: 'failed task does not stop the queue',
      );
    });

    test('cancelling the running task starts the next one at once', () async {
      final Completer<void> firstGate = Completer<void>();
      final Completer<void> secondGate = Completer<void>();
      final List<String> started = <String>[];
      final _TestServer http = await server((HttpRequest request) async {
        started.add(request.uri.path);
        if (request.uri.path == '/c1.mp4') {
          await firstGate.future;
        } else {
          await secondGate.future;
        }
        final Uint8List body = makeMp4(64 * 1024);
        request.response.headers.set(
          HttpHeaders.contentLengthHeader,
          body.length.toString(),
        );
        request.response.add(body);
        await request.response.close();
      });
      final HttpDownloadService service = buildService(
        preferences: _prefs(concurrent: 1),
        resolver: (EpisodeRef ref, {bool refresh = false}) async =>
            <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream(
                    '${http.base}/${ref.key}.mp4',
                    length: 64 * 1024,
                    ranges: false,
                  ),
                ],
              ),
            ],
      );
      addTearDown(service.dispose);
      final Episode first = episode('c1', number: 1);
      final Episode second = episode('c2', number: 2);
      await service.start(anime: anime(), episode: first);
      await waitFor(() => started.contains('/c1.mp4'), reason: 'first starts');
      await service.start(anime: anime(), episode: second);
      await service.cancel(downloadIdFor(first.ref));
      await waitFor(
        () => started.contains('/c2.mp4'),
        reason: 'next starts after cancel',
      );
      secondGate.complete();
      firstGate.complete();
      await waitFor(
        () =>
            find(service, downloadIdFor(second.ref))?.status ==
            DownloadStatus.completed,
        reason: 'second completes after cancel',
      );
    });

    test('pausing the running task starts the next one at once', () async {
      final Completer<void> firstGate = Completer<void>();
      final Completer<void> secondGate = Completer<void>();
      final List<String> started = <String>[];
      final _TestServer http = await server((HttpRequest request) async {
        started.add(request.uri.path);
        if (request.uri.path == '/p1.mp4') {
          await firstGate.future;
        } else {
          await secondGate.future;
        }
        final Uint8List body = makeMp4(64 * 1024);
        request.response.headers.set(
          HttpHeaders.contentLengthHeader,
          body.length.toString(),
        );
        request.response.add(body);
        await request.response.close();
      });
      final HttpDownloadService service = buildService(
        preferences: _prefs(concurrent: 1),
        resolver: (EpisodeRef ref, {bool refresh = false}) async =>
            <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream(
                    '${http.base}/${ref.key}.mp4',
                    length: 64 * 1024,
                    ranges: false,
                  ),
                ],
              ),
            ],
      );
      addTearDown(service.dispose);
      final Episode first = episode('p1', number: 1);
      final Episode second = episode('p2', number: 2);
      await service.start(anime: anime(), episode: first);
      await waitFor(() => started.contains('/p1.mp4'), reason: 'first starts');
      await service.start(anime: anime(), episode: second);
      await service.pause(downloadIdFor(first.ref));
      await waitFor(
        () => started.contains('/p2.mp4'),
        reason: 'next starts after pause',
      );
      secondGate.complete();
      firstGate.complete();
      await waitFor(
        () =>
            find(service, downloadIdFor(second.ref))?.status ==
            DownloadStatus.completed,
        reason: 'second completes after pause',
      );
      expect(
        find(service, downloadIdFor(first.ref))?.status,
        DownloadStatus.paused,
      );
    });
  });

  group('integrity check', () {
    test(
      'valid files pass; truncated and zero-filled files are flagged and kept',
      () async {
        final Uint8List valid = makeMp4(256 * 1024);
        final Episode ep1 = episode('valid');
        final Episode ep2 = episode('truncated');
        final Episode ep3 = episode('zero');
        final File validFile = File('${dir.path}/valid.mp4');
        final File truncatedFile = File('${dir.path}/truncated.mp4');
        final File zeroFile = File('${dir.path}/zero.mp4');
        await validFile.writeAsBytes(valid, flush: true);
        await truncatedFile.writeAsBytes(valid.sublist(0, 1024), flush: true);
        await zeroFile.writeAsBytes(Uint8List(valid.length), flush: true);
        DownloadItem completed(Episode ep, File file) => DownloadItem(
          id: downloadIdFor(ep.ref),
          anime: anime(),
          episodeRef: ep.ref,
          episodeNumber: ep.number,
          episodeTitle: null,
          quality: '720p',
          status: DownloadStatus.completed,
          localPath: file.path,
          totalBytes: valid.length,
          downloadedBytes: valid.length,
          progress: 1,
          payloadComplete: true,
          createdAt: DateTime(2026, 1, 1),
        );
        final DownloadItem ok = completed(ep1, validFile);
        final DownloadItem truncated = completed(ep2, truncatedFile);
        final DownloadItem zero = completed(ep3, zeroFile);
        await store.put(ok);
        await store.put(truncated);
        await store.put(zero);

        expect(await verifyCompletedDownload(ok), isTrue);
        expect(await verifyCompletedDownload(truncated), isFalse);
        expect(await verifyCompletedDownload(zero), isFalse);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final DownloadStore nextStore = DownloadStore(box, dir);
        store = nextStore;
        final HttpDownloadService service = buildService(
          withStore: nextStore,
          resolver: (EpisodeRef ref, {bool refresh = false}) async =>
              const <ResolvedServer>[],
        );
        addTearDown(service.dispose);
        await service.restore();
        expect(find(service, ok.id)!.status, DownloadStatus.completed);
        final DownloadItem corruptTruncated = find(service, truncated.id)!;
        final DownloadItem corruptZero = find(service, zero.id)!;
        expect(corruptTruncated.status, DownloadStatus.failed);
        expect(corruptTruncated.failureReason, DownloadFailureReason.corrupt);
        expect(corruptTruncated.failure, _ar.downloadCorrupt);
        expect(corruptTruncated.failure, 'الملف تالف');
        expect(corruptZero.status, DownloadStatus.failed);
        expect(corruptZero.failureReason, DownloadFailureReason.corrupt);
        // The check must never delete user files.
        expect(validFile.existsSync(), isTrue);
        expect(truncatedFile.existsSync(), isTrue);
        expect(zeroFile.existsSync(), isTrue);
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool(downloadIntegrityCheckKey), isTrue);
      },
    );
  });

  group('link expiry and file identity', () {
    test(
      '404 is re-extracted and the download completes on the new link',
      () async {
        final Uint8List body = makeMp4(8 * 1024 * 1024, salt: 61);
        final _TestServer gone = await server((HttpRequest request) async {
          request.response.statusCode = 404;
          await request.response.close();
        });
        final _TestServer fresh = await server((HttpRequest request) {
          return _serveRange(request, body);
        });
        final List<bool> refreshes = <bool>[];
        final HttpDownloadService service = buildService(
          resolver: (EpisodeRef ref, {bool refresh = false}) async {
            refreshes.add(refresh);
            return <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream(
                    '${(refresh ? fresh : gone).base}/v.mp4',
                    length: body.length,
                  ),
                ],
              ),
            ];
          },
        );
        addTearDown(service.dispose);
        final Episode ep = episode('expired-404');
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: anime(), episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.completed,
          timeout: const Duration(seconds: 35),
          reason: '404 refresh completion',
        );
        expect(refreshes, contains(true));
        expect(
          checksum(await File(find(service, id)!.localPath!).readAsBytes()),
          checksum(body),
        );
      },
      timeout: const Timeout(Duration(seconds: 40)),
    );

    test(
      'an HTML answer is treated as an expired link and re-extracted',
      () async {
        final Uint8List body = makeMp4(2 * 1024 * 1024, salt: 63);
        final _TestServer expired = await server((HttpRequest request) async {
          request.response.headers.set(
            HttpHeaders.contentTypeHeader,
            'text/html',
          );
          request.response.write('<html><body>expired</body></html>');
          await request.response.close();
        });
        final _TestServer fresh = await server((HttpRequest request) {
          return _serveRange(request, body);
        });
        final List<bool> refreshes = <bool>[];
        final HttpDownloadService service = buildService(
          resolver: (EpisodeRef ref, {bool refresh = false}) async {
            refreshes.add(refresh);
            return <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream(
                    '${(refresh ? fresh : expired).base}/v.mp4',
                    length: body.length,
                  ),
                ],
              ),
            ];
          },
        );
        addTearDown(service.dispose);
        final Episode ep = episode('expired-html');
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: anime(), episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.completed,
          timeout: const Duration(seconds: 35),
          reason: 'HTML refresh completion',
        );
        expect(refreshes, contains(true));
        expect(
          checksum(await File(find(service, id)!.localPath!).readAsBytes()),
          checksum(body),
        );
      },
      timeout: const Timeout(Duration(seconds: 40)),
    );

    test('a same-size file with a new ETag restarts from zero and never merges two files', () async {
      final Uint8List oldBody = makeMp4(8 * 1024 * 1024, salt: 65);
      final Uint8List newBody = makeMp4(8 * 1024 * 1024, salt: 67);
      expect(oldBody.length, newBody.length);
      const int expiry = 512 * 1024;
      final _TestServer expired = await server((HttpRequest request) async {
        final String? range = request.headers.value(HttpHeaders.rangeHeader);
        if (range == null || !range.startsWith('bytes=')) {
          await _serveRange(request, oldBody, maxBytes: min(expiry, 32 * 1024));
          return;
        }
        final int start = int.parse(
          RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!,
        );
        final int end = int.parse(
          RegExp(r'bytes=\d+-(\d+)').firstMatch(range)!.group(1)!,
        );
        if (start > 0) {
          request.response.statusCode = 403;
          await request.response.close();
          return;
        }
        await _serveRange(
          request,
          oldBody,
          maxBytes: min(expiry, end - start + 1),
          chunk: 32 * 1024,
        );
      });
      final _TestServer fresh = await server((HttpRequest request) {
        return _serveRange(request, newBody);
      });
      final List<bool> refreshes = <bool>[];
      final HttpDownloadService service = buildService(
        resolver: (EpisodeRef ref, {bool refresh = false}) async {
          refreshes.add(refresh);
          return <ResolvedServer>[
            ResolvedServer(
              streams: <ResolvedStream>[
                stream(
                  '${(refresh ? fresh : expired).base}/v.mp4',
                  length: oldBody.length,
                  etag: refresh ? '"v2"' : '"v1"',
                ),
              ],
            ),
          ];
        },
      );
      addTearDown(service.dispose);
      final Episode ep = episode('etag-changed');
      final String id = downloadIdFor(ep.ref);
      await service.start(anime: anime(), episode: ep);
      await waitFor(
        () => find(service, id)?.status == DownloadStatus.completed,
        timeout: const Duration(seconds: 35),
        reason: 'ETag restart completion',
      );
      final DownloadItem done = find(service, id)!;
      expect(refreshes, contains(true));
      expect(done.etag, '"v2"');
      final Uint8List out = await File(done.localPath!).readAsBytes();
      expect(out.length, newBody.length);
      expect(checksum(out), checksum(newBody));
      expect(checksum(out), isNot(checksum(oldBody)));
    }, timeout: const Timeout(Duration(seconds: 45)));
  });

  group('download settings apply immediately', () {
    test(
      'raising the concurrency limit starts the next queued episode at once',
      () async {
        final Map<String, Completer<void>> gates = <String, Completer<void>>{
          '/q1.mp4': Completer<void>(),
          '/q2.mp4': Completer<void>(),
          '/q3.mp4': Completer<void>(),
        };
        final List<String> started = <String>[];
        final _TestServer http = await server((HttpRequest request) async {
          started.add(request.uri.path);
          await gates[request.uri.path]!.future;
          final Uint8List body = makeMp4(64 * 1024);
          request.response.headers.set(
            HttpHeaders.contentLengthHeader,
            body.length.toString(),
          );
          request.response.add(body);
          await request.response.close();
        });
        DownloadPreferences current = _prefs(concurrent: 1);
        final HttpDownloadService service = buildService(
          preferencesReader: () => current,
          resolver: (EpisodeRef ref, {bool refresh = false}) async {
            final String key = ref.key;
            return <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream(
                    '${http.base}/$key.mp4',
                    length: 64 * 1024,
                    ranges: false,
                  ),
                ],
              ),
            ];
          },
        );
        addTearDown(() {
          for (final Completer<void> gate in gates.values) {
            if (!gate.isCompleted) gate.complete();
          }
          service.dispose();
        });
        await service.start(anime: anime(), episode: episode('q1', number: 1));
        await waitFor(() => started.isNotEmpty, reason: 'first start');
        await service.start(anime: anime(), episode: episode('q2', number: 2));
        await service.start(anime: anime(), episode: episode('q3', number: 3));
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(started, <String>['/q1.mp4']);
        current = current.copyWith(concurrentDownloads: 2);
        service.applyPreferences(current);
        await waitFor(
          () => started.length >= 2,
          reason: 'second start after setting',
        );
        expect(started.take(2).toList(), <String>['/q1.mp4', '/q2.mp4']);
        for (final Completer<void> gate in gates.values) {
          if (!gate.isCompleted) gate.complete();
        }
        await waitFor(
          () => service.items.every(
            (DownloadItem i) => i.status == DownloadStatus.completed,
          ),
          reason: 'queue completion',
        );
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    test(
      'turning Wi-Fi-only on pauses running downloads and off resumes them',
      () async {
        final Uint8List body = makeMp4(256 * 1024, salt: 71);
        final _TestServer http = await server((HttpRequest request) {
          return _serveRange(request, body, ranges: false);
        });
        DownloadPreferences current = _prefs(wifiOnly: false);
        final HttpDownloadService service = buildService(
          preferencesReader: () => current,
          resolver: (EpisodeRef ref, {bool refresh = false}) async =>
              <ResolvedServer>[
                ResolvedServer(
                  streams: <ResolvedStream>[
                    stream(
                      '${http.base}/v.mp4',
                      length: body.length,
                      ranges: false,
                    ),
                  ],
                ),
              ],
        );
        addTearDown(service.dispose);
        final Episode ep = episode('wifi-immediate');
        final String id = downloadIdFor(ep.ref);
        service.debugSetNetwork(online: true, wifi: false);
        await service.start(anime: anime(), episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.completed,
          reason: 'mobile download completion',
        );
        // A queued task now waits when the setting is switched on mid-flight.
        final Episode second = episode('wifi-immediate-2');
        final String secondId = downloadIdFor(second.ref);
        current = current.copyWith(wifiOnly: true);
        service.applyPreferences(current);
        await service.start(anime: anime(), episode: second);
        await waitFor(
          () =>
              find(service, secondId)?.status == DownloadStatus.waitingForWifi,
          reason: 'waiting for Wi-Fi after setting',
        );
        current = current.copyWith(wifiOnly: false);
        service.applyPreferences(current);
        await waitFor(
          () => find(service, secondId)?.status == DownloadStatus.completed,
          reason: 'completion after setting off',
        );
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );
  });

  group('smart download queue', () {
    test('a library episode queued by the background check downloads when smart download is on', () async {
      final Uint8List body = makeMp4(256 * 1024, salt: 73);
      final _TestServer http = await server((HttpRequest request) {
        return _serveRange(request, body, ranges: false);
      });
      final Episode ep = episode('smart-ep', number: 4);
      final String id = downloadIdFor(ep.ref);
      SharedPreferences.setMockInitialValues(<String, Object>{
        downloadIntegrityCheckKey: true,
        StorageKeys.downloadSmartQueue: jsonEncode(<Map<String, Object?>>[
          <String, Object?>{
            'episodeId': ep.ref.opaque,
            'title': 'Anime',
            'episodeNumber': 4,
            'coverUrl': '',
            'isMovie': false,
          },
        ]),
      });
      final HttpDownloadService service = buildService(
        preferences: _prefs().copyWith(smartDownload: true),
        resolver: (EpisodeRef ref, {bool refresh = false}) async =>
            <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream(
                    '${http.base}/v.mp4',
                    length: body.length,
                    ranges: false,
                  ),
                ],
              ),
            ],
      );
      addTearDown(service.dispose);
      await service.checkSmartQueue();
      await waitFor(
        () => find(service, id)?.status == DownloadStatus.completed,
        reason: 'smart download completion',
      );
      final DownloadItem done = find(service, id)!;
      expect(done.episodeNumber, 4);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(StorageKeys.downloadSmartQueue), isNull);
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('the queue is discarded when smart download is off', () async {
      final Episode ep = episode('smart-off', number: 5);
      SharedPreferences.setMockInitialValues(<String, Object>{
        downloadIntegrityCheckKey: true,
        StorageKeys.downloadSmartQueue: jsonEncode(<Map<String, Object?>>[
          <String, Object?>{
            'episodeId': ep.ref.opaque,
            'title': 'Anime',
            'episodeNumber': 5,
          },
        ]),
      });
      final HttpDownloadService service = buildService(
        preferences: _prefs(),
        resolver: (EpisodeRef ref, {bool refresh = false}) async =>
            const <ResolvedServer>[],
      );
      addTearDown(service.dispose);
      await service.checkSmartQueue();
      expect(service.items, isEmpty);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(StorageKeys.downloadSmartQueue), isNull);
    });
  });

  group('download resilience fixes', () {
    test(
      '403 on parallel ranges falls back to one connection without a refresh',
      () async {
        final Uint8List body = makeMp4(8 * 1024 * 1024, salt: 81);
        final _TestServer http = await server((HttpRequest request) async {
          final String? range = request.headers.value(HttpHeaders.rangeHeader);
          if (range != null && range != 'bytes=0-0') {
            request.response.statusCode = 403;
            await request.response.close();
            return;
          }
          await _serveRange(
            request,
            body,
            ranges: range != null,
          );
        });
        final List<bool> refreshes = <bool>[];
        final HttpDownloadService service = buildService(
          refreshDelay: (_) => const Duration(milliseconds: 10),
          resolver: (EpisodeRef ref, {bool refresh = false}) async {
            refreshes.add(refresh);
            return <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream('${http.base}/v.mp4', length: body.length),
                ],
              ),
            ];
          },
        );
        addTearDown(service.dispose);
        final Episode ep = episode('range-403-single');
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: anime(), episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.completed,
          timeout: const Duration(seconds: 20),
          reason: 'single connection fallback',
        );
        expect(refreshes, isNot(contains(true)));
        final Uint8List out = await File(
          find(service, id)!.localPath!,
        ).readAsBytes();
        expect(checksum(out), checksum(body));
      },
      timeout: const Timeout(Duration(seconds: 25)),
    );

    test(
      '429 waits and retries instead of failing the download',
      () async {
        final Uint8List body = makeMp4(2 * 1024 * 1024, salt: 83);
        bool limited = true;
        final _TestServer http = await server((HttpRequest request) async {
          if (limited) {
            limited = false;
            request.response.statusCode = 429;
            request.response.headers.set('retry-after', '1');
            await request.response.close();
            return;
          }
          await _serveRange(request, body, ranges: false);
        });
        final HttpDownloadService service = buildService(
          resolver: (EpisodeRef ref, {bool refresh = false}) async =>
              <ResolvedServer>[
                ResolvedServer(
                  streams: <ResolvedStream>[
                    stream(
                      '${http.base}/v.mp4',
                      length: body.length,
                      ranges: false,
                    ),
                  ],
                ),
              ],
        );
        addTearDown(service.dispose);
        final Episode ep = episode('rate-429');
        final String id = downloadIdFor(ep.ref);
        final Stopwatch watch = Stopwatch()..start();
        await service.start(anime: anime(), episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.completed,
          timeout: const Duration(seconds: 15),
          reason: '429 retry completion',
        );
        watch.stop();
        expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(800));
        final Uint8List out = await File(
          find(service, id)!.localPath!,
        ).readAsBytes();
        expect(checksum(out), checksum(body));
      },
      timeout: const Timeout(Duration(seconds: 20)),
    );

    test(
      'a declared resolve error keeps its real network reason and message',
      () async {
        final _DeclaredSource source = _DeclaredSource(
          entries: <VideoStream>[
            const VideoStream(
              url: 'http://127.0.0.1:1/one.mp4',
              quality: '720p',
              format: VideoFormat.mp4,
            ),
          ],
          onExpand: (EpisodeRef ref, VideoStream stream) async =>
              throw const NetworkFailure(),
        );
        final AnimeRepository repository = AnimeRepository(
          sources: <AnimeSource>[source],
        );
        final HttpDownloadService service = HttpDownloadService(
          store: store,
          repository: () => repository,
          preferences: _prefs,
          localize: () => _ar,
          mediaLibrary: const _FakeMediaLibrary(),
          refreshDelay: (_) => const Duration(milliseconds: 10),
        );
        addTearDown(service.dispose);
        const Episode ep = Episode(
          ref: EpisodeRef(
            sourceId: 'catalogue',
            animeKey: 'a',
            key: 'declared-network',
          ),
          number: 1,
        );
        const AnimeSummary declaredAnime = AnimeSummary(
          ref: AnimeRef(sourceId: 'catalogue', key: 'a'),
          title: 'Anime',
          coverUrl: '',
        );
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: declaredAnime, episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.failed,
          timeout: const Duration(seconds: 15),
          reason: 'declared network failure',
        );
        final DownloadItem failed = find(service, id)!;
        expect(failed.failureReason, DownloadFailureReason.offline);
        expect(
          failed.failure,
          DownloadFailureReason.offline.message(arabic: true),
        );
      },
      timeout: const Timeout(Duration(seconds: 20)),
    );

    test(
      'a declared source with no links reports noLinks, not expired',
      () async {
        final _DeclaredSource source = _DeclaredSource(
          entries: <VideoStream>[
            const VideoStream(
              url: 'http://127.0.0.1:1/one.mp4',
              quality: '720p',
              format: VideoFormat.mp4,
            ),
          ],
          onExpand: (EpisodeRef ref, VideoStream stream) async =>
              throw const NoServersFailure(),
        );
        final AnimeRepository repository = AnimeRepository(
          sources: <AnimeSource>[source],
        );
        final HttpDownloadService service = HttpDownloadService(
          store: store,
          repository: () => repository,
          preferences: _prefs,
          localize: () => _ar,
          mediaLibrary: const _FakeMediaLibrary(),
          refreshDelay: (_) => const Duration(milliseconds: 10),
        );
        addTearDown(service.dispose);
        const Episode ep = Episode(
          ref: EpisodeRef(
            sourceId: 'catalogue',
            animeKey: 'a',
            key: 'declared-nolinks',
          ),
          number: 1,
        );
        const AnimeSummary declaredAnime = AnimeSummary(
          ref: AnimeRef(sourceId: 'catalogue', key: 'a'),
          title: 'Anime',
          coverUrl: '',
        );
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: declaredAnime, episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.failed,
          timeout: const Duration(seconds: 15),
          reason: 'declared noLinks failure',
        );
        final DownloadItem failed = find(service, id)!;
        expect(failed.failureReason, DownloadFailureReason.noLinks);
        expect(failed.failure, DownloadFailureReason.noLinks.message(arabic: true));
      },
      timeout: const Timeout(Duration(seconds: 20)),
    );

    test(
      'refresh retries wait with a growing delay',
      () async {
        final List<int> attempts = <int>[];
        final _DeclaredSource source = _DeclaredSource(
          entries: <VideoStream>[
            const VideoStream(
              url: 'http://127.0.0.1:1/one.mp4',
              quality: '720p',
              format: VideoFormat.mp4,
            ),
          ],
          onExpand: (EpisodeRef ref, VideoStream stream) async =>
              throw const NetworkFailure(),
        );
        final AnimeRepository repository = AnimeRepository(
          sources: <AnimeSource>[source],
        );
        final HttpDownloadService service = HttpDownloadService(
          store: store,
          repository: () => repository,
          preferences: _prefs,
          localize: () => _ar,
          mediaLibrary: const _FakeMediaLibrary(),
          refreshDelay: (int attempt) {
            attempts.add(attempt);
            return Duration(milliseconds: 30 * attempt);
          },
        );
        addTearDown(service.dispose);
        const Episode ep = Episode(
          ref: EpisodeRef(
            sourceId: 'catalogue',
            animeKey: 'a',
            key: 'declared-backoff',
          ),
          number: 1,
        );
        const AnimeSummary declaredAnime = AnimeSummary(
          ref: AnimeRef(sourceId: 'catalogue', key: 'a'),
          title: 'Anime',
          coverUrl: '',
        );
        final String id = downloadIdFor(ep.ref);
        final Stopwatch watch = Stopwatch()..start();
        await service.start(anime: declaredAnime, episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.failed,
          timeout: const Duration(seconds: 15),
          reason: 'backoff completion',
        );
        watch.stop();
        expect(attempts, <int>[1, 2]);
        expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(70));
      },
      timeout: const Timeout(Duration(seconds: 20)),
    );

    test(
      'a refreshed link on a new host matches by quality and completes',
      () async {
        final Uint8List body = makeMp4(1024 * 1024, salt: 85);
        final _TestServer expired = await server((HttpRequest request) async {
          request.response.statusCode = 404;
          await request.response.close();
        });
        final _TestServer fresh = await server((HttpRequest request) {
          return _serveRange(request, body);
        });
        final String freshBase = fresh.base.replaceFirst(
          '127.0.0.1',
          'localhost',
        );
        expect(freshBase, isNot(fresh.base));
        final List<bool> refreshes = <bool>[];
        final HttpDownloadService service = buildService(
          refreshDelay: (_) => const Duration(milliseconds: 10),
          resolver: (EpisodeRef ref, {bool refresh = false}) async {
            refreshes.add(refresh);
            return <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  ResolvedStream(
                    url: '${refresh ? freshBase : expired.base}/v.mp4',
                    quality: '720p',
                    format: VideoFormat.mp4,
                    headers: const <String, String>{},
                    length: body.length,
                  ),
                ],
              ),
            ];
          },
        );
        addTearDown(service.dispose);
        final Episode ep = episode('new-host-same-quality');
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: anime(), episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.completed,
          timeout: const Duration(seconds: 20),
          reason: 'new host completion',
        );
        expect(refreshes, contains(true));
        expect(
          checksum(await File(find(service, id)!.localPath!).readAsBytes()),
          checksum(body),
        );
      },
      timeout: const Timeout(Duration(seconds: 25)),
    );

    test(
      'a response with a different ETag refreshes before completing',
      () async {
        final Uint8List oldBody = makeMp4(2 * 1024 * 1024, salt: 87);
        final Uint8List newBody = makeMp4(2 * 1024 * 1024, salt: 89);
        final _TestServer http = await server((HttpRequest request) async {
          request.response.headers.set(HttpHeaders.etagHeader, '"v2"');
          await _serveRange(request, newBody, ranges: false);
        });
        final List<bool> refreshes = <bool>[];
        final HttpDownloadService service = buildService(
          refreshDelay: (_) => const Duration(milliseconds: 10),
          resolver: (EpisodeRef ref, {bool refresh = false}) async {
            refreshes.add(refresh);
            return <ResolvedServer>[
              ResolvedServer(
                streams: <ResolvedStream>[
                  stream(
                    '${http.base}/v.mp4',
                    length: oldBody.length,
                    ranges: false,
                    etag: refresh ? '"v2"' : '"v1"',
                  ),
                ],
              ),
            ];
          },
        );
        addTearDown(service.dispose);
        final Episode ep = episode('etag-response-mismatch');
        final String id = downloadIdFor(ep.ref);
        await service.start(anime: anime(), episode: ep);
        await waitFor(
          () => find(service, id)?.status == DownloadStatus.completed,
          timeout: const Duration(seconds: 20),
          reason: 'ETag refresh completion',
        );
        expect(refreshes, contains(true));
        final DownloadItem done = find(service, id)!;
        expect(done.etag, '"v2"');
        expect(
          checksum(await File(done.localPath!).readAsBytes()),
          checksum(newBody),
        );
      },
      timeout: const Timeout(Duration(seconds: 25)),
    );
  });
}
