import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:time_flow/constants/app_colors.dart';
import 'package:time_flow/utils/system_bridge.dart';

/// What the app remembers between launches.
class Settings extends ChangeNotifier {
  Settings._(this._prefs);

  static Future<Settings> load() async {
    final settings = Settings._(await SharedPreferences.getInstance());
    await settings.refreshSystemAccent();
    return settings;
  }

  final SharedPreferences _prefs;
  // iPhone apps cannot read the wallpaper, so its system palette is system blue.
  Color _systemAccent = CupertinoColors.systemBlue.color;

  PoolPalette get palette =>
      PoolPalette.values.asNameMap()[_prefs.getString('palette')] ??
      PoolPalette.system;
  set palette(PoolPalette value) =>
      _save(_prefs.setString('palette', value.name));

  bool get countOvertime => _prefs.getBool('countOvertime') ?? false;
  set countOvertime(bool value) =>
      _save(_prefs.setBool('countOvertime', value));

  bool get showButtons => _prefs.getBool('showButtons') ?? false;
  set showButtons(bool value) => _save(_prefs.setBool('showButtons', value));

  bool get flipHintSeen => _prefs.getBool('flipHintSeen') ?? false;
  void markFlipHintSeen() {
    if (!flipHintSeen) _save(_prefs.setBool('flipHintSeen', true));
  }

  Duration get duration => Duration(seconds: _prefs.getInt('seconds') ?? 60);
  set duration(Duration value) =>
      _save(_prefs.setInt('seconds', value.inSeconds));

  // The value is readable at once; writing to disk finishes later.
  void _save(Future<bool> write) => notifyListeners();

  /// The wallpaper can change while the app is in the background.
  Future<void> refreshSystemAccent() async {
    final accent = await SystemBridge.accent();
    if (accent == null) return;
    // Android mutes wallpaper colours, which makes grey water. Bring the hue
    // back, unless the wallpaper really is grey.
    final hsl = HSLColor.fromColor(Color(accent));
    final color = hsl.saturation < 0.1
        ? Color(accent)
        : hsl.withSaturation(math.max(hsl.saturation, 0.65)).toColor();
    if (color == _systemAccent) return;
    _systemAccent = color;
    notifyListeners();
  }

  Color seedFor(PoolPalette palette) => palette.seed ?? _systemAccent;

  PoolColors colors(Brightness brightness) =>
      PoolColors.from(seedFor(palette), brightness);
}
