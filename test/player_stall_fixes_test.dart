import 'package:anilord/features/player/domain/playback_rules.dart';
import 'package:anilord/features/player/domain/playback_ui_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime t0 = DateTime(2026, 12, 30, 12);
  PlaybackUiStateMachine started() {
    final PlaybackUiStateMachine ui = PlaybackUiStateMachine();
    ui.beginResolving();
    ui.beginOpening();
    return ui;
  }

  test('seek updates the progress baseline so backward resumes count', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    ui.onPlaying(true, generation: gen, now: t0);
    ui.onPosition(const Duration(seconds: 10), generation: gen, now: t0);
    ui.onSeekStarted(
      position: const Duration(seconds: 3),
      now: t0.add(const Duration(seconds: 1)),
    );
    ui.onSeekFinished(
      position: const Duration(seconds: 3),
      now: t0.add(const Duration(seconds: 2)),
    );
    ui.onPosition(
      const Duration(seconds: 3, milliseconds: 200),
      generation: gen,
      now: t0.add(const Duration(seconds: 2, milliseconds: 500)),
    );
    ui.tick(now: t0.add(stallThreshold + const Duration(seconds: 2)));
    expect(ui.state.error, isNull);
    expect(ui.state.status, PlaybackUiStatus.playing);
  });

  test('resume after pause resets the stall timer before the next tick', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    ui.onPlaying(true, generation: gen, now: t0);
    ui.onPosition(const Duration(seconds: 2), generation: gen, now: t0);
    ui.onPlaying(false, generation: gen, now: t0.add(const Duration(seconds: 1)));
    ui.onPlaying(true, generation: gen, now: t0.add(const Duration(seconds: 20)));
    ui.tick(now: t0.add(const Duration(seconds: 21)));
    expect(ui.state.error, isNull);
    expect(ui.state.status, PlaybackUiStatus.playing);
  });

  test('resume from background resets the stall timer', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    final DateTime base = DateTime.now();
    ui.onPlaying(true, generation: gen, now: base);
    ui.onPosition(const Duration(seconds: 2), generation: gen, now: base);
    ui.onResume();
    ui.tick(now: base.add(stallThreshold + const Duration(seconds: 5)));
    expect(ui.state.error, isNull);
    expect(ui.state.status, PlaybackUiStatus.playing);
  });

  test('slow but changing position never declares a stall', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    ui.onPlaying(true, generation: gen, now: t0);
    ui.onPosition(const Duration(seconds: 10), generation: gen, now: t0);
    for (int i = 1; i <= 20; i++) {
      final DateTime at = t0.add(Duration(milliseconds: 500 * i));
      ui.onPosition(
        Duration(seconds: 10, milliseconds: 20 * i),
        generation: gen,
        now: at,
      );
      ui.tick(now: at);
    }
    expect(ui.state.error, isNull);
    expect(ui.state.status, PlaybackUiStatus.playing);
  });

  test('a changing position clears a stalled failure at once', () {
    final PlaybackUiStateMachine ui = started();
    final int gen = ui.generation;
    ui.onPlaying(true, generation: gen, now: t0);
    ui.onPosition(const Duration(seconds: 1), generation: gen, now: t0);
    ui.onError(PlaybackErrorKind.stalled, generation: gen);
    expect(ui.state.failed, isTrue);
    ui.onPosition(
      const Duration(seconds: 2),
      generation: gen,
      now: t0.add(const Duration(seconds: 1)),
    );
    expect(ui.state.error, isNull);
    expect(ui.state.showFailure, isFalse);
    expect(ui.state.status, PlaybackUiStatus.playing);
  });

  test('server refetch and autoplay rules cover an empty/failed state', () {
    expect(needsServerRefetch(0), isTrue);
    expect(needsServerRefetch(1), isTrue);
    expect(needsServerRefetch(2), isFalse);
    expect(
      shouldAutoplayAfterServerChoice(playing: false, started: true, failed: true),
      isTrue,
    );
    expect(
      shouldAutoplayAfterServerChoice(playing: false, started: true, failed: false),
      isFalse,
    );
    expect(
      shouldAutoplayAfterServerChoice(playing: true, started: true, failed: false),
      isTrue,
    );
  });
}
