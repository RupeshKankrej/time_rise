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
