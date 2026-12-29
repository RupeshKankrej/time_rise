import 'package:flutter/material.dart';

/// Choices in settings. [system] follows the phone.
enum PoolPalette {
  system('System', null),
  pool('Pool', Color(0xFF12B5D0)),
  tea('Tea', Color(0xFFE07A1F)),
  lime('Lime', Color(0xFF63B32E)),
  rose('Rose', Color(0xFFE8477C)),
  grape('Grape', Color(0xFF8456EC));

  const PoolPalette(this.label, this.seed);

  final String label;
  final Color? seed;
}

/// Everything the screen is drawn with, made from one colour.
class PoolColors {
  PoolColors._({
    required this.scheme,
    required this.wall,
    required this.ink,
    required this.shallow,
    required this.deep,
  });

  /// Each role has a fixed luminance and only the hue changes, so contrast
  /// holds for any seed, including one that comes from a wallpaper.
  factory PoolColors.from(Color seed, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    final hsl = HSLColor.fromColor(seed);
    Color tone(double saturation, double luminance) {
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

    return brightness == Brightness.light
        ? PoolColors._(
            scheme: scheme,
            wall: tone(0.3, 0.88),
            ink: tone(0.45, 0.008),
            shallow: tone(1, 0.62),
            deep: tone(0.95, 0.32),
          )
        : PoolColors._(
            scheme: scheme,
            wall: tone(0.35, 0.02),
            ink: tone(0.6, 0.88),
            shallow: tone(0.9, 0.36),
            deep: tone(0.75, 0.16),
          );
  }

  /// Material colours for sheets and buttons.
  final ColorScheme scheme;

  final Color wall;
  final Color ink;

  /// Light scattered near the surface, and what is left of it further down.
  final Color shallow;
  final Color deep;

  bool get isDark => scheme.brightness == Brightness.dark;
}
