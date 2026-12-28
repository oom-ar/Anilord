import 'dart:async';

import 'package:anilord/features/player/domain/playback_rules.dart';
import 'package:anilord/features/player/domain/playback_ui_state.dart';

import 'package:flutter_test/flutter_test.dart';


/// A fake engine that exposes event streams and generation-tagged signals,
/// wired to the same derived state machine the player uses.
class _FakePlaybackEngine {
  _FakePlaybackEngine({Duration debounce = const Duration(milliseconds: 500)})
    : ui = PlaybackUiStateMachine(bufferingDebounce: debounce);

  final PlaybackUiStateMachine ui;
  final StreamController<Duration> position = StreamController<Duration>.broadcast();
  final StreamController<bool> playing = StreamController<bool>.broadcast();
  final StreamController<bool> buffering = StreamController<bool>.broadcast();
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];
  bool _attached = false;

  void attach() {
    if (_attached) return;
    _attached = true;
    _subs.add(position.stream.listen((Duration p) {
      ui.onPosition(p, generation: generation);
    }));
    _subs.add(playing.stream.listen((bool v) {
      ui.onPlaying(v, generation: generation);
    }));
    _subs.add(buffering.stream.listen((bool v) {
      ui.onBuffering(v, generation: generation);
    }));
  }

  int generation = 0;
  int get subscriptionCount => _subs.length;

  void openNew() {
    ui.beginResolving();
    ui.beginOpening();
    generation = ui.generation;
  }

  void switchServer() {
    ui.beginSwitching();
    ui.beginOpening();
    generation = ui.generation;
  }

  Future<void> dispose() async {
    for (final StreamSubscription<Object?> sub in _subs) {
      await sub.cancel();
    }
    _subs.clear();
    await position.close();
    await playing.close();
    await buffering.close();
  }
}


void main() {
  final DateTime t0 = DateTime(2026, 12, 28, 12);

  PlaybackUiStateMachine started() {
    final PlaybackUiStateMachine ui = PlaybackUiStateMachine();
    ui.beginResolving();
    ui.beginOpening();
    return ui;
  }

  test('normal start clears spinner on playing and first position', () {
    final PlaybackUiStateMachine ui = started();
    expect(ui.state.showSpinner, isTrue);
    expect(ui.state.status, PlaybackUiStatus.opening);
    final int gen = ui.generation;
    ui.onPlaying(true, generation: gen, now: t0);
    expect(ui.state.firstFrame, isTrue);
    expect(ui.state.showSpinner, isFalse);
    expect(ui.state.showFailure, isFalse);
    expect(ui.state.status, PlaybackUiStatus.playing);
    ui.onBuffering(true, generation: gen, now: t0);
    ui.tick(now: t0.add(const Duration(milliseconds: 200)));
    expect(ui.state.bufferingDebounced, isFalse);
    ui.tick(now: t0.add(const Duration(milliseconds: 600)));
    expect(ui.state.status, PlaybackUiStatus.buffering);
    expect(ui.state.showSpinner, isTrue);
    ui.onBuffering(false, generation: gen, now: t0.add(const Duration(milliseconds: 650)));
    expect(ui.state.showSpinner, isFalse);
    expect(ui.state.status, PlaybackUiStatus.playing);
  });

  test('buffering true with progress and no false event never sticks spinner', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    ui.onBuffering(true, generation: gen, now: t0);
    ui.onPosition(const Duration(seconds: 1), generation: gen, now: t0.add(const Duration(milliseconds: 200)));
    expect(ui.state.showSpinner, isFalse);
    expect(ui.state.firstFrame, isTrue);
    expect(ui.state.engineBuffering, isFalse);
    ui.onBuffering(true, generation: gen, now: t0.add(const Duration(milliseconds: 300)));
    ui.tick(now: t0.add(const Duration(seconds: 1)));
    expect(ui.state.status, PlaybackUiStatus.buffering);
    // Playback progresses while the engine still reports buffering true.
    ui.onPosition(const Duration(seconds: 2), generation: gen, now: t0.add(const Duration(milliseconds: 1100)));
    ui.onPosition(const Duration(seconds: 3), generation: gen, now: t0.add(const Duration(milliseconds: 2100)));
    final PlaybackUiState state = ui.state;
    expect(state.showSpinner, isFalse);
    expect(state.status, PlaybackUiStatus.playing);
  });

  test('out-of-order duplicate events keep derived state identical', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    ui.onPlaying(true, generation: gen, now: t0);
    final PlaybackUiState a = ui.state;
    ui.onPlaying(true, generation: gen, now: t0);
    ui.onBuffering(false, generation: gen, now: t0);
    ui.onPosition(const Duration(seconds: 1), generation: gen, now: t0.add(const Duration(milliseconds: 100)));
    ui.onPosition(const Duration(seconds: 1), generation: gen, now: t0.add(const Duration(milliseconds: 100)));
    expect(ui.state.showSpinner, isFalse);
    expect(ui.state.firstFrame, a.firstFrame);
    expect(ui.state.generation, gen);
  });

  test('seek during buffering clears seeking and spinner', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    ui.onPlaying(true, generation: gen, now: t0);
    ui.onBuffering(true, generation: gen, now: t0);
    ui.tick(now: t0.add(const Duration(milliseconds: 600)));
    expect(ui.state.status, PlaybackUiStatus.buffering);
    ui.onSeekStarted();
    expect(ui.state.status, PlaybackUiStatus.seeking);
    expect(ui.state.showSpinner, isFalse);
    ui.onPosition(const Duration(seconds: 5), generation: gen, now: t0.add(const Duration(seconds: 1)));
    expect(ui.state.status, PlaybackUiStatus.playing);
    expect(ui.state.showSpinner, isFalse);
    expect(ui.state.seeking, isFalse);
    ui.onSeekFinished();
    expect(ui.state.showSpinner, isFalse);
  });

  test('server switch ignores stale buffering and progress from old generation', () {
    final PlaybackUiStateMachine ui = started();
    final int oldGen = ui.generation;
    ui.onPlaying(true, generation: oldGen, now: t0);
    ui.beginSwitching();
    final int newGen = ui.generation;
    expect(newGen, greaterThan(oldGen));
    ui.beginOpening();
    final int openingGen = ui.generation;
    expect(openingGen, greaterThan(newGen));
    ui.onBuffering(true, generation: oldGen, now: t0);
    ui.onPosition(const Duration(seconds: 40), generation: oldGen, now: t0);
    ui.onPlaying(true, generation: oldGen, now: t0);
    expect(ui.state.status, PlaybackUiStatus.opening);
    expect(ui.state.firstFrame, isFalse);
    expect(ui.state.showSpinner, isTrue);
    ui.onPlaying(true, generation: openingGen, now: t0.add(const Duration(milliseconds: 100)));
    expect(ui.state.status, PlaybackUiStatus.playing);
    expect(ui.state.showSpinner, isFalse);
  });

  test('quality switch and retry increment generation and clear failure', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    ui.onPlaying(true, generation: gen, now: t0);
    ui.onError(PlaybackErrorKind.serverFailed, generation: gen);
    expect(ui.state.showFailure, isTrue);
    expect(ui.state.showSpinner, isFalse);
    final int failedGen = ui.generation;
    ui.beginSwitching();
    expect(ui.generation, failedGen + 1);
    expect(ui.state.showFailure, isFalse);
    expect(ui.state.showSpinner, isTrue);
    ui.beginOpening();
    final int openGen = ui.generation;
    ui.onPlaying(true, generation: openGen, now: t0);
    expect(ui.state.showFailure, isFalse);
    expect(ui.state.status, PlaybackUiStatus.playing);
  });

  test('episode change resets state and ignores old episode events', () {
    final PlaybackUiStateMachine ui = started();
    final int old = ui.generation;
    ui.onPlaying(true, generation: old, now: t0);
    ui.onBuffering(true, generation: old, now: t0);
    ui.tick(now: t0.add(const Duration(milliseconds: 600)));
    ui.beginResolving();
    final int gen = ui.generation;
    expect(gen, greaterThan(old));
    expect(ui.state.showSpinner, isTrue);
    expect(ui.state.bufferingDebounced, isFalse);
    ui.onBuffering(true, generation: old, now: t0);
    ui.onPosition(const Duration(seconds: 12), generation: old, now: t0);
    expect(ui.state.status, PlaybackUiStatus.resolving);
    ui.beginOpening();
    final int openGen = ui.generation;
    ui.onPlaying(true, generation: openGen, now: t0);
    expect(ui.state.status, PlaybackUiStatus.playing);
    ui.onBuffering(true, generation: openGen, now: t0);
    ui.tick(now: t0.add(const Duration(milliseconds: 1000)));
    expect(ui.state.status, PlaybackUiStatus.buffering);
    ui.onBuffering(false, generation: openGen, now: t0.add(const Duration(milliseconds: 1100)));
    expect(ui.state.showSpinner, isFalse);
  });

  test('background, PiP resume and audio focus loss/gain clear stale loading', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    ui.onPlaying(true, generation: gen, now: t0);
    ui.onBuffering(true, generation: gen, now: t0);
    ui.tick(now: t0.add(const Duration(milliseconds: 600)));
    expect(ui.state.showSpinner, isTrue);
    ui.onResume();
    expect(ui.state.showSpinner, isFalse);
    ui.onPlaying(false, generation: gen, now: t0.add(const Duration(seconds: 1)));
    expect(ui.state.status, PlaybackUiStatus.paused);
    expect(ui.state.showSpinner, isFalse);
    ui.onPlaying(true, generation: gen, now: t0.add(const Duration(seconds: 2)));
    expect(ui.state.status, PlaybackUiStatus.playing);
    expect(ui.state.showSpinner, isFalse);
  });

  test('long stall reaches timeout as failed/stalled, never combined with spinner', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    ui.onPlaying(true, generation: gen, now: t0);
    ui.onPosition(const Duration(seconds: 1), generation: gen, now: t0);
    ui.onBuffering(true, generation: gen, now: t0.add(const Duration(seconds: 1)));
    ui.tick(now: t0.add(const Duration(seconds: 12)));
    expect(ui.state.status, PlaybackUiStatus.failed);
    expect(ui.state.error, PlaybackErrorKind.stalled);
    expect(ui.state.showFailure, isTrue);
    expect(ui.state.showSpinner, isFalse);
    // Retry clears the failure and enters switching/opening.
    ui.beginSwitching();
    expect(ui.state.showFailure, isFalse);
    expect(ui.state.showSpinner, isTrue);
  });

  test('failure and spinner are mutually exclusive in every state', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    for (final PlaybackErrorKind kind in PlaybackErrorKind.values) {
      ui.beginOpening();
      ui.onPlaying(true, generation: ui.generation, now: t0);
      ui.onBuffering(true, generation: ui.generation, now: t0);
      ui.onError(kind, generation: ui.generation);
      expect(ui.state.showSpinner && ui.state.showFailure, isFalse);
      expect(ui.state.showFailure, isTrue);
      expect(ui.state.centerLoading, isFalse);
      expect(ui.state.centerFailure, isTrue);
    }
    expect(ui.generation, greaterThan(gen));
  });

  test('ended, offline local and paused statuses', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    ui.onPlaying(true, generation: gen, now: t0);
    ui.onEnded();
    expect(ui.state.status, PlaybackUiStatus.ended);
    expect(ui.state.showSpinner, isFalse);
    final PlaybackUiStateMachine local = PlaybackUiStateMachine();
    local.markOfflineLocal();
    local.beginOpening(offlineLocal: true);
    expect(local.state.showSpinner, isTrue);
    local.onPlaying(true, generation: local.generation, now: t0);
    expect(local.state.status, PlaybackUiStatus.offlineLocal);
    expect(local.state.showSpinner, isFalse);
    expect(local.state.showFailure, isFalse);
  });

  test('fake engine: repeated server switches keep one subscription each', () async {
    final _FakePlaybackEngine engine = _FakePlaybackEngine();
    addTearDown(engine.dispose);
    engine.attach();
    engine.openNew();
    engine.playing.add(true);
    engine.position.add(const Duration(seconds: 1));
    await Future<void>.delayed(Duration.zero);
    expect(engine.ui.state.showSpinner, isFalse);
    for (int i = 0; i < 4; i++) {
      final int stale = engine.generation;
      engine.switchServer();
      // Old-generation events after the switch are ignored.
      engine.ui.onBuffering(true, generation: stale);
      engine.ui.onPosition(const Duration(seconds: 50), generation: stale);
      expect(engine.ui.state.status, PlaybackUiStatus.opening);
      engine.playing.add(true);
      engine.position.add(Duration(seconds: i + 2));
      await Future<void>.delayed(Duration.zero);
      expect(engine.ui.state.showSpinner, isFalse);
    }
    expect(engine.subscriptionCount, 3);
  });

  test('fake engine: retry recovers after failure and episode change resets', () async {
    final _FakePlaybackEngine engine = _FakePlaybackEngine();
    addTearDown(engine.dispose);
    engine.attach();
    engine.openNew();
    engine.buffering.add(true);
    await Future<void>.delayed(Duration.zero);
    engine.ui.onError(PlaybackErrorKind.stalled, generation: engine.generation);
    expect(engine.ui.state.failed, isTrue);
    expect(engine.ui.state.showSpinner, isFalse);
    engine.switchServer();
    engine.playing.add(true);
    engine.position.add(const Duration(seconds: 1));
    await Future<void>.delayed(Duration.zero);
    expect(engine.ui.state.failed, isFalse);
    expect(engine.ui.state.status, PlaybackUiStatus.playing);
    engine.openNew();
    expect(engine.ui.state.status, PlaybackUiStatus.opening);
    expect(engine.ui.state.firstFrame, isFalse);
    engine.playing.add(true);
    await Future<void>.delayed(Duration.zero);
    expect(engine.ui.state.status, PlaybackUiStatus.playing);
  });
}
