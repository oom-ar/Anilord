import 'dart:convert';
import 'dart:typed_data';

import 'package:anilord/core/sources/extractors/video_extractors.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/video_stream.dart';
import 'package:anilord/core/sources/sources/catalogue_source.dart';
import 'package:anilord/core/sources/stream_resolver.dart';
import 'package:anilord/core/sources/support/search_index.dart';
import 'package:anilord/features/player/domain/playback_rules.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.handle);

  final ResponseBody? Function(RequestOptions options) handle;
  final List<String> requested = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requested.add(options.uri.toString());
    return handle(options) ??
        ResponseBody.fromString(
          '',
          404,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        );
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, {int status = 200}) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: <String, List<String>>{
    Headers.contentTypeHeader: <String>[Headers.jsonContentType],
  },
);

Map<String, Object?> _fs(Object? value) {
  if (value == null) return <String, Object?>{'nullValue': null};
  if (value is String) return <String, Object?>{'stringValue': value};
  if (value is bool) return <String, Object?>{'booleanValue': value};
  if (value is int) return <String, Object?>{'integerValue': '$value'};
  if (value is Map) {
    return <String, Object?>{
      'mapValue': <String, Object?>{
        'fields': <String, Object?>{
          for (final MapEntry<Object?, Object?> entry in value.entries)
            entry.key.toString(): _fs(entry.value),
        },
      },
    };
  }
  if (value is List) {
    return <String, Object?>{
      'arrayValue': <String, Object?>{
        'values': <Object?>[for (final Object? item in value) _fs(item)],
      },
    };
  }
  return <String, Object?>{'stringValue': value.toString()};
}

ResponseBody _summary(List<Object?> rows) => _json(<String, Object?>{
  'fields': <String, Object?>{'servers': _fs(rows)},
});

EpisodeRef _ref(String key) => EpisodeRef(
  sourceId: 'catalogue',
  animeKey: 's1',
  key: key,
  animePath: 'anime_list/s1',
);

CatalogueSource _source(_Adapter adapter) {
  final Dio dio = Dio(BaseOptions(baseUrl: 'https://fixture.test'));
  dio.httpClientAdapter = adapter;
  return CatalogueSource(
    SearchIndexClient(dio, FirestoreClient(dio)),
    FirestoreClient(dio),
    VideoExtraction(dio),
  );
}

void main() {
  group('declared quality entries', () {
    test(
      'lists every visible entry with unusual labels and never probes',
      () async {
        final List<Object?> rows = <Object?>[
          <String, Object?>{
            'name': 'a',
            'link': 'https://media.test/link-a',
            'quality': 'FHD',
            'visible': true,
          },
          <String, Object?>{
            'name': 'b',
            'link': 'https://media.test/link-b',
            'quality': 'Full HD',
            'visible': true,
          },
          <String, Object?>{
            'name': 'c',
            'link': 'https://media.test/link-c',
            'quality': 'HD',
          },
          <String, Object?>{
            'name': 'd',
            'link': 'https://media.test/link-d',
            'quality': 'SD',
          },
          <String, Object?>{
            'name': 'e',
            'direct_link': 'https://cdn.test/4k.mp4',
            'quality': '4K',
          },
          <String, Object?>{
            'name': 'f',
            'link': 'https://media.test/link-f',
            'quality': '1440p',
          },
          <String, Object?>{
            'name': 'g',
            'link': 'https://media.test/link-g',
            'quality': '720',
          },
          <String, Object?>{
            'name': 'h',
            'link': 'https://media.test/link-h',
            'quality': 'عالية',
          },
          <String, Object?>{
            'name': 'i',
            'link': 'https://media.test/link-i',
            'quality': 'Mystery Label',
          },
          <String, Object?>{
            'name': 'j',
            'link': 'https://media.test/link-j',
          },
          <String, Object?>{
            'name': 'hidden',
            'link': 'https://media.test/hidden',
            'quality': '1080p',
            'visible': false,
          },
          <String, Object?>{
            'name': 'no-link',
            'quality': '360p',
          },
        ];
        final _Adapter adapter = _Adapter((RequestOptions options) {
          if (options.uri.path.contains('/servers2/all_servers')) {
            return _summary(rows);
          }
          return null;
        });
        final CatalogueSource source = _source(adapter);
        final List<VideoServer> servers = await source.getServers(_ref('ep1'));
        final List<String> labels = <String>[
          for (final VideoServer server in servers)
            server.streams.single.quality,
        ];
        // Every visible entry is present, including the unknown label, the
        // entry without link and the direct link.
        expect(servers.length, 11);
        expect(labels, contains('Mystery Label'));
        expect(labels, contains('auto'));
        expect(labels, contains('360p'));
        expect(labels, contains('4K'));
        expect(labels, isNot(contains('hidden')));
        for (final VideoServer server in servers) {
          expect(server.streams.single.unresolved, isTrue);
          expect(server.complete, isTrue);
        }
        // Ordered from the highest quality to the lowest; unknown labels last.
        final List<int> ranks = <int>[
          for (final String label in labels) VideoStream.rankOf(label),
        ];
        for (int i = 1; i < ranks.length; i++) {
          expect(ranks[i], lessThanOrEqualTo(ranks[i - 1]));
        }
        expect(ranks.last, 0);
        // No media URL was requested: the list comes only from declarations.
        expect(
          adapter.requested.where((String u) => u.contains('media.test')),
          isEmpty,
        );
        expect(
          adapter.requested.where((String u) => u.contains('cdn.test')),
          isEmpty,
        );
      },
    );

    test('normalised labels keep duplicates distinct in one list', () async {
      final _Adapter adapter = _Adapter((RequestOptions options) {
        if (options.uri.path.contains('/servers2/all_servers')) {
          return _summary(<Object?>[
            <String, Object?>{'name': 'a', 'link': 'https://m.test/a', 'quality': 'FHD'},
            <String, Object?>{'name': 'b', 'link': 'https://m.test/b', 'quality': '1080p'},
            <String, Object?>{'name': 'c', 'link': 'https://m.test/c', 'quality': 'HD'},
            <String, Object?>{'name': 'd', 'link': 'https://m.test/d', 'quality': '720p'},
            <String, Object?>{'name': 'e', 'link': 'https://m.test/e', 'quality': 'SD'},
          ]);
        }
        return null;
      });
      final CatalogueSource source = _source(adapter);
      final List<VideoServer> servers = await source.getServers(_ref('dup'));
      final List<String> raw = <String>[
        for (final VideoServer server in servers)
          server.streams.single.quality,
      ];
      expect(
        qualityServerLabels(raw),
        <String>['1080p', '1080p (2)', '720p', '720p (2)', '480p'],
      );
    });

    test('a partial read is flagged incomplete', () async {
      final _Adapter adapter = _Adapter((RequestOptions options) {
        if (options.uri.path.contains('/servers2/all_servers')) {
          return _summary(<Object?>[
            <String, Object?>{'name': 'a', 'link': 'https://m.test/a', 'quality': '720p'},
            'broken row',
          ]);
        }
        return null;
      });
      final CatalogueSource source = _source(adapter);
      final List<VideoServer> servers = await source.getServers(_ref('part'));
      expect(servers.length, 1);
      expect(servers.single.complete, isFalse);
    });
  });

  group('declared resolver caching and lazy resolution', () {
    VideoServer declared(String label, String url, {bool complete = true}) =>
        VideoServer(
          complete: complete,
          streams: <VideoStream>[
            VideoStream(
              url: url,
              quality: label,
              format: VideoFormat.mp4,
              unresolved: true,
            ),
          ],
        );

    test('the full declared list is returned immediately and not probed', () async {
      int loads = 0;
      final StreamResolver resolver = StreamResolver(
        load: (EpisodeRef ref) async {
          loads++;
          return <VideoServer>[
            declared('1080p', 'https://m.test/1080'),
            declared('720p', 'https://m.test/720'),
            declared('weird', 'https://m.test/weird'),
          ];
        },
        versionOf: (EpisodeRef ref) => 2,
        expand: (EpisodeRef ref, VideoStream stream) async {
          // A slow or failing expansion must not touch the declared list.
          throw StateError('expand must not run before selection');
        },
      );
      final List<ResolvedServer> first = await resolver.resolve(_ref('e1'));
      expect(first.length, 3);
      expect(
        first.map((ResolvedServer s) => s.streams.single.quality).toList(),
        <String>['1080p', '720p', 'weird'],
      );
      expect(first.every((ResolvedServer s) => s.streams.single.unresolved), isTrue);
      // Cached: no second load for the same key.
      final List<ResolvedServer> second = await resolver.resolve(_ref('e1'));
      expect(second.length, 3);
      expect(loads, 1);
      // Resolving one declared entry fails cleanly and keeps the list intact.
      final List<ResolvedStream> resolved = await resolver.resolveStream(
        _ref('e1'),
        first.first.streams.single.toVideoStream(),
      );
      expect(resolved, isEmpty);
      expect((await resolver.resolve(_ref('e1'))).length, 3);
    });

    test('an incomplete list uses the short TTL, retries quietly, and is replaced', () async {
      int loads = 0;
      final List<bool> doneFlags = <bool>[];
      final StreamResolver resolver = StreamResolver(
        load: (EpisodeRef ref) async {
          loads++;
          if (loads == 1) {
            return <VideoServer>[
              declared('1080p', 'https://m.test/1080', complete: false),
            ];
          }
          return <VideoServer>[
            declared('1080p', 'https://m.test/1080'),
            declared('720p', 'https://m.test/720'),
            declared('480p', 'https://m.test/480'),
          ];
        },
        versionOf: (EpisodeRef ref) => 1,
      );
      final List<ResolvedServer> first = await resolver.resolve(
        _ref('e2'),
        onUpdate: (List<ResolvedServer> partial, bool done) {
          doneFlags.add(done);
        },
      );
      expect(first.length, 1);
      expect(doneFlags.first, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      final List<ResolvedServer> updated = await resolver.resolve(_ref('e2'));
      expect(updated.length, 3);
      expect(loads, 2);
    });

    test('an adapter version bump drops the cached list', () async {
      int version = 1;
      final Map<int, List<VideoServer>> byVersion = <int, List<VideoServer>>{
        1: <VideoServer>[declared('720p', 'https://m.test/old')],
        2: <VideoServer>[
          declared('1080p', 'https://m.test/new'),
          declared('720p', 'https://m.test/new2'),
          declared('480p', 'https://m.test/new3'),
        ],
      };
      int loads = 0;
      final StreamResolver resolver = StreamResolver(
        load: (EpisodeRef ref) async {
          loads++;
          return byVersion[version]!;
        },
        versionOf: (EpisodeRef ref) => version,
      );
      expect((await resolver.resolve(_ref('e3'))).length, 1);
      version = 2;
      final List<ResolvedServer> fresh = await resolver.resolve(_ref('e3'));
      expect(fresh.length, 3);
      expect(loads, 2);
    });
  });
}
