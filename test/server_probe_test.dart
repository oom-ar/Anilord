import 'dart:typed_data';

import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/video_stream.dart';
import 'package:anilord/core/sources/stream_resolver.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _ProbeAdapter implements HttpClientAdapter {
  _ProbeAdapter(this.routes);

  final Map<String, ResponseBody Function(RequestOptions)> routes;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final ResponseBody Function(RequestOptions)? route = routes[options.uri.path];
    if (route == null) return ResponseBody.fromString('', 404);
    return route(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _media(int status) => ResponseBody.fromString(
  '',
  status,
  headers: <String, List<String>>{
    Headers.contentTypeHeader: <String>['video/mp4'],
    Headers.contentLengthHeader: <String>['1000'],
    'accept-ranges': <String>['bytes'],
  },
);

ResponseBody _text(int status, String type, String body) =>
    ResponseBody.fromString(
      body,
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[type],
      },
    );

VideoServer _server(String path, VideoFormat format) => VideoServer(
  streams: <VideoStream>[
    VideoStream(
      url: 'https://media.test$path',
      quality: '720p',
      format: format,
    ),
  ],
);

const EpisodeRef _episode = EpisodeRef(sourceId: 's', animeKey: 'a', key: 'p1');

void main() {
  test('a server that rejects HEAD is still accepted through a ranged GET', () async {
    final _ProbeAdapter adapter = _ProbeAdapter(<String, ResponseBody Function(RequestOptions)>{
      '/no-head.mp4': (RequestOptions options) {
        if (options.method == 'HEAD') return ResponseBody.fromString('', 405);
        final String? range = options.headers['Range'] as String?;
        if (range == 'bytes=0-1') return _media(206);
        return ResponseBody.fromString('', 400);
      },
    });
    final Dio dio = Dio(BaseOptions(baseUrl: 'https://media.test'));
    dio.httpClientAdapter = adapter;
    final StreamResolver resolver = StreamResolver(
      load: (EpisodeRef ref) async => <VideoServer>[
        _server('/no-head.mp4', VideoFormat.mp4),
      ],
      dio: dio,
    );

    final List<ResolvedServer> servers = await resolver.resolve(_episode);
    expect(servers, hasLength(1));
    expect(servers.single.streams.single.supportsRanges, isTrue);
  });

  test('an HTML error page is never offered as a working server', () async {
    final _ProbeAdapter adapter = _ProbeAdapter(<String, ResponseBody Function(RequestOptions)>{
      '/error.mp4': (RequestOptions options) =>
          _text(200, 'text/html; charset=utf-8', '<html><body>Error</body></html>'),
    });
    final Dio dio = Dio(BaseOptions(baseUrl: 'https://media.test'));
    dio.httpClientAdapter = adapter;
    final StreamResolver resolver = StreamResolver(
      load: (EpisodeRef ref) async => <VideoServer>[
        _server('/error.mp4', VideoFormat.mp4),
      ],
      dio: dio,
    );

    expect(await resolver.resolve(_episode), isEmpty);
  });

  test('HLS is accepted only when the body is a real playlist', () async {
    final _ProbeAdapter adapter = _ProbeAdapter(<String, ResponseBody Function(RequestOptions)>{
      '/good.m3u8': (RequestOptions options) => _text(
        200,
        'application/vnd.apple.mpegurl',
        '#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:6\n',
      ),
      '/fake.m3u8': (RequestOptions options) =>
          _text(200, 'text/html', '<html><body>not a playlist</body></html>'),
    });
    final Dio dio = Dio(BaseOptions(baseUrl: 'https://media.test'));
    dio.httpClientAdapter = adapter;
    final StreamResolver resolver = StreamResolver(
      load: (EpisodeRef ref) async => <VideoServer>[
        _server('/good.m3u8', VideoFormat.hls),
        _server('/fake.m3u8', VideoFormat.hls),
      ],
      dio: dio,
    );

    final List<ResolvedServer> servers = await resolver.resolve(_episode);
    expect(servers, hasLength(1));
    expect(servers.single.streams.single.url, 'https://media.test/good.m3u8');
    expect(servers.single.streams.single.isHls, isTrue);
    expect(servers.single.streams.single.headers['User-Agent'], isNotEmpty);
  });
}
