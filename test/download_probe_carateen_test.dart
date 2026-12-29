import 'dart:typed_data';

import 'package:anilord/core/sources/anime_repository.dart';
import 'package:anilord/core/sources/anime_source.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/episode.dart';
import 'package:anilord/core/sources/stream_resolver.dart';
import 'package:anilord/features/downloads/data/download_probe.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _ProbeRepo extends AnimeRepository {
  _ProbeRepo(this._servers) : super(sources: const <AnimeSource>[]);

  final List<ResolvedServer> _servers;

  @override
  bool isQualityAsServer(String sourceId) => false;

  @override
  Future<List<ResolvedServer>> resolvedServers(
    EpisodeRef ref, {
    bool refresh = false,
    bool verifyDeclared = false,
    ResolvedServersUpdate? onUpdate,
    Duration? probeTimeout,
  }) async => _servers;
}

class _MediaAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final String path = options.uri.path;
    if (path.endsWith('.m3u8')) {
      return ResponseBody.fromString(
        '#EXTM3U\n#EXT-X-TARGETDURATION:10\n'
        '#EXTINF:10.0,\nseg1.ts\n#EXTINF:10.0,\nseg2.ts\n'
        '#EXTINF:10.0,\nseg3.ts\n#EXTINF:10.0,\nseg4.ts\n'
        '#EXTINF:10.0,\nseg5.ts\n#EXTINF:10.0,\nseg6.ts\n'
        '#EXT-X-ENDLIST\n',
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>['application/vnd.apple.mpegurl'],
        },
      );
    }
    if (path == '/plain.mp4') {
      return ResponseBody.fromString(
        '',
        206,
        headers: <String, List<String>>{
          'content-range': <String>['bytes 0-0/123456'],
          Headers.contentTypeHeader: <String>['video/mp4'],
        },
      );
    }
    return ResponseBody.fromBytes(Uint8List(65536), 200);
  }

  @override
  void close({bool force = false}) {}
}

EpisodeRef _ref() => const EpisodeRef(
  sourceId: 'cartoon-sp',
  animeKey: 'csp:8',
  key: 'e1',
);

Episode _episode() => Episode(ref: _ref(), number: 1);

void main() {
  test('HLS variants get ~ size from bandwidth and duration', () async {
    final Dio dio = Dio();
    dio.httpClientAdapter = _MediaAdapter();
    final _ProbeRepo repo = _ProbeRepo(const <ResolvedServer>[
      ResolvedServer(
        streams: <ResolvedStream>[
          ResolvedStream(
            url: 'https://media.test/720p/playlist.m3u8',
            quality: '720p',
            format: VideoFormat.hls,
            headers: <String, String>{'Referer': 'https://carateen.tv/'},
            bandwidthBps: 2800000,
          ),
          ResolvedStream(
            url: 'https://media.test/auto/playlist.m3u8',
            quality: 'auto',
            format: VideoFormat.hls,
            headers: <String, String>{'Referer': 'https://carateen.tv/'},
            bandwidthBps: 1400000,
          ),
        ],
      ),
    ]);
    final DownloadProbe probe = DownloadProbe(repository: repo, dio: dio);
    final DownloadEstimate estimate = await probe.estimate(_episode());
    expect(estimate.qualities, hasLength(2));
    final ProbedQuality p720 = estimate.qualities.firstWhere(
      (ProbedQuality q) => q.label == '720p',
    );
    expect(p720.height, 720);
    expect(p720.approximate, isTrue);
    expect(p720.bytes, (2800000 / 8 * 60).round());
    final ProbedQuality auto = estimate.qualities.firstWhere(
      (ProbedQuality q) => q.label == 'auto',
    );
    expect(auto.height, 0);
    expect(auto.bytes, (1400000 / 8 * 60).round());
    expect(estimate.duration, const Duration(seconds: 60));
  });

  test('plain file size falls back to Content-Range when length is missing',
      () async {
    final Dio dio = Dio();
    dio.httpClientAdapter = _MediaAdapter();
    final _ProbeRepo repo = _ProbeRepo(const <ResolvedServer>[
      ResolvedServer(
        streams: <ResolvedStream>[
          ResolvedStream(
            url: 'https://media.test/plain.mp4',
            quality: '480p',
            format: VideoFormat.mp4,
            headers: <String, String>{'Referer': 'https://carateen.tv/'},
          ),
        ],
      ),
    ]);
    final DownloadProbe probe = DownloadProbe(repository: repo, dio: dio);
    final DownloadEstimate estimate = await probe.estimate(_episode());
    expect(estimate.qualities.single.label, '480p');
    expect(estimate.qualities.single.bytes, 123456);
    expect(estimate.qualities.single.approximate, isFalse);
  });
}
