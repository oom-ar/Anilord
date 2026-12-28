import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_theme.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/anime_list_card.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/directional_icon.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/features/settings/presentation/widgets/settings_group.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/render_harness.dart';

void main() {
  group('directional icons', () {
    testWidgets('mirror only in right-to-left reading order', (
      WidgetTester tester,
    ) async {
      for (final Locale locale in <Locale>[
        const Locale('ar'),
        const Locale('en'),
      ]) {
        await pumpScreen(
          tester,
          const Scaffold(
            body: AppDirectionalIcon(AppIcons.arrowLeft),
          ),
          config: RenderConfig(locale: locale),
        );
        final Finder transform = find.descendant(
          of: find.byType(AppDirectionalIcon),
          matching: find.byType(Transform),
        );
        expect(
          transform,
          locale.languageCode == 'ar' ? findsOneWidget : findsNothing,
          reason: 'Directional icon in ${locale.languageCode}',
        );
      }
    });

    testWidgets('the shared back button mirrors in Arabic with a tooltip', (
      WidgetTester tester,
    ) async {
      await pumpScreen(
        tester,
        Scaffold(appBar: AppBar(leading: const AppBackButton())),
        config: const RenderConfig(locale: Locale('ar')),
      );
      final Finder dirIcon = find.descendant(
        of: find.byType(AppBackButton),
        matching: find.byType(AppDirectionalIcon),
      );
      expect(dirIcon, findsOneWidget);
      expect(
        find.descendant(of: dirIcon, matching: find.byType(Transform)),
        findsOneWidget,
      );
      expect(find.byType(Tooltip), findsOneWidget);
    });

    testWidgets('a settings chevron points with the reading direction', (
      WidgetTester tester,
    ) async {
      for (final Locale locale in <Locale>[
        const Locale('ar'),
        const Locale('en'),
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
        final Finder chevron = find.descendant(
          of: find.byType(SettingsRow),
          matching: find.byType(AppDirectionalIcon),
        );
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
