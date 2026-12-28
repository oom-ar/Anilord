import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/sources/models/anime_ref.dart';
import 'package:anilord/core/sources/models/enums.dart';
import 'package:anilord/core/sources/models/latest_episode.dart';
import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/anime_list_card.dart';
import 'package:anilord/core/widgets/app_button.dart';
import 'package:anilord/core/widgets/feedback_states.dart';
import 'package:anilord/core/widgets/route_error_screen.dart';
import 'package:anilord/features/auth/presentation/widgets/auth_buttons.dart';
import 'package:anilord/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:anilord/features/settings/presentation/legal_screens.dart';
import 'package:anilord/features/settings/presentation/widgets/settings_group.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/render_harness.dart';

const String _longArabicTitle =
    'مغامرات الفتى الشجاع في عالم الأرقام السرية والمدن المعلقة الجزء الثاني';
const String _longEnglishTitle =
    'The Very Long Adventure of the Mixed ReZero Title 1000: Part Two';

LatestEpisode _episode(String title) {
  return LatestEpisode(
    animeRef: const AnimeRef(sourceId: 'test', key: 'one-piece'),
    animeTitle: title,
    episodeRef: const EpisodeRef(
      sourceId: 'test',
      animeKey: 'one-piece',
      key: 'ep-1',
    ),
    episodeNumber: 1234,
    coverUrl: '',
    releasedAt: DateTime(2026, 12, 28),
  );
}

/// A representative column of shared components under the render matrix:
/// states, buttons, a switch row, a value row, a list card and status pills.
class _MatrixColumn extends StatelessWidget {
  const _MatrixColumn({
    required this.locale,
    required this.controller,
  });

  final Locale locale;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final bool arabic = locale.languageCode == 'ar';
    final String title = arabic ? _longArabicTitle : _longEnglishTitle;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppEmptyState(
                icon: AppIcons.books,
                message: title,
                actionLabel: arabic ? 'إعادة المحاولة' : 'Try again',
                onAction: () {},
              ),
              AppErrorState(
                icon: AppIcons.wifiSlash,
                message: arabic ? 'تعذّر تحميل المحتوى' : 'Could not load',
                retryLabel: arabic ? 'إعادة المحاولة' : 'Try again',
                onRetry: () {},
              ),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final AnimeStatus status in AnimeStatus.values)
                    if (status != AnimeStatus.unknown)
                      AnimeStatusPill(status: status),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const SettingsSection(
                title: 'إعدادات',
                children: <Widget>[
                  SettingsRow(
                    icon: AppIcons.moon,
                    title: 'المظهر',
                    value: 'داكن',
                    onTap: _noop,
                  ),
                  SettingsSwitchRow(
                    icon: AppIcons.bell,
                    title: 'تنبيهات الحلقات الجديدة',
                    subtitle: 'short helper line',
                    value: true,
                    onChanged: _noopBool,
                  ),
                ],
              ),
              AnimeListCard.episode(
                episode: _episode(title),
                onTap: () {},
                onLongPress: () {},
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  AppIconButton(
                    icon: AppIcons.search,
                    tooltip: 'بحث',
                    onPressed: () {},
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  const AppBackButton(),
                  const SizedBox(width: AppSpacing.xs),
                  AppButton(
                    label: arabic ? 'حفظ' : 'Save',
                    onPressed: () {},
                  ),
                ],
              ),
              AuthTextField(
                controller: controller,
                label: arabic ? 'كلمة المرور' : 'Password',
                icon: AppIcons.lockSimple,
                obscureText: true,
                visibilityLabel: arabic ? 'إظهار' : 'Show',
                onToggleVisibility: () {},
              ),
              AuthPrimaryButton(label: title, onPressed: () {}),
              AuthGoogleButton(
                label: arabic ? 'المتابعة باستخدام Google' : 'Continue with Google',
                onPressed: () {},
              ),
              AuthFooterPrompt(
                prompt: arabic ? 'ليس لديك حساب؟ ' : 'No account? ',
                action: arabic ? 'إنشاء حساب' : 'Create account',
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _noop() {}
void _noopBool(bool _) {}

void main() {
  const List<RenderDevice> columnDevices = <RenderDevice>[
    RenderDevice.smallPhone,
    RenderDevice.tabletLandscape,
  ];

  for (final RenderDevice device in columnDevices) {
    for (final double scale in const <double>[1.0, 1.3, 2.0]) {
      for (final RenderTheme theme in RenderTheme.values) {
        for (final Locale locale in const <Locale>[
          Locale('ar'),
          Locale('en'),
        ]) {
          final RenderConfig config = RenderConfig(
            device: device,
            textScale: scale,
            theme: theme,
            locale: locale,
          );

          testWidgets('shared components hold together: $config', (
            WidgetTester tester,
          ) async {
            final TextEditingController controller = TextEditingController();
            addTearDown(controller.dispose);
            await pumpScreen(
              tester,
              _MatrixColumn(locale: locale, controller: controller),
              config: config,
            );
            expectNoOverflow(tester, 'shared components: $config');
            expectIconButtonTargets(tester, 'shared components: $config');
            expectIconButtonsLabeled(tester, 'shared components: $config');
          });
        }
      }
    }
  }

  testWidgets('legal page keeps a readable column on a tablet and mirrors back', (
    WidgetTester tester,
  ) async {
    const RenderConfig config = RenderConfig(
      device: RenderDevice.tabletLandscape,
      theme: RenderTheme.dark,
      locale: Locale('ar'),
    );
    await pumpScreen(tester, const PrivacyScreen(), config: config);
    expectNoOverflow(tester, 'privacy page on tablet');
    expectIconButtonTargets(tester, 'privacy page on tablet');
    expectIconButtonsLabeled(tester, 'privacy page on tablet');

    final Size listSize = tester.getSize(find.byType(ListView).first);
    expect(listSize.width, lessThanOrEqualTo(AppSizes.maxContentWidth + 0.01));

    // The app bar uses the shared Phosphor back button, which mirrors once
    // in Arabic through its own text direction.
    final Finder leading = find.descendant(
      of: find.byType(AppBar),
      matching: find.byType(AppBackButton),
    );
    expect(leading, findsOneWidget);
    final Finder backIcon = find.descendant(
      of: leading,
      matching: find.byIcon(AppIcons.back),
    );
    expect(backIcon, findsOneWidget);
    expect(
      find.descendant(of: backIcon, matching: find.byType(Transform)),
      findsOneWidget,
    );
  });

  testWidgets('route error page renders in Arabic and English', (
    WidgetTester tester,
  ) async {
    for (final Locale locale in const <Locale>[
      Locale('ar'),
      Locale('en'),
    ]) {
      await pumpScreen(
        tester,
        const RouteErrorScreen(location: '/missing'),
        config: RenderConfig(
          device: RenderDevice.smallPhone,
          textScale: 2.0,
          theme: RenderTheme.black,
          locale: locale,
        ),
      );
      expectNoOverflow(tester, 'route error ${locale.languageCode}');
      expectIconButtonTargets(tester, 'route error ${locale.languageCode}');
      expectIconButtonsLabeled(tester, 'route error ${locale.languageCode}');
    }
  });

  test('localizations generate for both languages', () {
    expect(AppLocalizations.supportedLocales, isNotEmpty);
    expect(
      AppLocalizations.supportedLocales.map((Locale l) => l.languageCode),
      containsAll(<String>['ar', 'en']),
    );
  });
}
