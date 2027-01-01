import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/theme/app_theme.dart';
import 'package:anilord/features/game/domain/game_catalog.dart';
import 'package:anilord/features/game/domain/game_engine.dart';
import 'package:anilord/features/game/presentation/task_completion_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

TaskProgress _task(DateTime now) {
  final TaskDef task = kTasksById['dailyepisodes'] ?? kTasks.first;
  return TaskProgress(
    task: task,
    value: task.target,
    claimed: false,
    now: now,
  );
}

Widget _app(Widget child, {double textScale = 1.0}) {
  return MaterialApp(
    theme: AppTheme.light,
    locale: const Locale('ar'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    builder: (BuildContext context, Widget? inner) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: inner ?? const SizedBox.shrink(),
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('small screen with large text does not overflow and claims in place', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final DateTime now = DateTime.utc(2026, 12, 31, 12);
    int claims = 0;
    await tester.pumpWidget(
      _app(
        TaskCompletionDialog(
          ar: true,
          tasks: <TaskProgress>[_task(now)],
          badges: <GameBadgeDef>[kGameBadges.first],
          onClaimTask: (TaskProgress p) async {
            claims++;
            return true;
          },
          onClaimBadge: (GameBadgeDef b) async => true,
        ),
        textScale: 1.5,
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);

    final Finder claim = find.text('استلام').first;
    await tester.tap(claim);
    await tester.pump();
    expect(claims, 1);
    expect(find.text('تم'), findsOneWidget);
    // The badge row still offers its own claim button.
    expect(tester.takeException(), isNull);
  });
}
