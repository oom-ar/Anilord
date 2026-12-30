import 'package:anilord/core/l10n/generated/app_localizations.dart';
import 'package:anilord/core/navigation/focus_policy.dart';
import 'package:anilord/core/theme/app_colors.dart';
import 'package:anilord/core/theme/app_theme.dart';
import 'package:anilord/core/theme/app_tokens.dart';
import 'package:anilord/core/widgets/app_toast.dart';
import 'package:anilord/core/widgets/toast_messages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Clock {
  DateTime now = DateTime(2026, 1, 1);

  void install() => AppToast.debugSetClock(() => now);

  Future<void> advance(WidgetTester tester, Duration duration) async {
    now = now.add(duration);
    await tester.pump(duration);
  }
}

class _PopRoute extends PopupRoute<void> {
  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => true;
  @override
  String? get barrierLabel => 'popup';
  @override
  Duration get transitionDuration => const Duration(milliseconds: 10);
  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Center(
    child: Material(
      child: SizedBox(
        width: 200,
        height: 160,
        child: Center(
          child: TextButton(
            onPressed: () {},
            child: const Text('popup button'),
          ),
        ),
      ),
    ),
  );
}

class _Harness {
  BuildContext? context;

  Widget build({
    ThemeData? theme,
    Locale locale = const Locale('ar'),
    EdgeInsets padding = EdgeInsets.zero,
    EdgeInsets viewInsets = EdgeInsets.zero,
    double textScale = 1,
  }) {
    return MaterialApp(
      theme: theme ?? AppTheme.light,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (BuildContext context, Widget? child) {
        final MediaQueryData media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            padding: padding,
            viewPadding: padding,
            viewInsets: viewInsets,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Stack(
            children: <Widget>[
              child ?? const SizedBox.shrink(),
              const AppToastHost(),
            ],
          ),
        );
      },
      home: Scaffold(
        body: Builder(
          builder: (BuildContext context) {
            this.context = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
  }
}

Finder _toast() => find.byKey(const ValueKey<String>('app-toast'));

void main() {
  late _Clock clock;
  late _Harness harness;

  setUp(() {
    AppToast.resetForTests();
    AppPopups.reset();
    clock = _Clock()..install();
    harness = _Harness();
  });

  tearDown(() {
    AppToast.resetForTests();
    AppPopups.reset();
  });

  testWidgets('only one toast shows and priority blocks lower messages', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness.build());
    final BuildContext context = harness.context!;

    AppToast.success(context, const ToastMessage(ToastKey.titleCopied));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('نُسخ الاسم'), findsOneWidget);

    // Info is lower priority than the visible success: dropped.
    await clock.advance(tester, const Duration(milliseconds: 100));
    AppToast.info(context, const ToastMessage(ToastKey.reportCopied));
    await tester.pump();
    expect(find.text('نُسخ التقرير'), findsNothing);
    expect(find.text('نُسخ الاسم'), findsOneWidget);

    // Error outranks success and replaces it in place.
    await clock.advance(tester, const Duration(milliseconds: 100));
    AppToast.error(context, const ToastMessage(ToastKey.errorOffline));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('لا يوجد اتصال'), findsOneWidget);

    // Success never replaces a visible error.
    await clock.advance(tester, const Duration(milliseconds: 100));
    AppToast.success(context, const ToastMessage(ToastKey.downloadStarted));
    await tester.pump();
    expect(find.text('بدأ التنزيل'), findsNothing);
    expect(find.text('لا يوجد اتصال'), findsOneWidget);
    expect(_toast(), findsOneWidget);
    await clock.advance(tester, const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('the same message key is shown once inside the dedupe window', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness.build());
    final BuildContext context = harness.context!;

    AppToast.info(context, const ToastMessage(ToastKey.titleCopied));
    await tester.pump();
    expect(AppToast.current, isNotNull);
    AppToast.dismiss();
    await tester.pump(const Duration(milliseconds: 300));

    await clock.advance(tester, const Duration(seconds: 2));
    AppToast.info(context, const ToastMessage(ToastKey.titleCopied));
    await tester.pump();
    expect(AppToast.current, isNull, reason: 'duplicate inside 5 seconds');

    await clock.advance(tester, const Duration(seconds: 6));
    AppToast.info(context, const ToastMessage(ToastKey.titleCopied));
    await tester.pump();
    expect(AppToast.current, isNotNull, reason: 'allowed after the window');
    await clock.advance(tester, const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'rate limit drops low-priority toasts after three in ten seconds',
    (WidgetTester tester) async {
      await tester.pumpWidget(harness.build());
      final BuildContext context = harness.context!;

      const List<ToastMessage> low = <ToastMessage>[
        ToastMessage(ToastKey.titleCopied),
        ToastMessage(ToastKey.reportCopied),
        ToastMessage(ToastKey.downloadStarted),
        ToastMessage(ToastKey.settingsReset),
      ];
      for (int i = 0; i < 3; i++) {
        await clock.advance(tester, const Duration(milliseconds: 100));
        AppToast.info(context, low[i]);
        await tester.pump();
        expect(AppToast.current, isNotNull, reason: 'toast $i');
      }
      await clock.advance(tester, const Duration(milliseconds: 100));
      AppToast.info(context, low[3]);
      await tester.pump();
      expect(
        AppToast.current?.request.message,
        low[2],
        reason: 'the fourth low-priority toast is dropped',
      );

      // An error still gets through the cap.
      await clock.advance(tester, const Duration(milliseconds: 100));
      AppToast.error(context, const ToastMessage(ToastKey.errorOffline));
      await tester.pump();
      expect(AppToast.current?.request.message.key, ToastKey.errorOffline);

      await clock.advance(tester, const Duration(seconds: 6));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('durations follow the kind and pause while pressed', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness.build());
    final BuildContext context = harness.context!;

    AppToast.success(context, const ToastMessage(ToastKey.titleCopied));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('نُسخ الاسم'), findsOneWidget);

    // Press and hold: the timer pauses past the normal duration.
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.text('نُسخ الاسم')),
    );
    await clock.advance(tester, const Duration(seconds: 4));
    expect(find.text('نُسخ الاسم'), findsOneWidget);

    await gesture.up();
    await clock.advance(tester, const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('نُسخ الاسم'), findsNothing);

    // Error holds longer than success; action holds longer still.
    await clock.advance(tester, const Duration(seconds: 11));
    AppToast.error(context, const ToastMessage(ToastKey.errorOffline));
    await tester.pump();
    expect(
      AppToast.current!.request.duration,
      greaterThanOrEqualTo(const Duration(milliseconds: 1400)),
    );
    expect(
      AppToast.current!.request.duration,
      lessThanOrEqualTo(const Duration(milliseconds: 2000)),
    );
    AppToast.dismiss();
    await tester.pump(const Duration(milliseconds: 300));

    await clock.advance(tester, const Duration(seconds: 11));
    AppToast.undo(
      context,
      const ToastMessage(ToastKey.libraryRemoved),
      onUndo: () {},
    );
    await tester.pump();
    expect(
      AppToast.current!.request.duration,
      greaterThanOrEqualTo(const Duration(milliseconds: 2600)),
    );
    expect(
      AppToast.current!.request.duration,
      lessThanOrEqualTo(const Duration(milliseconds: 3600)),
    );
    await clock.advance(tester, const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('placement clears the dock, safe area, keyboard and popups', (
    WidgetTester tester,
  ) async {
    const double height = 600;
    AppToastDock.tabActive.value = true;
    AppToastDock.visibility.value = 1;
    await tester.pumpWidget(
      harness.build(padding: const EdgeInsets.only(bottom: 24)),
    );
    final BuildContext context = harness.context!;

    AppToast.info(context, const ToastMessage(ToastKey.titleCopied));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    double bottom = tester.getRect(_toast()).bottom;
    double expected =
        height -
        (24 + AppMotion.toastGap + AppNavBar.height + AppSpacing.sm * 2);
    expect(bottom, closeTo(expected, 1));

    // The dock animates away while the toast is visible: the toast follows.
    AppToastDock.visibility.value = 0.5;
    await tester.pump();
    bottom = tester.getRect(_toast()).bottom;
    expected =
        height -
        (24 +
            AppMotion.toastGap +
            (AppNavBar.height + AppSpacing.sm * 2) * 0.5);
    expect(bottom, closeTo(expected, 1));

    AppToastDock.visibility.value = 0;
    await tester.pump();
    expect(tester.getRect(_toast()).bottom, closeTo(height - 36, 1));

    // No dock at all: only the safe-area inset and the gap.
    AppToastDock.tabActive.value = false;
    await tester.pump();
    expect(tester.getRect(_toast()).bottom, closeTo(height - 36, 1));

    // Keyboard opens: the toast sits above it.
    AppToast.dismiss();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(
      harness.build(
        padding: const EdgeInsets.only(bottom: 24),
        viewInsets: const EdgeInsets.only(bottom: 200),
      ),
    );
    final BuildContext keyboardContext = harness.context!;
    AppToast.info(keyboardContext, const ToastMessage(ToastKey.reportCopied));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.getRect(_toast()).bottom,
      closeTo(height - (200 + AppMotion.toastGap), 1),
    );

    // A popup is open: the toast moves to the top so it never blocks it.
    AppToast.dismiss();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(harness.build());
    final BuildContext popupContext = harness.context!;
    final _PopRoute route = _PopRoute();
    final NavigatorState navigator = Navigator.of(popupContext);
    final Future<void> closed = navigator.push<void>(route);
    await tester.pump();
    AppPopups.track(route);
    await tester.pump();
    await clock.advance(tester, const Duration(seconds: 6));
    AppToast.info(popupContext, const ToastMessage(ToastKey.settingsReset));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final Rect toastRect = tester.getRect(_toast());
    expect(toastRect.top, closeTo(AppMotion.toastGap, 1));
    expect(find.text('popup button'), findsOneWidget);
    navigator.removeRoute(route);
    await tester.pump();
    await closed;
    AppPopups.untrack(route);
    await clock.advance(tester, const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('player placement is top-centre and shorter', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness.build());
    final BuildContext context = harness.context!;

    AppToast.success(
      context,
      const ToastMessage(ToastKey.screenshotSaved),
      placement: AppToastPlacement.top,
      actionLabel: ToastAction.share,
      onAction: () {},
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final Rect rect = tester.getRect(_toast());
    expect(rect.top, closeTo(AppMotion.toastGap, 1));
    expect(rect.center.dx, closeTo(400, 1));
    expect(
      AppToast.current!.request.duration,
      lessThan(const Duration(seconds: 4)),
    );
    await clock.advance(tester, const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('a drag does not move or dismiss the toast, the action runs once', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness.build());
    final BuildContext context = harness.context!;

    AppToast.info(context, const ToastMessage(ToastKey.titleCopied));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final Rect before = tester.getRect(_toast());
    await tester.drag(find.text('نُسخ الاسم'), const Offset(80, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('نُسخ الاسم'), findsOneWidget);
    expect(AppToast.current, isNotNull);
    expect(tester.getRect(_toast()), before);
    AppToast.dismiss();
    await tester.pump(const Duration(milliseconds: 300));

    await clock.advance(tester, const Duration(seconds: 11));
    int runs = 0;
    AppToast.undo(
      context,
      const ToastMessage(ToastKey.libraryRemoved),
      onUndo: () => runs++,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final Finder action = find.text('تراجع');
    expect(action, findsOneWidget);
    await tester.tap(action);
    await tester.tap(action, warnIfMissed: false);
    await tester.pump();
    expect(runs, 1);
    expect(AppToast.current, isNull);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('أُزيل من المكتبة'), findsNothing);
  });

  testWidgets('background drops the toast and does not queue it', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness.build());
    final BuildContext context = harness.context!;

    AppToast.debugSetLifecycle(AppLifecycleState.paused);
    AppToast.info(context, const ToastMessage(ToastKey.titleCopied));
    await tester.pump();
    expect(AppToast.current, isNull);

    AppToast.debugSetLifecycle(AppLifecycleState.resumed);
    await tester.pump();
    expect(AppToast.current, isNull);
  });

  for (final MapEntry<String, ThemeData> entry in <String, ThemeData>{
    'light': AppTheme.light,
    'dark': AppTheme.dark,
    'black': AppTheme.black,
  }.entries) {
    testWidgets('${entry.key} theme uses tokens with readable contrast', (
      WidgetTester tester,
    ) async {
      final ThemeData theme = entry.value;
      await tester.pumpWidget(harness.build(theme: theme));
      final BuildContext context = harness.context!;
      AppToast.error(context, const ToastMessage(ToastKey.errorUnknown));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final ColorScheme scheme = theme.colorScheme;
      final bool dark = theme.brightness == Brightness.dark;
      final AppSemanticColors semantic = AppSemanticColors.of(context);
      final Color background = dark
          ? scheme.surfaceContainerHigh
          : scheme.surfaceContainerLowest;
      final Material material = tester.widget<Material>(_toast());
      expect(material.color, background);
      expect(
        scheme.error,
        isNot(AppColors.brandRed),
        reason: 'the brand red is never an error colour',
      );

      final Icon icon = tester.widget<Icon>(
        find.byKey(const ValueKey<String>('app-toast-icon')),
      );
      expect(icon.color, semantic.error);
      final Text text = tester.widget<Text>(find.text('تعذّر الإتمام'));
      expect(text.style?.color, scheme.onSurface);
      expect(text.maxLines, 2);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(
        _contrast(text.style!.color!, background),
        greaterThanOrEqualTo(4.5),
      );
      expect(_contrast(icon.color!, background), greaterThanOrEqualTo(3));
      await clock.advance(tester, const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });
  }

  testWidgets(
    'RTL and LTR put the icon at the start and the action at the end',
    (WidgetTester tester) async {
      for (final bool rtl in <bool>[true, false]) {
        AppToast.resetForTests();
        AppPopups.reset();
        clock = _Clock()..install();
        harness = _Harness();
        await tester.pumpWidget(
          harness.build(locale: Locale(rtl ? 'ar' : 'en')),
        );
        final BuildContext context = harness.context!;
        AppToast.undo(
          context,
          const ToastMessage(ToastKey.libraryRemoved),
          onUndo: () {},
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final Finder icon = find.byKey(
          const ValueKey<String>('app-toast-icon'),
        );
        final Finder message = find.text(
          rtl ? 'أُزيل من المكتبة' : 'Removed from library',
        );
        final Finder action = find.text(rtl ? 'تراجع' : 'Undo');
        final double iconX = tester.getCenter(icon).dx;
        final double textX = tester.getCenter(message).dx;
        final double actionX = tester.getCenter(action).dx;
        if (rtl) {
          expect(iconX, greaterThan(textX));
          expect(actionX, lessThan(textX));
        } else {
          expect(iconX, lessThan(textX));
          expect(actionX, greaterThan(textX));
        }
        await clock.advance(tester, const Duration(seconds: 6));
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('tablet width is capped and large fonts keep two lines', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(harness.build());
    final BuildContext context = harness.context!;
    AppToast.info(context, const ToastMessage(ToastKey.titleCopied));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final Rect rect = tester.getRect(_toast());
    expect(rect.width, lessThanOrEqualTo(AppMotion.toastMaxWidth));
    expect(rect.center.dx, closeTo(600, 1));
    await clock.advance(tester, const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Narrow phone with a huge font scale: two lines and an ellipsis.
    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpWidget(harness.build(textScale: 3));
    final BuildContext narrow = harness.context!;
    AppToast.info(narrow, const ToastMessage(ToastKey.continueRemoved));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final Rect phone = tester.getRect(_toast());
    expect(phone.width, lessThanOrEqualTo(320 * 0.9 + 0.5));
    final Text text = tester.widget<Text>(
      find.text('أُزيل من متابعة المشاهدة'),
    );
    expect(text.maxLines, 2);
    expect(text.overflow, TextOverflow.ellipsis);
    await clock.advance(tester, const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('toast is announced through a polite live region', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness.build());
    final BuildContext context = harness.context!;
    AppToast.success(context, const ToastMessage(ToastKey.titleCopied));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is Semantics && widget.properties.liveRegion == true,
      ),
      findsOneWidget,
    );
    await clock.advance(tester, const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('a page change dismisses, a tab change keeps an undo toast', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(harness.build());
    final BuildContext context = harness.context!;

    AppToast.undo(
      context,
      const ToastMessage(ToastKey.libraryRemoved),
      onUndo: () {},
    );
    await tester.pump();
    AppToast.onTabChanged();
    expect(AppToast.current, isNotNull, reason: 'undo survives a tab change');
    AppToast.onPageChanged();
    expect(AppToast.current, isNull, reason: 'a page change dismisses it');

    AppToast.info(context, const ToastMessage(ToastKey.titleCopied));
    await tester.pump();
    AppToast.onTabChanged();
    expect(AppToast.current, isNull, reason: 'info does not survive a tab');
    await tester.pump(const Duration(milliseconds: 300));
  });
}

double _contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double high = la > lb ? la : lb;
  final double low = la > lb ? lb : la;
  return (high + 0.05) / (low + 0.05);
}
