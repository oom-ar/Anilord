import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_surfaces.dart';
import 'package:anilord/core/theme/app_theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('surface tokens exist for light, dark and black', () {
    for (final ThemeData theme in <ThemeData>[
      AppTheme.light,
      AppTheme.dark,
      AppTheme.black,
    ]) {
      final AppSurfaces? surfaces = theme.extension<AppSurfaces>();
      expect(surfaces, isNotNull);
      expect(theme.colorScheme.surfaceTint, AppColors.transparent);
      expect(theme.dividerTheme.color, surfaces!.divider);
      expect(theme.dividerTheme.thickness, surfaces.dividerThickness);
      // The hero fade ends on the exact page background at alpha 1.
      final LinearGradient fade = surfaces.heroBottomFade;
      expect(fade.colors.last, surfaces.background);
      expect(fade.colors.first.a, 0);
      expect(fade.colors.first.r, surfaces.background.r);
      expect(fade.colors.first.g, surfaces.background.g);
      expect(fade.colors.first.b, surfaces.background.b);
      // Card surface comes from the token, not an automatic tint.
      expect(theme.cardTheme.color, theme.colorScheme.surfaceContainerLow);
      expect(theme.cardTheme.surfaceTintColor, AppColors.transparent);
    }
  });

  test('surface tokens interpolate at the midpoint', () {
    final AppSurfaces light = AppTheme.light.extension<AppSurfaces>()!;
    final AppSurfaces dark = AppTheme.dark.extension<AppSurfaces>()!;
    final AppSurfaces mid = light.lerp(dark, 0.5);
    expect(mid.background, Color.lerp(light.background, dark.background, 0.5));
    expect(mid.divider, Color.lerp(light.divider, dark.divider, 0.5));
    expect(mid.elevated, Color.lerp(light.elevated, dark.elevated, 0.5));
  });

  testWidgets('hero edge pixel rows match the page background in all themes',
      (WidgetTester tester) async {
    for (final ThemeData theme in <ThemeData>[
      AppTheme.light,
      AppTheme.dark,
      AppTheme.black,
    ]) {
      final AppSurfaces surfaces = theme.extension<AppSurfaces>()!;
      final GlobalKey boundary = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MaterialApp(
            theme: theme,
            home: RepaintBoundary(
              key: boundary,
              child: ColoredBox(
                color: surfaces.background,
                child: Column(
                  children: <Widget>[
                    Container(height: 100, color: surfaces.background),
                    Container(
                      height: 120,
                      decoration: BoxDecoration(
                        gradient: surfaces.heroBottomFade,
                      ),
                    ),
                    Container(height: 100, color: surfaces.background),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final RenderRepaintBoundary render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final ui.Image? maybeImage = await tester.runAsync(() => render.toImage());
      final ui.Image image = maybeImage!;
      final ByteData? raw = await tester.runAsync<ByteData?>(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      final ByteData data = raw!;
      Color pixel(int x, int y) {
        final int offset = (y * image.width + x) * 4;
        return Color.fromARGB(
          data.getUint8(offset + 3),
          data.getUint8(offset),
          data.getUint8(offset + 1),
          data.getUint8(offset + 2),
        );
      }
      final Color above = pixel(10, 98);
      final Color firstInside = pixel(10, 101);
      final Color lastInside = pixel(10, 218);
      final Color below = pixel(10, 222);
      expect(firstInside.r, closeTo(above.r, 0.02));
      expect(firstInside.b, closeTo(above.b, 0.02));
      expect(lastInside.r, closeTo(below.r, 0.02));
      expect(lastInside.b, closeTo(below.b, 0.02));
      image.dispose();
    }
  });
}
