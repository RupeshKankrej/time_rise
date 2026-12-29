import 'package:flutter/services.dart';

/// The few things Flutter has no API for.
class SystemBridge {
  static const _channel = MethodChannel('time_flow/system');

  /// Stops the phone locking itself, so a timer on a desk can finish.
  static Future<void> keepAwake(bool on) => _call('keepAwake', on);

  /// The system accent colour, or null where the system does not share one.
  static Future<int?> accent() => _call<int>('accent');

  /// How far the screen is rotated from the sensor's axes, in quarter turns.
  static Future<int?> rotation() => _call<int>('rotation');

  static Future<T?> _call<T>(String method, [Object? argument]) async {
    try {
      return await _channel.invokeMethod<T>(method, argument);
    } on MissingPluginException {
      return null; // desktop, web and tests
    } on PlatformException {
      return null;
    }
  }
}
