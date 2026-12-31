import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/widgets/app_error_fallback.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Fails its first build, then paints real content. The retry must rebuild
/// only this part and replace the fallback with the recovered widget.
class _Flaky extends StatefulWidget {
  const _Flaky();

  @override
  State<_Flaky> createState() => _FlakyState();
}

class _FlakyState extends State<_Flaky> {
  int attempts = 0;

  @override
  Widget build(BuildContext context) {
    if (attempts == 0) {
      attempts++;
      throw StateError('build failed once');
    }
    return const Text('recovered');
  }
}

void main() {
  testWidgets('fallback shows the message and retry rebuilds the failed part', (
    WidgetTester tester,
  ) async {
    final ErrorWidgetBuilder previousBuilder = ErrorWidget.builder;
    final void Function(FlutterErrorDetails)? previousOnError =
        FlutterError.onError;
    try {
      ErrorWidget.builder = (FlutterErrorDetails details) =>
          const AppErrorFallback();
      FlutterError.onError = (FlutterErrorDetails details) {};

      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Scaffold(body: _Flaky()),
        ),
      );

      expect(find.text('حدث خطأ غير متوقع'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
      expect(find.text('recovered'), findsNothing);

      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pump();

      expect(find.text('recovered'), findsOneWidget);
      expect(find.byType(AppErrorFallback), findsNothing);
    } finally {
      ErrorWidget.builder = previousBuilder;
      FlutterError.onError = previousOnError;
    }
  });
}
