import 'dart:math' as math;

/// Tells when the phone is turned over, from the accelerometer's y axis
/// (about 9.8 when upright, -9.8 when upside down).
class FlipDetector {
  bool isUpsideDown = false;

  /// Returns true when this reading completes a flip. The two thresholds are
  /// far apart so a phone held near level does not flip back and forth.
  bool update(double y) {
    final flipped = isUpsideDown ? y > 1.0 : y < -4.0;
    if (flipped) isUpsideDown = !isUpsideDown;
    return flipped;
  }
}

/// The same for a tablet, which has no fixed way up: it is turned over when it
/// ends up opposite to how it was last held. A quarter turn, such as landscape
/// to portrait, only changes how it is held.
class TurnOverDetector {
  static const _settleTime = Duration(seconds: 2);

  (double, double)? _held;
  DateTime? _awaySince;

  /// [x] and [y] are raw sensor values, whichever way the screen is rotated.
  bool update(double x, double y, DateTime at) {
    final length = math.sqrt(x * x + y * y);
    if (length < 4) return false; // lying flat: no way up
    final up = (x / length, y / length);
    final held = _held ??= up;
    final match = up.$1 * held.$1 + up.$2 * held.$2; // cosine of the angle
    if (match > 0.5) {
      _awaySince = null;
      return false;
    }
    final since = _awaySince ??= at;
    final turnedOver = match < -0.7;
    if (turnedOver || at.difference(since) > _settleTime) {
      _held = up;
      _awaySince = null;
    }
    return turnedOver;
  }
}

/// Sensor axes are fixed to the device. This gives x and y as seen on a screen
/// rotated by [quarterTurns], in Android's sense (Surface.ROTATION_*).
(double, double) toScreenAxes(double x, double y, int quarterTurns) =>
    switch (quarterTurns % 4) {
      1 => (-y, x),
      2 => (-x, -y),
      3 => (y, -x),
      _ => (x, y),
    };
