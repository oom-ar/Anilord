import 'dart:convert';
import 'dart:typed_data';

import 'package:anilord/core/widgets/app_avatar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final String data =
      'data:image/png;base64,${base64Encode(Uint8List.fromList(<int>[1, 2, 3, 4]))}';

  test('one provider instance is reused per content hash and decode width', () async {
    final AvatarImageCache cache = AvatarImageCache();
    final ImageProvider<Object> first = await cache.resolve(data, 88);
    expect(identical(cache.lookup(data, 88), first), isTrue);
    final ImageProvider<Object> second = await cache.resolve(data, 88);
    expect(identical(first, second), isTrue);
    // A different width is a different decode entry.
    expect(identical(cache.lookup(data, 120), first), isFalse);
  });

  testWidgets('two avatars with a cached image share the same provider and size',
      (WidgetTester tester) async {
    final AvatarImageCache cache = AvatarImageCache();
    final int width = (88 * tester.view.devicePixelRatio).round();
    final ImageProvider<Object> resolved = await tester.runAsync(
      () => cache.resolve(data, width),
    ) as ImageProvider<Object>;
    await tester.pumpWidget(
      MaterialApp(
        home: Row(
          children: <Widget>[
            AppAvatar(avatarUrl: data, size: 88, cache: cache),
            AppAvatar(avatarUrl: data, size: 88, cache: cache),
          ],
        ),
      ),
    );
    final List<Image> images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(images.length, 2);
    expect(identical(images[0].image, resolved), isTrue);
    expect(identical(images[1].image, resolved), isTrue);
    // Both reserve the same square before and after any decode.
    final List<Size> sizes = tester
        .widgetList<Container>(find.byType(Container))
        .map((Container c) => c.constraints!.biggest)
        .toList();
    expect(sizes.every((Size s) => s == const Size(88, 88)), isTrue);
    // No placeholder fallback when the provider is already cached.
    expect(find.byType(Image), findsNWidgets(2));
  });
}
