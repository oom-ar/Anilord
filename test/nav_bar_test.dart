import 'package:anilord/core/theme/app_icons.dart';
import 'package:anilord/core/widgets/floating_nav_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host({
  required List<String> labels,
  required int selected,
  required ValueChanged<int> onSelected,
  TextDirection direction = TextDirection.ltr,
}) {
  return MaterialApp(
    home: Directionality(
      textDirection: direction,
      child: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: 400,
            child: NavBarContent(
              labels: labels,
              selectedIndex: selected,
              onSelected: onSelected,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  const List<String> labels = <String>[
    'الأحدث',
    'استكشاف',
    'مكتبتي',
    'الإعدادات',
  ];

  testWidgets('a tap reports its tab and the fill icon takes over', (
    WidgetTester tester,
  ) async {
    int selected = 0;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) => _host(
          labels: labels,
          selected: selected,
          onSelected: (int index) => setState(() => selected = index),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byIcon(AppIcons.latestFill), findsOneWidget);
    // The Minimal Dock keeps labels in semantics/tooltips only.
    expect(find.text('الأحدث'), findsNothing);
    expect(find.bySemanticsLabel('الأحدث'), findsOneWidget);
    final Iterable<AnimatedScale> scales = tester.widgetList<AnimatedScale>(
      find.byType(AnimatedScale),
    );
    expect(scales.any((AnimatedScale s) => s.scale == 1.08), isTrue);

    await tester.tap(find.byIcon(AppIcons.explore));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));

    expect(selected, 1);
    expect(find.byIcon(AppIcons.exploreFill), findsOneWidget);
    expect(find.text('استكشاف'), findsNothing);
    expect(find.bySemanticsLabel('استكشاف'), findsOneWidget);
  });

  testWidgets('it keeps its shape and fits in a right-to-left layout', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        labels: labels,
        selected: 3,
        onSelected: (_) {},
        direction: TextDirection.rtl,
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    expect(find.text('الإعدادات'), findsNothing);
    expect(find.bySemanticsLabel('الإعدادات'), findsOneWidget);
    expect(find.byIcon(AppIcons.gearSixFill), findsOneWidget);
  });

  testWidgets('«الأحدث» wears the flame and moves over 200-250ms', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(labels: labels, selected: 0, onSelected: (_) {}),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(AppIcons.latest, AppIcons.fire);
    expect(AppIcons.latestFill, AppIcons.fireFill);
    expect(find.byIcon(AppIcons.fireFill), findsOneWidget);
    expect(find.byIcon(AppIcons.fire), findsNothing);
    final Iterable<AnimatedSwitcher> switchers = tester
        .widgetList<AnimatedSwitcher>(find.byType(AnimatedSwitcher));
    expect(switchers, isNotEmpty);
    for (final AnimatedSwitcher switcher in switchers) {
      expect(switcher.duration.inMilliseconds, inInclusiveRange(200, 250));
    }
    // Every tab keeps a touch target of at least 48dp.
    final Size tabSize = tester.getSize(find.byType(InkResponse).first);
    expect(tabSize.width, greaterThanOrEqualTo(48));
    expect(tabSize.height, greaterThanOrEqualTo(48));
  });

  testWidgets('a second tap on the active tab is still reported', (
    WidgetTester tester,
  ) async {
    final List<int> taps = <int>[];
    await tester.pumpWidget(
      _host(
        labels: labels,
        selected: 0,
        onSelected: (int index) => taps.add(index),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byIcon(AppIcons.latestFill));
    await tester.pump();
    expect(taps, <int>[0]);
  });
}
