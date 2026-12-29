import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:time_flow/constants/app_colors.dart';
import 'package:time_flow/utils/water_physics.dart';

/// What changes from frame to frame. Painting listens to this directly, so a
/// frame repaints the water without rebuilding any widget.
class Water extends ChangeNotifier {
  final WaterPhysics physics = WaterPhysics();

  /// Seconds of ripple so far, and how strong it is: 0 for reduced motion.
  double time = 8;
  double flow = 1;

  void changed() => notifyListeners();
}

/// The grid the digits stand on: about 32 px, in whole steps across any screen.
double gridUnit(double width) => width / (width / 32.5).round();

class LiquidPainter extends CustomPainter {
  LiquidPainter({
    required this.shader,
    required this.digits,
    required this.water,
    required this.colors,
  }) : super(repaint: water);

  final ui.FragmentShader shader;
  final ui.Image digits;
  final Water water;
  final PoolColors colors;

  /// The resting surface in px from the top: just outside the screen at both
  /// ends, so it is dry at the start and full to the top when time is up.
  static double surfaceY(double height, double level) =>
      ui.lerpDouble(height + 8, -8, level)!;

  @override
  void paint(Canvas canvas, Size size) {
    final physics = water.physics;
    final level = physics.level;
    int i = 0;
    void put(double v) => shader.setFloat(i++, v);
    void putColor(Color c) {
      put(c.r);
      put(c.g);
      put(c.b);
    }

    put(size.width);
    put(size.height);
    put(water.time);
    put(water.flow);
    put(surfaceY(size.height, level));
    // Waves fade out at both ends: a few drops have nothing to slosh with, and
    // a full tank has no room to.
    final body = math.min(level / 0.06, (1 - level) / 0.04).clamp(0.0, 1.0);
    put(physics.slope * body);
    for (final mode in physics.modes) {
      put(mode * body);
    }
    put(colors.isDark ? 1 : 0);
    putColor(colors.wall);
    putColor(colors.ink);
    putColor(colors.wetInk);
    putColor(colors.shallow);
    putColor(colors.deep);
    shader.setImageSampler(0, digits, filterQuality: FilterQuality.low);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(LiquidPainter old) =>
      old.digits != digits || old.colors != colors;
}

/// Draws [rows] as large as [area] allows, standing on the grid lines: one above
/// the other, or on one line with colons when the area is wide. Only the alpha
/// is used: the shader does the painting.
ui.Image renderDigits({
  required List<String> rows,
  required Size size,
  required Rect area,
  required double pixelRatio,
}) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(pixelRatio);
  final unit = gridUnit(size.width);
  final wide = area.width > area.height;
  final isTime = int.tryParse(rows.first) != null;
  final lines = !wide ? rows : [isTime ? rows.join(':') : rows.join(' ')];

  // Digits get equal cells so the time does not shift as it counts.
  final digits = lines.first.replaceAll(':', '').length;
  final colons = lines.first.length - digits;
  const colonWidth = 0.42; // of a digit
  final cell = area.width / (digits + colons * colonWidth);

  // Tall digits suit one line, but only so tall before they look squeezed.
  final tallest = isTime ? cell * (wide ? 1.6 : 1.17) : area.height;
  final lineUnits =
      (math.min(
        tallest / unit,
        area.height / lines.length / unit - 1,
      )).floor().clamp(2, 100) +
      1;
  final capHeight = (lineUnits - 1) * unit;
  // Whole block centred, then moved onto the nearest grid line.
  final blockHeight = (lineUnits * lines.length - 1) * unit;
  final top = ((area.center.dy - blockHeight / 2) / unit).round() * unit;

  for (int line = 0; line < lines.length; line++) {
    final baseline = top + line * lineUnits * unit + capHeight;
    double x = area.left;
    for (final text in isTime ? lines[line].split('') : [lines[line]]) {
      final width = !isTime
          ? area.width
          : text == ':'
          ? cell * colonWidth
          : cell;
      if (text == ':') {
        final dot = cell * 0.2;
        for (final height in [0.26, 0.74]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(x + width / 2, baseline - capHeight * height),
                width: dot,
                height: dot,
              ),
              Radius.circular(dot * 0.2),
            ),
            Paint()..color = const Color(0xFFFFFFFF),
          );
        }
        x += width;
        continue;
      }
      final painter = _fit(text, capHeight, isTime ? cell : width, isTime);
      painter.paint(
        canvas,
        Offset(
          x + (width - painter.width) / 2,
          // Words on one line come out lower than digits, so centre them.
          (wide && !isTime
                  ? area.center.dy + _capHeight(painter) / 2
                  : baseline) -
              painter.computeDistanceToActualBaseline(TextBaseline.alphabetic),
        ),
      );
      painter.dispose();
      x += width;
    }
  }
  final picture = recorder.endRecording();
  final image = picture.toImageSync(
    (size.width * pixelRatio).round(),
    (size.height * pixelRatio).round(),
  );
  picture.dispose();
  return image;
}

const _capRatio = 0.675; // cap height of Anybody, in ems

double _capHeight(TextPainter painter) =>
    painter.text!.style!.fontSize! * _capRatio;

/// Sets the font's own width axis so the text fills [width].
TextPainter _fit(String text, double capHeight, double width, bool digit) {
  double fontSize = capHeight / _capRatio;
  TextPainter lay(String s, double axis) => TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        color: const Color(0xFFFFFFFF),
        fontFamily: 'Anybody',
        fontSize: fontSize,
        fontVariations: [
          ui.FontVariation('wght', digit ? 850 : 650),
          ui.FontVariation('wdth', axis),
        ],
      ),
    ),
    textDirection: TextDirection.ltr,
    // The digits already fill the screen; the text size setting applies to
    // everything else.
    textScaler: TextScaler.noScaling,
  )..layout();

  double measure(double axis) {
    final p = lay(digit ? '0' : text, axis);
    final w = p.width;
    p.dispose();
    return w;
  }

  // Words get smaller rather than squeezed: narrow letters blur under water.
  final tightest = digit ? 50.0 : 85.0;
  double narrow = measure(tightest), wide = measure(150);
  if (narrow > width) {
    fontSize *= width / narrow; // too long even so
    (narrow, wide) = (measure(tightest), measure(150));
  }
  final axis =
      (tightest + (150 - tightest) * (width * 0.98 - narrow) / (wide - narrow))
          .clamp(tightest, 150.0);
  return lay(text, axis);
}
