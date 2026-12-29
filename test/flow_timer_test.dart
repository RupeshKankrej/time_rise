import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:time_flow/utils/flip_detector.dart';
import 'package:time_flow/utils/flow_timer.dart';
import 'package:time_flow/utils/tilt_filter.dart';
import 'package:time_flow/utils/water_physics.dart';

void main() {
  group('FlowTimer', () {
    late DateTime now;
    late FlowTimer timer;
    void pass(Duration d) => now = now.add(d);

    setUp(() {
      now = DateTime(2026);
      timer = FlowTimer(now: () => now)..select(const Duration(minutes: 1));
    });

    test('follows the clock however rarely it is asked', () {
      timer.start();
      pass(const Duration(seconds: 20, milliseconds: 7)); // one long hitch
      expect(timer.remaining, const Duration(seconds: 39, milliseconds: 993));
      expect(timer.progress, closeTo(1 / 3, 0.001));
    });

    test('pause holds the time, start continues it', () {
      timer.start();
      pass(const Duration(seconds: 10));
      timer.pause();
      pass(const Duration(hours: 1));
      expect(timer.phase, TimerPhase.paused);
      expect(timer.remaining, const Duration(seconds: 50));
      timer.start();
      pass(const Duration(seconds: 5));
      expect(timer.remaining, const Duration(seconds: 45));
    });

    test('finishes once, then counts overtime', () {
      timer.start();
      pass(const Duration(seconds: 59, milliseconds: 999));
      expect(timer.checkFinished(), isFalse);
      pass(const Duration(seconds: 8, milliseconds: 1));
      expect(timer.checkFinished(), isTrue);
      expect(timer.checkFinished(), isFalse);
      expect(timer.phase, TimerPhase.finished);
      expect(timer.progress, 1);
      expect(timer.overtime, const Duration(seconds: 8));
    });

    test('start after the end begins a full run', () {
      timer.start();
      pass(const Duration(minutes: 2));
      timer.checkFinished();
      timer.start();
      expect(timer.phase, TimerPhase.running);
      expect(timer.remaining, const Duration(minutes: 1));
    });

    test('reset returns to the chosen time, zero is not a choice', () {
      timer.start();
      pass(const Duration(seconds: 10));
      timer.reset();
      expect(timer.phase, TimerPhase.idle);
      timer.select(Duration.zero);
      expect(timer.remaining, const Duration(minutes: 1));
    });

    test('a clock set back does not add time', () {
      timer.start();
      pass(const Duration(minutes: -5));
      expect(timer.remaining, const Duration(minutes: 1));
    });
  });

  test('FlipDetector fires once per flip and ignores the zone between', () {
    final flip = FlipDetector();
    expect([9.8, 0.0, -3.9].map(flip.update), everyElement(isFalse));
    expect(flip.update(-4.1), isTrue);
    expect(flip.isUpsideDown, isTrue);
    expect([-9.8, -4.0, 0.0, 1.0].map(flip.update), everyElement(isFalse));
    expect(flip.update(1.1), isTrue);
    expect(flip.isUpsideDown, isFalse);
  });

  test('TurnOverDetector: half turns count, quarter turns do not', () {
    final turn = TurnOverDetector();
    var at = DateTime(2026);
    bool feel(double x, double y, [int ms = 20]) {
      at = at.add(Duration(milliseconds: ms));
      return turn.update(x, y, at);
    }

    expect(feel(9.8, 0), isFalse); // held in landscape
    expect(feel(0, 0.5), isFalse); // passes flat
    expect(feel(-9.8, 0), isTrue); // turned over
    expect(feel(-9.8, 0, 5000), isFalse);

    expect(feel(0, 9.8), isFalse); // to portrait, and rests there
    expect(feel(0, 9.8, 2500), isFalse);
    expect(feel(-9.8, 0, 1000), isFalse); // back to landscape is no flip
    expect(feel(0, 9.8, 100), isFalse);
    expect(feel(0, -9.8, 100), isTrue); // over, from portrait
  });

  test('toScreenAxes keeps gravity pointing down the screen', () {
    // The sensor reading when the tablet is upright in each rotation.
    expect(toScreenAxes(0, 9.8, 0), (0, 9.8));
    expect(toScreenAxes(9.8, 0, 1), (0, 9.8));
    expect(toScreenAxes(0, -9.8, 2), (0, 9.8));
    expect(toScreenAxes(-9.8, 0, 3), (0, 9.8));
  });

  group('TiltFilter', () {
    // Readings 50 times a second, as on a phone. Returns every tilt given.
    List<double> feel(TiltFilter filter, int count, double Function(double) f) {
      return [
        for (int i = 0; i < count; i++)
          filter.update(
            f(i / 50),
            DateTime(2026).add(Duration(milliseconds: i * 20)),
          ),
      ];
    }

    test('a trembling hand does not move the water', () {
      // 5 and 9 shakes a second, up to 8 degrees, around a held tilt.
      final tilts = feel(
        TiltFilter()..update(0.2, DateTime(2025, 12, 31, 23, 59, 59)),
        500,
        (t) => 0.2 + 0.09 * sin(2 * pi * 5 * t) + 0.05 * sin(2 * pi * 9 * t),
      );
      expect(tilts.reduce(max) - tilts.reduce(min), lessThan(0.02));
    });

    test('a real tilt is followed quickly, then exactly', () {
      final tilts = feel(
        TiltFilter()..update(0, DateTime(2025, 12, 31, 23, 59, 59)),
        500,
        (t) => 0.4,
      );
      expect(tilts[20], greaterThan(0.3)); // after 0.4 s
      expect(tilts.last, closeTo(0.4, 0.002));
    });
  });

  group('WaterPhysics', () {
    test('stays level with the ground, with a little swing', () {
      final water = WaterPhysics()..tiltTo(0.4);
      expect(water.heightAt(0.5).abs(), lessThan(0.001));
      expect(water.heightAt(0), inInclusiveRange(0.14, 0.2)); // level is 0.2
      double highest = 0;
      for (int i = 0; i < 60 * 6; i++) {
        water.update(1 / 60, 0);
        highest = max(highest, water.heightAt(0));
      }
      expect(highest, inInclusiveRange(0.2, 0.25)); // no wild overshoot
      expect(water.isSettled(0), isTrue);
      expect(water.heightAt(0), closeTo(0.2, 0.003));
    });

    test('moves the same at any frame rate', () {
      final fast = WaterPhysics()..splash(1);
      final slow = WaterPhysics()..splash(1);
      for (int i = 0; i < 120; i++) {
        fast.update(1 / 120, 0.5);
      }
      for (int i = 0; i < 10; i++) {
        slow.update(1 / 10, 0.5);
      }
      expect(slow.level, closeTo(fast.level, 1e-9));
      expect(slow.heightAt(0.2), closeTo(fast.heightAt(0.2), 1e-9));
    });
  });
}
