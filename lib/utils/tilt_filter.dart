import 'dart:math' as math;

/// Turns shaky sensor readings into the tilt the water follows.
///
/// Movement within [deadZone] of the current tilt is taken for a trembling hand
/// and ignored. Beyond it the tilt follows. What is left inside the zone fades
/// slowly, so water at rest still ends up truly level.
class TiltFilter {
  /// As a slope: about 3.5 degrees either way.
  static const double deadZone = 0.06;

  static const double _smoothTime = 0.12; // seconds, takes out quick knocks
  static const double _levelTime = 2;

  double _smooth = 0;
  double _tilt = 0;
  DateTime? _last;

  double update(double reading, DateTime at) {
    final last = _last;
    _last = at;
    if (last == null) return _smooth = _tilt = reading;
    final dt = (at.difference(last).inMicroseconds / 1e6).clamp(0.0, 0.2);
    _smooth += (reading - _smooth) * (1 - math.exp(-dt / _smoothTime));
    _tilt = _tilt.clamp(_smooth - deadZone, _smooth + deadZone);
    return _tilt += (_smooth - _tilt) * (1 - math.exp(-dt / _levelTime));
  }
}
