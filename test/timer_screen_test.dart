import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:time_flow/constants/app_colors.dart';
import 'package:time_flow/screens/timer_screen.dart';
import 'package:time_flow/utils/settings.dart';
import 'package:time_flow/widgets/liquid_painter.dart';

void main() {
  late StreamController<AccelerometerEvent> phone;
  late ValueNotifier<bool> upsideDown;
  late DateTime now;
  late Settings settings;
  int vibrations = 0;

  const hint = 'Turn your phone over to start. Turn it again to restart.';

  Future<void> open(
    WidgetTester tester, {
    Map<String, Object> saved = const {'showButtons': true},
    MediaQueryData? media,
    Size size = const Size(390, 844),
    int Function()? rotation,
  }) async {
    SharedPreferences.setMockInitialValues(saved);
    phone = StreamController.broadcast();
    upsideDown = ValueNotifier(false);
    now = DateTime(2026);
    vibrations = 0;
    // Left unanswered, a platform call never completes in a widget test.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('time_flow/system'),
      (call) async => call.method == 'rotation' ? rotation?.call() : null,
    );
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final liquid = (await tester.runAsync(
      () => ui.FragmentProgram.fromAsset('shaders/liquid.frag'),
    ))!;
    settings = await Settings.load();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => media == null
            ? child!
            : MediaQuery(
                data: media.copyWith(size: const Size(390, 844)),
                child: child!,
              ),
        home: TimerScreen(
          settings: settings,
          liquid: liquid,
          upsideDown: upsideDown,
          accelerometer: phone.stream,
          now: () => now,
          vibrate: () async => vibrations++,
        ),
      ),
    );
  }

  Future<void> pass(WidgetTester tester, Duration duration) async {
    now = now.add(duration);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> tilt(WidgetTester tester, double x, double y) async {
    phone.add(AccelerometerEvent(x, y, 0, now));
    await tester.pump();
    await tester.pump();
  }

  // Water never stops moving, so pumpAndSettle would wait for ever.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> close(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('start, pause, resume, reset', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    expect(find.bySemanticsLabel('1 minute'), findsWidgets);

    await tester.tap(find.bySemanticsLabel('Start'));
    await pass(tester, const Duration(seconds: 10));
    expect(find.bySemanticsLabel('50 seconds left'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Pause'));
    await pass(tester, const Duration(minutes: 5));
    expect(find.bySemanticsLabel('50 seconds left, paused'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Resume'));
    await pass(tester, const Duration(seconds: 5));
    expect(find.bySemanticsLabel('45 seconds left'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Pause'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Reset'));
    await tester.pump();
    expect(find.bySemanticsLabel('Start'), findsOneWidget);
    await close(tester);
    semantics.dispose();
  });

  testWidgets('each flip restarts the timer and puts the hint away', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    expect(find.text(hint), findsOneWidget);

    await tilt(tester, 0, -9.8);
    expect(upsideDown.value, isTrue);
    expect(find.text(hint), findsNothing);
    await pass(tester, const Duration(seconds: 20));
    expect(find.bySemanticsLabel('40 seconds left'), findsOneWidget);

    await tilt(tester, 0, 9.8);
    expect(upsideDown.value, isFalse);
    expect(find.bySemanticsLabel('1 minute left'), findsOneWidget);
    await close(tester);
    semantics.dispose();
  });

  testWidgets('vibrates once at zero and waits', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    await tester.tap(find.bySemanticsLabel('Start'));
    await pass(tester, const Duration(seconds: 61));
    await pass(tester, const Duration(seconds: 30));
    expect(vibrations, 1);
    expect(find.bySemanticsLabel('Time’s up'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isTrue); // water still moves

    await tester.tap(find.bySemanticsLabel('Start again'));
    await tester.pump();
    expect(find.bySemanticsLabel('1 minute left'), findsOneWidget);
    await close(tester);
    semantics.dispose();
  });

  testWidgets('play and pause are hidden unless asked for or needed', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester, saved: {});
    expect(find.bySemanticsLabel('Start'), findsNothing);
    await tilt(tester, 0, -9.8);
    expect(find.bySemanticsLabel('1 minute left'), findsOneWidget);
    expect(find.bySemanticsLabel('Pause'), findsNothing);
    settings.showButtons = true;
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await settle(tester);
    await tester.tap(find.byTooltip('Close'));
    await settle(tester);
    expect(find.bySemanticsLabel('Pause'), findsOneWidget);
    await close(tester);

    await open(
      tester,
      saved: {},
      media: const MediaQueryData(accessibleNavigation: true),
    );
    expect(find.bySemanticsLabel('Start'), findsOneWidget);
    await close(tester);
    semantics.dispose();
  });

  testWidgets('counts overtime when asked to', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, saved: {'countOvertime': true, 'showButtons': true});
    await tester.tap(find.bySemanticsLabel('Start'));
    await pass(tester, const Duration(seconds: 60));
    await pass(tester, const Duration(seconds: 75));
    expect(
      find.bySemanticsLabel('Time’s up. Over by 1 minute 15 seconds'),
      findsOneWidget,
    );
    await close(tester);
    semantics.dispose();
  });

  testWidgets('presets and settings are remembered', (tester) async {
    await open(tester, saved: {'flipHintSeen': true});
    expect(find.text(hint), findsNothing);
    expect(find.textContaining('min'), findsNothing); // not on the main screen
    await tester.tapAt(const Offset(195, 300));
    await settle(tester);
    await tester.tap(find.text('25 min'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Set time'));
    await settle(tester);
    expect(settings.duration, const Duration(minutes: 25));

    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Whisky'));
    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    final reloaded = await Settings.load();
    expect(reloaded.showButtons, isFalse);
    expect(reloaded.palette, PoolPalette.whisky);
    expect(reloaded.countOvertime, isTrue);
    await close(tester);
  });

  testWidgets('opening the time picker leaves a running timer alone', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    await tester.tap(find.bySemanticsLabel('Start'));
    await pass(tester, const Duration(seconds: 10));
    await tester.tapAt(const Offset(195, 300));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Set the time'), findsOneWidget);
    await tester.tapAt(const Offset(195, 20)); // dismiss
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Set the time'), findsNothing);
    expect(find.bySemanticsLabel('50 seconds left'), findsOneWidget);
    await close(tester);
    semantics.dispose();
  });

  testWidgets('sets an exact time by typing or stepping', (tester) async {
    await open(tester);
    await tester.tapAt(const Offset(195, 300));
    await settle(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), '0');
    await tester.pump();
    final set = find.widgetWithText(FilledButton, 'Set time');
    expect(tester.widget<FilledButton>(set).onPressed, isNull); // zero
    await tester.enterText(fields.at(1), '90');
    await tester.tap(find.byTooltip('Seconds down'));
    await tester.pump();
    await tester.tap(set);
    await settle(tester);
    expect(settings.duration, const Duration(minutes: 90, seconds: 59));
    await close(tester);
  });

  testWidgets('fits a narrow phone', (tester) async {
    await open(tester);
    tester.view.physicalSize = const Size(320, 568);
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('a tablet turned over restarts once, however it rotates', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var rotation = 1; // landscape: gravity is on the sensor's x axis
    await open(
      tester,
      saved: {},
      size: const Size(1292, 914),
      rotation: () => rotation,
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Turn your tablet over'), findsOneWidget);
    final settingsButton = tester.getRect(find.byIcon(Icons.tune_rounded));
    expect(settingsButton.right, greaterThan(1292 - 60)); // in the corner
    Future<void> feel(double x, double y) async {
      now = now.add(const Duration(milliseconds: 300));
      await tilt(tester, x, y);
    }

    await feel(9.8, 0);
    await feel(9.8, 0);
    expect(find.bySemanticsLabel('1 minute'), findsWidgets);

    // Turned over; the system turns the picture shortly after.
    await feel(-9.8, 0);
    expect(find.bySemanticsLabel('1 minute left'), findsOneWidget);
    rotation = 3;
    for (int i = 0; i < 20; i++) {
      await feel(-9.8, 0);
    }
    expect(upsideDown.value, isFalse);
    expect(find.bySemanticsLabel('54 seconds left'), findsOneWidget);

    // Turned over with the system's rotation locked: the app turns it.
    for (int i = 0; i < 20; i++) {
      await feel(9.8, 0);
    }
    expect(upsideDown.value, isTrue);
    expect(find.bySemanticsLabel('55 seconds left'), findsOneWidget);
    await close(tester);
    semantics.dispose();
  });

  testWidgets('tablet portrait and settings lay out cleanly', (tester) async {
    await open(tester, size: const Size(914, 1292));
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await settle(tester);
    expect(find.text('Settings'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('largest text and reduced motion lay out cleanly', (
    tester,
  ) async {
    await open(
      tester,
      media: const MediaQueryData(
        textScaler: TextScaler.linear(3.1),
        disableAnimations: true,
        padding: EdgeInsets.only(top: 59, bottom: 34),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(195, 400));
    await tester.pumpAndSettle();
    expect(find.text('Set the time'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('iPhone Reduce Motion keeps the water still', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester);
    final water = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<LiquidPainter>()
        .single
        .water;
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tilt(tester, 5, 8);
    final before = water.time;
    await pass(tester, const Duration(seconds: 30));
    expect(water.time, before);
    expect(water.physics.slope, 0);
    expect(water.physics.level, closeTo(0.5, 0.01));
    await close(tester);
  });
}
