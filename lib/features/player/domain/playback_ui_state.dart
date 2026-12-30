import 'package:anilord/features/player/domain/playback_rules.dart';
import 'package:flutter/foundation.dart';

/// Every visual state the player surface can be in. The values are derived
/// from engine signals in one place, never set independently by widgets.
enum PlaybackUiStatus {
  idle,
  resolving,
  opening,
  buffering,
  playing,
  paused,
  seeking,
  switching,
  ended,
  failed,
  offlineLocal,
}

/// The single derived playback UI state.
///
/// Spinner and failure are mutually exclusive getters: a failure always wins
/// over any buffering or opening signal. Position progress is the ground
/// truth and clears the buffering spinner even when the engine never sends a
/// `buffering: false` event.
@immutable
class PlaybackUiState {
  const PlaybackUiState({
    required this.generation,
    required this.status,
    required this.firstFrame,
    required this.enginePlaying,
    required this.engineBuffering,
    required this.bufferingDebounced,
    required this.offlineLocal,
    required this.seeking,
    required this.started,
    required this.error,
  });

  const PlaybackUiState.initial()
    : generation = 0,
      status = PlaybackUiStatus.idle,
      firstFrame = false,
      enginePlaying = false,
      engineBuffering = false,
      bufferingDebounced = false,
      offlineLocal = false,
      seeking = false,
      started = false,
      error = null;

  final int generation;
  final PlaybackUiStatus status;
  final bool firstFrame;
  final bool enginePlaying;
  final bool engineBuffering;
  final bool bufferingDebounced;
  final bool offlineLocal;
  final bool seeking;
  final bool started;
  final PlaybackErrorKind? error;

  bool get failed => error != null || status == PlaybackUiStatus.failed;

  /// The center control should spin while resolving, opening, switching or
  /// while a buffering pause has lasted past the debounce. Never with failure.
  bool get showSpinner =>
      !failed &&
      (status == PlaybackUiStatus.resolving ||
          status == PlaybackUiStatus.opening ||
          status == PlaybackUiStatus.switching ||
          (status == PlaybackUiStatus.buffering && bufferingDebounced));

  bool get showFailure => failed;

  /// The dark scrim over the poster while the first frame is prepared.
  bool get preparing =>
      !failed &&
      (status == PlaybackUiStatus.resolving ||
          status == PlaybackUiStatus.opening ||
          status == PlaybackUiStatus.switching ||
          !firstFrame);

  /// Whether the center control is play, pause, spinner or failure. Kept here
  /// so a spinner and a failure can never be requested together.
  bool get centerLoading => showSpinner;
  bool get centerFailure => showFailure;
  bool get centerPaused => !showSpinner && !showFailure && !enginePlaying;

  /// Controls stay visible when paused, preparing, buffering, failed or when
  /// the overlay was requested, unless the screen is locked.
  bool controlsVisible({required bool overlay, required bool locked}) {
    if (locked) return false;
    return overlay ||
        !enginePlaying ||
        showSpinner ||
        preparing ||
        failed;
  }

  @override
  bool operator ==(Object other) =>
      other is PlaybackUiState &&
      other.generation == generation &&
      other.status == status &&
      other.firstFrame == firstFrame &&
      other.enginePlaying == enginePlaying &&
      other.engineBuffering == engineBuffering &&
      other.bufferingDebounced == bufferingDebounced &&
      other.offlineLocal == offlineLocal &&
      other.seeking == seeking &&
      other.started == started &&
      other.error == error;

  @override
  int get hashCode => Object.hash(
    generation,
    status,
    firstFrame,
    enginePlaying,
    engineBuffering,
    bufferingDebounced,
    offlineLocal,
    seeking,
    started,
    error,
  );
}

/// Drives [PlaybackUiState] from engine signals with one generation token.
///
/// New media, server switch, quality switch, retry and episode change call
/// [beginResolving], [beginOpening] or [beginSwitching], which increments the
/// generation. Events carrying an older generation are ignored, so a late
/// `buffering: true` or `position` from the previous media can never touch
/// the new state. All transitions recompute the state from fields, so repeated
/// or reordered events are harmless.
class PlaybackUiStateMachine {
  PlaybackUiStateMachine({
    this.bufferingDebounce = const Duration(milliseconds: 500),
    this.stallTimeout = stallThreshold,
  });

  final Duration bufferingDebounce;
  final Duration stallTimeout;

  PlaybackUiState _state = const PlaybackUiState.initial();
  DateTime? _bufferingSince;
  DateTime? _lastProgressAt;
  Duration _lastPosition = Duration.zero;
  bool _userPaused = false;
  bool _opening = false;
  bool _switching = false;
  bool _seeking = false;
  bool _ended = false;

  PlaybackUiState get state => _state;
  int get generation => _state.generation;

  PlaybackUiState _recompute(DateTime now) {
    PlaybackUiStatus status;
    if (_state.error != null) {
      status = PlaybackUiStatus.failed;
    } else if (_switching) {
      status = PlaybackUiStatus.switching;
    } else if (_opening) {
      status = PlaybackUiStatus.opening;
    } else if (_endingResolve) {
      status = PlaybackUiStatus.resolving;
    } else if (_seeking) {
      status = PlaybackUiStatus.seeking;
    } else if (_ended) {
      status = PlaybackUiStatus.ended;
    } else if (_state.offlineLocal) {
      status = PlaybackUiStatus.offlineLocal;
    } else if (_state.engineBuffering && _state.bufferingDebounced) {
      status = PlaybackUiStatus.buffering;
    } else if (_state.enginePlaying || _userPaused == false && _state.started) {
      status = PlaybackUiStatus.playing;
    } else {
      status = PlaybackUiStatus.paused;
    }
    final bool bufferingDebounced =
        _state.error == null &&
        _state.engineBuffering &&
        !_userPaused &&
        _bufferingSince != null &&
        now.difference(_bufferingSince!) >= bufferingDebounce;
    if (bufferingDebounced &&
        status != PlaybackUiStatus.failed &&
        status != PlaybackUiStatus.switching &&
        status != PlaybackUiStatus.opening &&
        status != PlaybackUiStatus.resolving &&
        status != PlaybackUiStatus.seeking) {
      status = PlaybackUiStatus.buffering;
    }
    if (status != PlaybackUiStatus.buffering && status != PlaybackUiStatus.failed) {
      // Only a live buffering state may carry the debounced flag.
    }
    return PlaybackUiState(
      generation: _state.generation,
      status: status,
      firstFrame: _state.firstFrame,
      enginePlaying: _state.enginePlaying,
      engineBuffering: _state.engineBuffering,
      bufferingDebounced:
          status == PlaybackUiStatus.buffering && bufferingDebounced,
      offlineLocal: _state.offlineLocal,
      seeking: _seeking,
      started: _state.started,
      error: _state.error,
    );
  }

  bool _endingResolve = false;
  void _set(PlaybackUiState next) => _state = next;

  void _apply({
    bool? firstFrame,
    bool? enginePlaying,
    bool? engineBuffering,
    bool? offlineLocal,
    bool? started,
    PlaybackErrorKind? error,
    bool clearError = false,
  }) {
    _set(
      PlaybackUiState(
        generation: _state.generation,
        status: _state.status,
        firstFrame: firstFrame ?? _state.firstFrame,
        enginePlaying: enginePlaying ?? _state.enginePlaying,
        engineBuffering: engineBuffering ?? _state.engineBuffering,
        bufferingDebounced: _state.bufferingDebounced,
        offlineLocal: offlineLocal ?? _state.offlineLocal,
        seeking: _state.seeking,
        started: started ?? _state.started,
        error: clearError ? null : (error ?? _state.error),
      ),
    );
  }

  void _incrementGeneration() {
    _set(
      PlaybackUiState(
        generation: _state.generation + 1,
        status: _state.status,
        firstFrame: _state.firstFrame,
        enginePlaying: _state.enginePlaying,
        engineBuffering: _state.engineBuffering,
        bufferingDebounced: _state.bufferingDebounced,
        offlineLocal: _state.offlineLocal,
        seeking: _state.seeking,
        started: _state.started,
        error: _state.error,
      ),
    );
  }

  void _resetForMedia() {
    _bufferingSince = null;
    _lastProgressAt = null;
    _lastPosition = Duration.zero;
    _userPaused = false;
    _ended = false;
    _seeking = false;
    _opening = false;
    _switching = false;
    _endingResolve = false;
    _apply(
      firstFrame: false,
      enginePlaying: false,
      engineBuffering: false,
      offlineLocal: false,
      started: false,
      clearError: true,
    );
  }

  /// New episode or server list: increments generation and enters resolving.
  void beginResolving() {
    _incrementGeneration();
    _resetForMedia();
    _endingResolve = true;
    _opening = false;
    _switching = false;
    _set(_recompute(DateTime.now()));
  }

  /// A new media item is being opened. Increments generation.
  void beginOpening({bool offlineLocal = false}) {
    _incrementGeneration();
    _bufferingSince = null;
    _lastPosition = Duration.zero;
    _opening = true;
    _switching = false;
    _endingResolve = false;
    _seeking = false;
    _ended = false;
    _userPaused = false;
    _apply(
      firstFrame: false,
      engineBuffering: false,
      offlineLocal: offlineLocal,
      clearError: true,
    );
    _set(_recompute(DateTime.now()));
  }

  /// Server, quality or retry switch. Increments generation.
  void beginSwitching() {
    _incrementGeneration();
    _bufferingSince = null;
    _lastPosition = Duration.zero;
    _switching = true;
    _opening = false;
    _endingResolve = false;
    _seeking = false;
    _ended = false;
    _userPaused = false;
    _apply(
      firstFrame: false,
      engineBuffering: false,
      offlineLocal: false,
      clearError: true,
    );
    _set(_recompute(DateTime.now()));
  }

  /// A server or quality switch finished: the new stream is positioned and
  /// ready to show, so the switching state ends without waiting for a buffering
  /// or playing event (a paused switch never sends one).
  void finishSwitching() {
    _switching = false;
    _opening = false;
    _seeking = false;
    _endingResolve = false;
    _bufferingSince = null;
    _apply(
      firstFrame: true,
      started: true,
      engineBuffering: false,
    );
    _set(_recompute(DateTime.now()));
  }

  void markOfflineLocal() {
    _apply(offlineLocal: true);
    _set(_recompute(DateTime.now()));
  }

  /// Engine `playing` signal. A first `playing: true` clears resolving and
  /// opening immediately, so a missed position event cannot leave a spinner.
  void onPlaying(bool playing, {int? generation, DateTime? now}) {
    if (generation != null && generation != _state.generation) return;
    final DateTime at = now ?? DateTime.now();
    if (playing) {
      _userPaused = false;
      _ended = false;
      _endingResolve = false;
      _opening = false;
      final bool first = !_state.firstFrame;
      final bool resumed = !_state.enginePlaying || _userPaused;
      _apply(
        enginePlaying: true,
        firstFrame: true,
        started: true,
      );
      if (first || resumed || _lastProgressAt == null) {
        _lastProgressAt = at;
      }
    } else {
      _apply(enginePlaying: false);
      if (!_state.engineBuffering) _userPaused = true;
    }
    _set(_recompute(at));
  }

  /// Engine `buffering` signal. Showing the spinner waits for the debounce;
  /// hiding is immediate on `false`, progress or failure.
  void onBuffering(bool buffering, {int? generation, DateTime? now}) {
    if (generation != null && generation != _state.generation) return;
    final DateTime at = now ?? DateTime.now();
    if (buffering) {
      if (_state.error != null) return;
      _bufferingSince ??= at;
      if (_state.enginePlaying || _state.firstFrame) {
        _apply(engineBuffering: true);
      } else {
        _apply(engineBuffering: true, started: true);
      }
    } else {
      _bufferingSince = null;
      _apply(engineBuffering: false);
    }
    _set(_recompute(at));
  }

  /// Position update. Advancing position is proof of playback: it clears
  /// buffering even when the engine never sent `buffering: false`, clears
  /// opening/switching/seeking and marks the first frame.
  void onPosition(Duration position, {int? generation, DateTime? now}) {
    if (generation != null && generation != _state.generation) return;
    final DateTime at = now ?? DateTime.now();
    final Duration previous = _lastPosition;
    final bool changed = position != previous;
    if (!changed) return;
    final bool forwarding = position > previous;
    if (_state.error != null) {
      // Any real movement proves the stream is alive again: clear the failure
      // at once, before the user sees a stale error over working video.
      _bufferingSince = null;
      _endingResolve = false;
      _opening = false;
      _switching = false;
      _seeking = false;
      _ended = false;
      _userPaused = false;
      _lastPosition = position;
      _lastProgressAt = at;
      _apply(
        engineBuffering: false,
        firstFrame: true,
        started: true,
        enginePlaying: true,
        clearError: true,
      );
      _set(_recompute(at));
      return;
    }
    // Any position change is progress proof, even a tiny one; stall detection
    // must never fail while the timeline is moving.
    _lastPosition = position;
    _lastProgressAt = at;
    if (forwarding) {
      _bufferingSince = null;
      _endingResolve = false;
      _opening = false;
      _switching = false;
      _seeking = false;
      _ended = false;
      _userPaused = false;
      _apply(
        engineBuffering: false,
        firstFrame: true,
        started: true,
        enginePlaying: true,
      );
    } else {
      _bufferingSince = null;
      _apply(engineBuffering: false);
    }
    _set(_recompute(at));
  }

  void onSeekStarted({Duration? position, DateTime? now}) {
    if (_state.error != null) return;
    final DateTime at = now ?? DateTime.now();
    _seeking = true;
    _bufferingSince = null;
    _lastProgressAt = at;
    if (position != null) _lastPosition = position;
    _apply(engineBuffering: false);
    _set(_recompute(at));
  }

  void onSeekFinished({Duration? position, DateTime? now}) {
    final DateTime at = now ?? DateTime.now();
    _seeking = false;
    _lastProgressAt = at;
    if (position != null) _lastPosition = position;
    _set(_recompute(at));
  }

  void onEnded() {
    if (_state.error != null) return;
    _ended = true;
    _userPaused = false;
    _bufferingSince = null;
    _apply(enginePlaying: false, engineBuffering: false);
    _set(_recompute(DateTime.now()));
  }

  void onError(PlaybackErrorKind kind, {int? generation}) {
    if (generation != null && generation != _state.generation) return;
    _opening = false;
    _switching = false;
    _endingResolve = false;
    _seeking = false;
    _bufferingSince = null;
    _apply(
      enginePlaying: false,
      engineBuffering: false,
      error: kind,
    );
    _set(_recompute(DateTime.now()));
  }

  /// Background/PiP resume: stale buffering from before the pause must not
  /// keep a spinner alive. Real buffering re-arms from the next signal.
  void onResume() {
    if (_state.error != null) return;
    _bufferingSince = null;
    _seeking = false;
    _lastProgressAt = null;
    _apply(engineBuffering: false);
    _set(_recompute(DateTime.now()));
  }

  /// Playback recovered on its own after a stall: clears the error at once so
  /// no failure message stays over a working stream.
  void onRecovered() {
    if (_state.error == null) return;
    _bufferingSince = null;
    _seeking = false;
    _opening = false;
    _switching = false;
    _endingResolve = false;
    _ended = false;
    _userPaused = false;
    _apply(engineBuffering: false, clearError: true);
    _set(_recompute(DateTime.now()));
  }

  /// Periodic tick: applies the buffering debounce and the stall timeout.
  /// Returns true when the state changed.
  void tick({DateTime? now}) {
    final DateTime at = now ?? DateTime.now();
    if (_state.error == null &&
        _state.engineBuffering &&
        _bufferingSince != null &&
        at.difference(_bufferingSince!) > stallTimeout) {
      // A buffering state with no progress for the whole limit becomes a
      // recoverable stalled failure, never an endless spinner.
      _bufferingSince = null;
      _opening = false;
      _switching = false;
      _endingResolve = false;
      _seeking = false;
      _apply(
        enginePlaying: false,
        engineBuffering: false,
        error: PlaybackErrorKind.stalled,
      );
      _set(_recompute(at));
    } else if (_state.error == null &&
        !_userPaused &&
        _state.started &&
        _state.firstFrame &&
        !_endingResolve &&
        !_opening &&
        !_switching &&
        !_seeking &&
        !_ended &&
        _state.enginePlaying &&
        _lastProgressAt != null &&
        at.difference(_lastProgressAt!) > stallTimeout) {
      _bufferingSince = null;
      _apply(enginePlaying: false, engineBuffering: false);
      _set(
        PlaybackUiState(
          generation: _state.generation,
          status: PlaybackUiStatus.failed,
          firstFrame: _state.firstFrame,
          enginePlaying: false,
          engineBuffering: false,
          bufferingDebounced: false,
          offlineLocal: _state.offlineLocal,
          seeking: false,
          started: _state.started,
          error: PlaybackErrorKind.stalled,
        ),
      );
    } else {
      _set(_recompute(at));
    }
  }
}
