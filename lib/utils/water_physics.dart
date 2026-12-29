import 'dart:math' as math;

/// Water in a tank that is tilted by hand.
///
/// Water stays level with the ground: turn the tank and the surface keeps still
/// while the tank moves around it, so on screen it follows at once. A little of
/// each movement also sets it swinging. That part is a sum of standing waves,
/// each with its own speed, that die out. The shader draws the same formula.
class WaterPhysics {
  static const int modeCount = 4;

  // Slower than a phone-sized tank (about 20 rad/s), which looks like jitter.
  static const double _baseFrequency = 6.5;

  /// Rise across the full width, positive when the left side is higher.
  double slope = 0;

  /// Wave heights, as fractions of the width.
  final List<double> modes = List.filled(modeCount, 0);
  final List<double> _speeds = List.filled(modeCount, 0);

  /// Water level shown, 0 to 1. It eases to its target so a reset drains.
  double level = 0;

  /// How much of a tilt turns into swinging instead of being followed.
  static const double _slosh = 0.22;

  /// Moves the resting plane.
  void tiltTo(double target) {
    final change = (target - slope) * _slosh;
    slope = target;
    for (int n = 1; n <= modeCount; n += 2) {
      modes[n - 1] -= change * 4 / (n * n * math.pi * math.pi);
    }
  }

  /// A knock, such as a flip: throws the water sideways and up.
  void splash(double strength) {
    _speeds[0] += strength;
    _speeds[1] -= strength * 0.8;
    _speeds[2] += strength * 0.5;
  }

  void update(double dt, double targetLevel) {
    level += (targetLevel - level) * (1 - math.exp(-dt * 7));
    for (int i = 0; i < modeCount; i++) {
      final n = i + 1;
      final frequency = _baseFrequency * math.sqrt(n);
      final damping = 1.1 + 0.6 * i;
      // Exact solution of a damped spring, so any frame rate gives the same
      // motion and a long frame cannot blow up.
      final swing = math.sqrt(frequency * frequency - damping * damping);
      final x = modes[i];
      final b = (_speeds[i] + damping * x) / swing;
      final decay = math.exp(-damping * dt);
      final c = math.cos(swing * dt), s = math.sin(swing * dt);
      final next = decay * (x * c + b * s);
      _speeds[i] = decay * swing * (b * c - x * s) - damping * next;
      modes[i] = next;
    }
  }

  /// Jumps straight to rest, for reduced motion.
  void settle(double target, double targetLevel) {
    slope = target;
    level = targetLevel;
    modes.fillRange(0, modeCount, 0);
    _speeds.fillRange(0, modeCount, 0);
  }

  bool isSettled(double targetLevel) {
    if ((targetLevel - level).abs() > 0.001) return false;
    for (int i = 0; i < modeCount; i++) {
      if (modes[i].abs() > 0.0015 || _speeds[i].abs() > 0.008) return false;
    }
    return true;
  }

  /// Surface height at [u] (0 left, 1 right), relative to the water level.
  double heightAt(double u) {
    double h = -slope * (u - 0.5);
    for (int i = 0; i < modeCount; i++) {
      h += modes[i] * math.cos((i + 1) * math.pi * u);
    }
    return h;
  }
}
