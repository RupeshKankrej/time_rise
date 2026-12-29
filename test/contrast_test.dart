import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:time_flow/constants/app_colors.dart';
import 'package:time_flow/widgets/liquid_painter.dart';

const _size = Size(195, 422);

/// Luminance of every pixel, with the whole wall painted or bare.
Future<List<double>> _render(
  ui.FragmentProgram program,
  PoolColors colors, {
  required bool painted,
  required double level,
}) async {
  ui.Image image(void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    return recorder.endRecording().toImageSync(
      _size.width.toInt(),
      _size.height.toInt(),
    );
  }

  final digits = image((c) {
    if (painted) c.drawColor(Colors.white, BlendMode.src);
  });
  final water = Water()..physics.level = level;
  final frame = image(
    (c) => LiquidPainter(
      shader: program.fragmentShader(),
      digits: digits,
      water: water,
      colors: colors,
    ).paint(c, _size),
  );
  final bytes = (await frame.toByteData())!.buffer.asUint8List();
  double linear(int v) {
    final c = v / 255;
    return c <= 0.04045
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  return [
    for (int i = 0; i < bytes.length; i += 4)
      0.2126 * linear(bytes[i]) +
          0.7152 * linear(bytes[i + 1]) +
          0.0722 * linear(bytes[i + 2]),
  ];
}

void main() {
  // name: palette and accent. Wallpapers can give any accent.
  const blue = Color(0xFF007AFF);
  final cases = {
    for (final p in PoolPalette.values) p.label: (p, blue),
    'yellow wallpaper': (PoolPalette.system, const Color(0xFFFFEB3B)),
    'grey wallpaper': (PoolPalette.system, const Color(0xFF808080)),
    'dark red wallpaper': (PoolPalette.system, const Color(0xFF7A0010)),
  };

  testWidgets('digits stay readable, dry and under water', (tester) async {
    await tester.runAsync(() async {
      final program = await ui.FragmentProgram.fromAsset('shaders/liquid.frag');
      for (final MapEntry(key: name, value: (palette, accent))
          in cases.entries) {
        for (final brightness in Brightness.values) {
          final colors = palette.colors(brightness, accent: accent);
          for (final level in [0.0, 0.5, 1.0]) {
            final ink = await _render(
              program,
              colors,
              painted: true,
              level: level,
            );
            final wall = await _render(
              program,
              colors,
              painted: false,
              level: level,
            );
            // The part of the screen digits can be in.
            final from = (_size.width * _size.height * 0.12).toInt();
            final to = (_size.width * _size.height * 0.78).toInt();
            final ratios = [
              for (int i = from; i < to; i++)
                (math.max(ink[i], wall[i]) + 0.05) /
                    (math.min(ink[i], wall[i]) + 0.05),
            ]..sort();
            // 3:1 is the WCAG minimum for large text. Sparkles on the surface
            // may dip under it, so up to 5% of pixels can.
            final low = ratios[ratios.length ~/ 20];
            debugPrint(
              '$name ${brightness.name} $level: ${low.toStringAsFixed(1)}',
            );
            expect(low, greaterThan(3), reason: '$name $brightness $level');
          }
        }
      }
    });
  });
}
