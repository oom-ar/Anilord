import 'dart:async';

import 'package:anilord/core/theme/app_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Routes a language change through the one host that owns the fade.
class LanguageTransitionController {
  Future<void> Function(Future<void> Function() change)? _runner;

  void attach(Future<void> Function(Future<void> Function() change) runner) {
    _runner = runner;
  }

  void detach(Future<void> Function(Future<void> Function() change) runner) {
    if (_runner == runner) _runner = null;
  }

  Future<void> run(Future<void> Function() change) {
    final Future<void> Function(Future<void> Function())? runner = _runner;
    if (runner == null) return change();
    return runner(change);
  }
}

final languageTransitionProvider = Provider<LanguageTransitionController>(
  (ref) => LanguageTransitionController(),
);

/// Fades the app content slightly out, applies the new locale and direction
/// in place (never by changing a key), then fades it back in.
///
/// It is a plain [FadeTransition] around the existing child: no snapshot, no
/// overlay, no tree rebuild and no blocked touches. A quick second switch
/// interrupts the fade-in and starts another short fade-out instead.
class LanguageTransitionHost extends StatefulWidget {
  const LanguageTransitionHost({
    required this.controller,
    required this.child,
    super.key,
  });

  final LanguageTransitionController controller;
  final Widget child;

  @override
  State<LanguageTransitionHost> createState() => _LanguageTransitionHostState();
}

class _LanguageTransitionHostState extends State<LanguageTransitionHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    value: 1,
  );
  final List<_PendingChange> _pending = <_PendingChange>[];
  bool _processing = false;
  late final Future<void> Function(Future<void> Function()) _runner = _run;

  @override
  void initState() {
    super.initState();
    widget.controller.attach(_runner);
  }

  @override
  void didUpdateWidget(covariant LanguageTransitionHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.detach(_runner);
      widget.controller.attach(_runner);
    }
  }

  @override
  void dispose() {
    widget.controller.detach(_runner);
    _fade.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() change) {
    final _PendingChange entry = _PendingChange(change);
    _pending.add(entry);
    if (_processing) {
      // A new request during the fade-in interrupts it so the app goes back
      // out at once; during the fade-out it simply joins the same batch.
      if (_fade.status == AnimationStatus.forward) _fade.stop();
      return entry.done.future;
    }
    _processing = true;
    unawaited(_drain());
    return entry.done.future;
  }

  Future<void> _drain() async {
    try {
      _fade.stop();
      await _animate(0, AppDurations.languageOut);
      // Apply every queued change while fully faded, then let the tree build
      // the new locale and direction before fading back in.
      while (_pending.isNotEmpty) {
        final _PendingChange entry = _pending.removeAt(0);
        try {
          await entry.change();
          entry.done.complete();
        } on Object catch (error, stack) {
          entry.done.completeError(error, stack);
        }
      }
      await Future<void>.delayed(Duration.zero);
      if (!mounted) return;
      _fade.stop();
      await _animate(1, AppDurations.languageIn);
    } finally {
      _processing = false;
      if (mounted && _pending.isNotEmpty) {
        _processing = true;
        unawaited(_drain());
      }
    }
  }

  Future<void> _animate(double target, Duration duration) async {
    if (!mounted) return;
    _fade.duration = duration;
    try {
      await _fade.animateTo(target, curve: Curves.easeInOut).orCancel;
    } on TickerCanceled {
      // Interrupted by a newer switch; the drain loop decides the next step.
    }
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(opacity: _fade, child: widget.child);
  }
}

class _PendingChange {
  _PendingChange(this.change);
  final Future<void> Function() change;
  final Completer<void> done = Completer<void>();
}
