import 'package:flutter/material.dart';

/// Choices in settings. Each has three colours of its own: the wall, the water
/// near the surface and the water far down. [system] is made from the phone's
/// accent colour.
enum PoolPalette {
  system('System', null, null, null),
  lagoon('Lagoon', Color(0xFFF6E9D0), Color(0xFF10B5A6), Color(0xFF0B3F8F)),
  atlantic('Atlantic', Color(0xFFE3ECF9), Color(0xFF22B8E8), Color(0xFF2A2FA8)),
  sunset('Sunset', Color(0xFFFFE7D6), Color(0xFFFF6A2B), Color(0xFF8E1452)),
  absinthe('Absinthe', Color(0xFFEFF4D8), Color(0xFF5FB02E), Color(0xFF0B5A4A)),
  berry('Berry', Color(0xFFFCE4E2), Color(0xFFF0406A), Color(0xFF5A1270)),
  whisky('Whisky', Color(0xFFF8E8C8), Color(0xFFE08A10), Color(0xFF7A2408)),
  dusk('Dusk', Color(0xFFECE4FA), Color(0xFFA04BEF), Color(0xFF2A1C86)),
  ink('Ink', Color(0xFFE8ECF0), Color(0xFF5D7FA3), Color(0xFF101E33));

  const PoolPalette(this.label, this._wall, this._shallow, this._deep);

  final String label;
  final Color? _wall;
  final Color? _shallow;
  final Color? _deep;

  PoolColors colors(Brightness brightness, {required Color accent}) {
    // Water turns toward blue as it gets deeper.
    final hsl = HSLColor.fromColor(accent);
    final deeper = hsl
        .withHue((hsl.hue + 10) % 360)
        .withSaturation(hsl.saturation * 0.78)
        .toColor();
    return PoolColors._from(
      brightness,
      wall: _wall ?? accent,
      shallow: _shallow ?? accent,
      deep: _deep ?? deeper,
    );
  }
}

/// Everything the screen is drawn with.
class PoolColors {
  PoolColors._({
    required this.scheme,
    required this.wall,
    required this.ink,
    required this.wetInk,
    required this.shallow,
    required this.deep,
  });

  /// Each role has a fixed luminance, and the palette gives only hue and
  /// saturation, so contrast holds for any colours, even from a wallpaper.
  factory PoolColors._from(
    Brightness brightness, {
    required Color wall,
    required Color shallow,
    required Color deep,
  }) {
    final light = brightness == Brightness.light;
    return PoolColors._(
      scheme: ColorScheme.fromSeed(
        seedColor: shallow,
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      ),
      wall: light ? _tone(wall, 0.65, 0.85) : _tone(deep, 0.55, 0.013),
      ink: light ? _tone(deep, 0.6, 0.012) : _tone(wall, 0.7, 0.87),
      wetInk: _tone(shallow, 0.6, 0.95),
      shallow: _tone(shallow, 0.95, light ? 0.165 : 0.15),
      deep: _tone(deep, 1, light ? 0.042 : 0.028),
    );
  }

  static Color _tone(Color from, double saturation, double luminance) {
    final hsl = HSLColor.fromColor(from);
    double low = 0, high = 1;
    late Color color;
    for (int i = 0; i < 16; i++) {
      final middle = (low + high) / 2;
      color = hsl
          .withSaturation(hsl.saturation * saturation)
          .withLightness(middle)
          .toColor();
      if (color.computeLuminance() < luminance) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return color;
  }

  /// Material colours for sheets and buttons.
  final ColorScheme scheme;

  final Color wall;

  /// The painted digits, and the same paint where water covers it.
  final Color ink;
  final Color wetInk;

  /// The water near the surface and far down.
  final Color shallow;
  final Color deep;

  bool get isDark => scheme.brightness == Brightness.dark;
}
