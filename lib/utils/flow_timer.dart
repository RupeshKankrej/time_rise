enum TimerPhase { idle, running, paused, finished }

/// Countdown measured against the clock, so late or skipped frames cannot
/// make it drift.
class FlowTimer {
  FlowTimer({DateTime Function()? now}) : _now = now ?? DateTime.now;

  // Wall clock on purpose: a Stopwatch stops while the phone sleeps.
  final DateTime Function() _now;

  Duration _selected = const Duration(minutes: 1);
  Duration _elapsedBefore = Duration.zero;
  DateTime? _startedAt;
  bool _finished = false;

  Duration get selected => _selected;

  TimerPhase get phase {
    if (_finished) return TimerPhase.finished;
    if (_startedAt != null) return TimerPhase.running;
    return _elapsedBefore > Duration.zero ? TimerPhase.paused : TimerPhase.idle;
  }

  Duration get _elapsed {
    final startedAt = _startedAt;
    if (startedAt == null) return _elapsedBefore;
    final run = _now().difference(startedAt);
    // The wall clock can be set back while we run.
    return _elapsedBefore + (run.isNegative ? Duration.zero : run);
  }

  Duration get remaining {
    final left = _selected - _elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  /// Time since the countdown reached zero.
  Duration get overtime {
    final over = _elapsed - _selected;
    return over.isNegative ? Duration.zero : over;
  }

  /// 0 at the start, 1 at zero. This is the water level.
  double get progress =>
      1 - remaining.inMicroseconds / _selected.inMicroseconds;

  void select(Duration duration) {
    if (duration <= Duration.zero) return;
    _selected = duration;
    reset();
  }

  void start() {
    if (_finished) reset();
    _startedAt ??= _now();
  }

  void pause() {
    if (phase != TimerPhase.running) return;
    _elapsedBefore = _elapsed;
    _startedAt = null;
  }

  void reset() {
    _elapsedBefore = Duration.zero;
    _startedAt = null;
    _finished = false;
  }

  /// Returns true exactly once, when the countdown reaches zero.
  bool checkFinished() {
    if (phase != TimerPhase.running || remaining > Duration.zero) return false;
    return _finished = true;
  }
}
