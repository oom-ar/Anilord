import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_theme.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/anime_list_card.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/features/settings/presentation/widgets/settings_group.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/render_harness.dart';

void main() {
  group('directional icons', () {
    test('directional glyphs ask Flutter to mirror them once', () {
      for (final IconData icon in <IconData>[
        AppIcons.arrowLeft,
        AppIcons.arrowRight,
        AppIcons.caretLeft,
        AppIcons.caretRight,
        AppIcons.back,
        AppIcons.forward,
      ]) {
        expect(icon.matchTextDirection, isTrue);
      }
      // Neutral glyphs must never mirror.
      expect(AppIcons.close.matchTextDirection, isFalse);
      expect(AppIcons.playFill.matchTextDirection, isFalse);
    });

    testWidgets('a directional glyph renders with one mirror in Arabic only', (
      WidgetTester tester,
    ) async {
      for (final Locale locale in const <Locale>[
        Locale('ar'),
        Locale('en'),
      ]) {
        await pumpScreen(
          tester,
          const Scaffold(body: Icon(AppIcons.arrowLeft)),
          config: RenderConfig(locale: locale),
        );
        final Finder transforms = find.descendant(
          of: find.byType(Icon),
          matching: find.byType(Transform),
        );
        // Exactly one flip in Arabic (the glyph's own mirroring). A manual
        // outer flip would add a second Transform and point the arrow the
        // wrong way again.
        expect(
          transforms,
          locale.languageCode == 'ar' ? findsOneWidget : findsNothing,
          reason: 'Arrow mirroring in ${locale.languageCode}',
        );
      }
    });

    testWidgets('the shared back button keeps one mirror and a tooltip', (
      WidgetTester tester,
    ) async {
      await pumpScreen(
        tester,
        Scaffold(appBar: AppBar(leading: const AppBackButton())),
        config: const RenderConfig(locale: Locale('ar')),
      );
      final Finder icon = find.byIcon(AppIcons.back);
      expect(icon, findsOneWidget);
      expect(
        find.descendant(of: icon, matching: find.byType(Transform)),
        findsOneWidget,
      );
      expect(find.byType(Tooltip), findsOneWidget);
    });

    testWidgets('a settings chevron mirrors once in Arabic', (
      WidgetTester tester,
    ) async {
      for (final Locale locale in const <Locale>[
        Locale('ar'),
        Locale('en'),
      ]) {
        await pumpScreen(
          tester,
          Scaffold(
            body: SettingsRow(
              icon: AppIcons.moon,
              title: 'المظهر',
              onTap: () {},
            ),
          ),
          config: RenderConfig(locale: locale),
        );
        final Finder chevron = find.byIcon(AppIcons.caretRight);
        expect(chevron, findsOneWidget);
        expect(
          find.descendant(of: chevron, matching: find.byType(Transform)),
          locale.languageCode == 'ar' ? findsOneWidget : findsNothing,
        );
      }
    });
  });

  group('settings switch rows', () {
    testWidgets('the whole row toggles and the switch keeps a 48dp target', (
      WidgetTester tester,
    ) async {
      bool value = false;
      await pumpScreen(
        tester,
        Scaffold(
          body: SettingsSwitchRow(
            icon: AppIcons.bell,
            title: 'تنبيهات الحلقات الجديدة',
            value: value,
            onChanged: (bool next) => value = next,
          ),
        ),
        config: const RenderConfig(textScale: 2.0),
      );
      expectNoOverflow(tester, 'settings switch row at 2x');

      final Size row = tester.getSize(find.byType(SettingsRow));
      expect(row.height, greaterThanOrEqualTo(AppSizes.listItemHeight));
      final Size toggle = tester.getSize(find.byType(Switch));
      expect(toggle.width, greaterThanOrEqualTo(AppSizes.touchTarget - 0.01));
      expect(toggle.height, greaterThanOrEqualTo(AppSizes.touchTarget - 0.01));

      await tester.tap(find.text('تنبيهات الحلقات الجديدة'));
      await tester.pump();
      expect(value, isTrue);
    });
  });

  group('shared states', () {
    testWidgets('retry and empty actions keep a 48dp touch target', (
      WidgetTester tester,
    ) async {
      await pumpScreen(
        tester,
        Scaffold(
          body: Column(
            children: <Widget>[
              AppErrorState(
                icon: AppIcons.wifiSlash,
                message: 'تعذّر تحميل المحتوى',
                retryLabel: 'إعادة المحاولة',
                onRetry: () {},
              ),
              AppEmptyState(
                icon: AppIcons.books,
                message: 'لا توجد عناصر',
                actionLabel: 'ابدأ',
                onAction: () {},
              ),
            ],
          ),
        ),
        config: const RenderConfig(textScale: 2.0),
      );
      expectNoOverflow(tester, 'shared states at 2x');
      final Finder buttons = find.byType(AppButton);
      expect(buttons, findsNWidgets(2));
      for (final Element element in buttons.evaluate()) {
        final RenderBox box = element.renderObject! as RenderBox;
        expect(box.size.height, greaterThanOrEqualTo(AppSizes.touchTarget));
      }
    });
  });

  group('status colours', () {
    test('use the dark tone on dark and the light tone on light', () {
      final ColorScheme light = AppTheme.light.colorScheme;
      final ColorScheme dark = AppTheme.dark.colorScheme;
      final ColorScheme black = AppTheme.black.colorScheme;

      expect(animeStatusColor(AnimeStatus.ongoing, light),
          AppColors.statusOngoingOnLight);
      expect(animeStatusColor(AnimeStatus.ongoing, dark),
          AppColors.statusOngoingOnDark);
      expect(animeStatusColor(AnimeStatus.ongoing, black),
          AppColors.statusOngoingOnDark);
      expect(animeStatusColor(AnimeStatus.upcoming, dark),
          AppColors.statusUpcomingOnDark);
      expect(animeStatusColor(AnimeStatus.paused, dark),
          AppColors.statusPausedOnDark);
      expect(animeStatusColor(AnimeStatus.paused, light),
          AppColors.statusPausedOnLight);
      // The status pill must never borrow the rating amber or a light-only
      // colour on the dark appearances.
      for (final AnimeStatus status in <AnimeStatus>[
        AnimeStatus.ongoing,
        AnimeStatus.upcoming,
        AnimeStatus.paused,
      ]) {
        expect(
          animeStatusColor(status, dark),
          isNot(animeStatusColor(status, light)),
        );
      }
    });

    test('info text tokens keep AA contrast on their surfaces', () {
      for (final ThemeData theme in <ThemeData>[
        AppTheme.light,
        AppTheme.dark,
        AppTheme.black,
      ]) {
        final ColorScheme scheme = theme.colorScheme;
        expectContrast(
          scheme.onSurface,
          scheme.surface,
          minimum: 7,
          context: 'body text ${theme.brightness}',
        );
        expectContrast(
          scheme.onPrimary,
          scheme.primary,
          minimum: 4.5,
          context: 'onPrimary ${theme.brightness}',
        );
        expectContrast(
          animeStatusColor(AnimeStatus.ongoing, scheme),
          scheme.surface,
          minimum: 4.5,
          context: 'ongoing status ${theme.brightness}',
        );
        expectContrast(
          animeStatusColor(AnimeStatus.upcoming, scheme),
          scheme.surface,
          minimum: 4.5,
          context: 'upcoming status ${theme.brightness}',
        );
        expectContrast(
          animeStatusColor(AnimeStatus.paused, scheme),
          scheme.surface,
          minimum: 4.5,
          context: 'paused status ${theme.brightness}',
        );
      }
    });
  });

  testWidgets('status pill renders every state without overflow', (
    WidgetTester tester,
  ) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: Wrap(
          children: <Widget>[
            for (final AnimeStatus status in AnimeStatus.values)
              AnimeStatusPill(status: status),
          ],
        ),
      ),
      config: const RenderConfig(textScale: 2.0, theme: RenderTheme.dark),
    );
    expectNoOverflow(tester, 'status pills at 2x dark');
  });
}
