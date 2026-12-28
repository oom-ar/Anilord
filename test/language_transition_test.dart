import 'package:anilord/core/l10n/language_transition.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Probe extends StatefulWidget {
  const _Probe({required this.locale});
  final Locale locale;
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  int taps = 0;
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: widget.locale.languageCode == 'ar'
        ? TextDirection.rtl
        : TextDirection.ltr,
    child: Column(
      children: <Widget>[
        Text('lang:${widget.locale.languageCode}'),
        TextButton(
          onPressed: () => setState(() => taps++),
          child: Text('taps:$taps'),
        ),
      ],
    ),
  );
}

void main() {
  testWidgets('language switch fades out, applies locale in place and fades in',
      (WidgetTester tester) async {
    final LanguageTransitionController controller = LanguageTransitionController();
    Locale locale = const Locale('ar');
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            rebuild = setState;
            return LanguageTransitionHost(
              controller: controller,
              child: _Probe(locale: locale),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('taps:0'));
    await tester.pump();
    expect(find.text('taps:1'), findsOneWidget);

    final Future<void> first = controller.run(() async {
      rebuild(() => locale = const Locale('en'));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('lang:en'), findsOneWidget);
    FadeTransition fade = tester.widget(
      find
          .descendant(
            of: find.byType(LanguageTransitionHost),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, closeTo(0, 0.05));
    // The zero-delay handoff starts the fade-in on the next frame.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 1));
    await first;
    fade = tester.widget(
      find
          .descendant(
            of: find.byType(LanguageTransitionHost),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, closeTo(1, 0.01));
    // The state survived and no overlay route was added.
    expect(find.text('taps:1'), findsOneWidget);
    expect(find.byType(Overlay), findsOneWidget);
  });

  testWidgets('rapid second language switch completes without hanging',
      (WidgetTester tester) async {
    final LanguageTransitionController controller = LanguageTransitionController();
    Locale locale = const Locale('ar');
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            rebuild = setState;
            return LanguageTransitionHost(
              controller: controller,
              child: _Probe(locale: locale),
            );
          },
        ),
      ),
    );
    final Future<void> first = controller.run(() async {
      rebuild(() => locale = const Locale('en'));
    });
    await tester.pump(const Duration(milliseconds: 60));
    final Future<void> second = controller.run(() async {
      rebuild(() => locale = const Locale('ar'));
    });
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await first;
    await second;
    final FadeTransition fade = tester.widget(
      find
          .descendant(
            of: find.byType(LanguageTransitionHost),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, closeTo(1, 0.01));
    expect(find.text('lang:ar'), findsOneWidget);
  });
}
