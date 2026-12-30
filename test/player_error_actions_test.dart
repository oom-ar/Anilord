import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/features/player/presentation/widgets/player_error_actions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Center(child: child)),
      ),
    );
    await tester.pump();
  }

  testWidgets('error actions show servers and episodes and call back', (
    WidgetTester tester,
  ) async {
    int servers = 0;
    int episodes = 0;
    await pump(
      tester,
      PlayerErrorActions(
        onServers: () => servers++,
        onEpisodes: () => episodes++,
      ),
    );
    expect(find.text('السيرفرات'), findsOneWidget);
    expect(find.text('الحلقات'), findsOneWidget);
    await tester.tap(find.text('السيرفرات'));
    await tester.tap(find.text('الحلقات'));
    expect(servers, 1);
    expect(episodes, 1);
  });

  testWidgets('compact error top bar actions use tooltips and call back', (
    WidgetTester tester,
  ) async {
    int servers = 0;
    int episodes = 0;
    await pump(
      tester,
      PlayerErrorActions(
        compact: true,
        onServers: () => servers++,
        onEpisodes: () => episodes++,
      ),
    );
    await tester.tap(find.byTooltip('السيرفرات'));
    await tester.tap(find.byTooltip('الحلقات'));
    expect(servers, 1);
    expect(episodes, 1);
  });
}
