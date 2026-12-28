import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/settings/data_saver.dart';
import 'package:anilord/core/theme/app_theme.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/utils/preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A screen shape from the render matrix.
class RenderDevice {
  const RenderDevice(this.name, this.size);

  final String name;
  final Size size;

  static const RenderDevice smallPhone = RenderDevice(
    'small phone',
    Size(320, 568),
  );
  static const RenderDevice phone = RenderDevice('phone', Size(400, 860));
  static const RenderDevice largePhone = RenderDevice(
    'large phone',
    Size(430, 932),
  );
  static const RenderDevice tabletPortrait = RenderDevice(
    'tablet portrait',
    Size(800, 1280),
  );
  static const RenderDevice tabletLandscape = RenderDevice(
    'tablet landscape',
    Size(1280, 800),
  );
  static const RenderDevice phoneLandscape = RenderDevice(
    'phone landscape',
    Size(860, 400),
  );

  static const List<RenderDevice> all = <RenderDevice>[
    smallPhone,
    phone,
    largePhone,
    tabletPortrait,
    tabletLandscape,
    phoneLandscape,
  ];
}

enum RenderTheme { light, dark, black }

/// One configuration of the render matrix: device, text scale, appearance and
/// locale. The direction follows the locale (Arabic is right-to-left).
class RenderConfig {
  const RenderConfig({
    this.device = RenderDevice.phone,
    this.textScale = 1.0,
    this.theme = RenderTheme.light,
    this.locale = const Locale('ar'),
  });

  final RenderDevice device;
  final double textScale;
  final RenderTheme theme;
  final Locale locale;

  bool get rtl => locale.languageCode == 'ar';

  ThemeData get themeData => switch (theme) {
    RenderTheme.light => AppTheme.light,
    RenderTheme.dark => AppTheme.dark,
    RenderTheme.black => AppTheme.black,
  };

  @override
  String toString() =>
      '${device.name}, text ${textScale}x, ${theme.name}, ${locale.languageCode}';
}

/// Pumps [child] under a full configuration of the matrix with fake storage
/// and no network. It does not wait for settling, so screens with a spinner or
/// a skeleton can be rendered too; use [pumpSettle] when a widget has no
/// endless animation.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget child, {
  required RenderConfig config,
  List<Override> overrides = const <Override>[],
}) async {
  tester.view.physicalSize = config.device.size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(const <String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        sharedPreferencesProvider.overrideWithValue(prefs),
        dataSaverActiveProvider.overrideWithValue(false),
        ...overrides,
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: config.themeData,
        locale: config.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(config.textScale)),
          child: child ?? const SizedBox.shrink(),
        ),
        home: child,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Settles animations after [pumpScreen]. Only for widgets with no endless
/// spinner, skeleton or periodic ticker.
Future<void> pumpSettle(WidgetTester tester) async {
  await tester.pumpAndSettle(const Duration(milliseconds: 100));
}

/// Fails when the last frame reported an overflow, a layout assertion or any
/// other Flutter error.
void expectNoOverflow(WidgetTester tester, String context) {
  final Object? error = tester.takeException();
  expect(error, isNull, reason: 'Unexpected frame error in $context: $error');
}

/// Every visible [IconButton] must keep the 48dp touch target.
void expectIconButtonTargets(WidgetTester tester, String context) {
  for (final Element element in find.byType(IconButton).evaluate()) {
    final RenderBox box = element.renderObject! as RenderBox;
    final Size size = box.size;
    expect(
      size.width,
      greaterThanOrEqualTo(AppSizes.touchTarget - 0.01),
      reason: 'IconButton narrower than 48dp in $context',
    );
    expect(
      size.height,
      greaterThanOrEqualTo(AppSizes.touchTarget - 0.01),
      reason: 'IconButton shorter than 48dp in $context',
    );
  }
}

/// Every [IconButton] needs a tooltip or must be wrapped in one, so an
/// icon-only control always has a spoken label.
void expectIconButtonsLabeled(WidgetTester tester, String context) {
  for (final Element element in find.byType(IconButton).evaluate()) {
    final IconButton button = element.widget as IconButton;
    if (button.tooltip != null && button.tooltip!.isNotEmpty) continue;
    final bool wrapped = find
        .ancestor(
          of: find.byElementPredicate((Element e) => e == element),
          matching: find.byType(Tooltip),
        )
        .evaluate()
        .isNotEmpty;
    expect(
      wrapped,
      isTrue,
      reason: 'IconButton without tooltip or Tooltip wrapper in $context',
    );
  }
}

/// WCAG 2.x contrast ratio between two opaque colours.
double contrastRatio(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double high = la > lb ? la : lb;
  final double low = la > lb ? lb : la;
  return (high + 0.05) / (low + 0.05);
}

/// Text needs at least 4.5:1, large text and meaningful icons at least 3:1.
void expectContrast(
  Color foreground,
  Color background, {
  required double minimum,
  required String context,
}) {
  expect(
    contrastRatio(foreground, background),
    greaterThanOrEqualTo(minimum),
    reason: 'Contrast below $minimum in $context',
  );
}
