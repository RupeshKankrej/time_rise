import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:time_flow/constants/app_colors.dart';
import 'package:time_flow/utils/flip_detector.dart';
import 'package:time_flow/utils/flow_timer.dart';
import 'package:time_flow/utils/form_factor.dart';
import 'package:time_flow/utils/settings.dart';
import 'package:time_flow/utils/system_bridge.dart';
import 'package:time_flow/utils/time_helper.dart';
import 'package:time_flow/widgets/duration_sheet.dart';
import 'package:time_flow/widgets/liquid_painter.dart';
import 'package:time_flow/widgets/pool_button.dart';
import 'package:time_flow/widgets/settings_sheet.dart';
import 'package:vibration/vibration.dart';

/// Android's "Remove animations" and iPhone's "Reduce Motion" arrive as two
/// different flags.
bool reduceMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    View.of(context).platformDispatcher.accessibilityFeatures.reduceMotion;

class TimerScreen extends StatefulWidget {
  const TimerScreen({
    super.key,
    required this.settings,
    required this.liquid,
    required this.upsideDown,
    this.accelerometer,
    this.now,
    this.vibrate = _vibrate,
  });

  final Settings settings;
  final ui.FragmentProgram liquid;
  final ValueNotifier<bool> upsideDown;

  /// Replaced in tests.
  final Stream<AccelerometerEvent>? accelerometer;
  final DateTime Function()? now;
  final Future<void> Function() vibrate;

  static Future<void> _vibrate() async {
    try {
      if (await Vibration.hasVibrator()) await Vibration.vibrate(duration: 500);
    } on MissingPluginException {
      // desktop
    }
  }

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> with WidgetsBindingObserver {
  static const _presetMinutes = [1, 3, 5, 10, 25, 45];

  // Once the surface is calm only slow light moves, so half the frames do.
  static const _calmDelay = Duration(milliseconds: 25);
  static const _stillDelay = Duration(milliseconds: 200);

  late final FlowTimer _timer = FlowTimer(now: widget.now)
    ..select(widget.settings.duration);
  final Water _water = Water();
  final FlipDetector _flip = FlipDetector();

  // Tablets rotate with the system, so there the two parts of a flip are
  // separate: turning it over restarts, and the picture is turned only if the
  // system does not do it.
  static const _systemTurnTime = Duration(milliseconds: 1200);
  bool _tablet = false;
  final TurnOverDetector _turnOver = TurnOverDetector();
  int _rotation = 0;
  DateTime? _rotationAsked;
  DateTime? _upsideDownSince;
  late final ui.FragmentShader _shader = widget.liquid.fragmentShader();

  StreamSubscription<AccelerometerEvent>? _sensor;
  bool _hasSensor = false;
  double _sensorSlope = 0;
  double? _dragSlope;

  int? _frame;
  Timer? _frameDelay;
  Duration? _lastFrame;

  List<String> _shown = const [];
  ui.Image? _digits;
  Object? _digitsKey;

  bool _reduceMotion = false;

  double get _targetSlope => _dragSlope ?? _sensorSlope;
  bool get _isRunning => _timer.phase == TimerPhase.running;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listenToSensor();
    _shown = _rows();
    _wake();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = reduceMotion(context);
    final size = MediaQuery.sizeOf(context);
    if (!size.isEmpty) {
      _tablet = isTabletSize(size);
      SystemChrome.setPreferredOrientations(
        _tablet ? DeviceOrientation.values : [DeviceOrientation.portraitUp],
      );
    }
    _wake();
  }

  @override
  void didChangeAccessibilityFeatures() =>
      setState(() => _reduceMotion = reduceMotion(context));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _listenToSensor();
      widget.settings.refreshSystemAccent();
      _wake();
    } else if (state == AppLifecycleState.paused) {
      _sensor?.cancel();
      _sensor = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_isRunning) SystemBridge.keepAwake(false);
    _sensor?.cancel();
    _frameDelay?.cancel();
    if (_frame case final id?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(id);
    }
    _digits?.dispose();
    _shader.dispose();
    _water.dispose();
    super.dispose();
  }

  // --- Motion sensor

  void _listenToSensor() {
    _sensor ??=
        (widget.accelerometer ??
                accelerometerEventStream(
                  samplingPeriod: SensorInterval.gameInterval,
                ))
            .listen(
              _onAccelerometer,
              onError: (Object _) {}, // no sensor: drag and buttons still work
            );
  }

  void _onAccelerometer(AccelerometerEvent event) {
    _hasSensor = true;
    if (_tablet) _askRotation(event.timestamp);
    var (x, y) = toScreenAxes(event.x, event.y, _tablet ? _rotation : 0);
    if (_tablet) {
      if (_turnOver.update(event.x, event.y, event.timestamp)) _onTurnedOver();
      _turnPicture(y, event.timestamp);
    } else if (_flip.update(y)) {
      _onFlip(_flip.isUpsideDown);
    }
    // The picture is turned when upside down, so left and right swap.
    if (widget.upsideDown.value) x = -x;
    // Real water lies level: the slope is x / y. Lying flat, y is near zero
    // and says nothing, hence the floor.
    _sensorSlope = (x / math.max(y.abs(), 5)).clamp(-0.6, 0.6);
    if ((_targetSlope - _water.physics.slope).abs() > 0.012) _wake();
  }

  /// The system does not announce half turns, so ask a few times a second.
  void _askRotation(DateTime now) {
    final asked = _rotationAsked;
    if (asked != null && now.difference(asked).inMilliseconds < 200) return;
    _rotationAsked = now;
    SystemBridge.rotation().then((turns) => _rotation = turns ?? 0);
  }

  void _turnPicture(double y, DateTime now) {
    final down = widget.upsideDown.value;
    if (y > 1) {
      _upsideDownSince = null;
      if (down) widget.upsideDown.value = false;
    } else if (y < -4 && !down) {
      final since = _upsideDownSince ??= now;
      if (now.difference(since) > _systemTurnTime) {
        widget.upsideDown.value = true;
      }
    }
  }

  void _onFlip(bool upsideDown) {
    widget.upsideDown.value = upsideDown;
    _onTurnedOver();
  }

  void _onTurnedOver() {
    widget.settings.markFlipHintSeen();
    HapticFeedback.mediumImpact();
    _restart();
  }

  // --- Timer actions

  void _change(void Function() action) {
    setState(action);
    _shown = _rows();
    SystemBridge.keepAwake(_isRunning);
    _wake();
  }

  void _restart() => _change(() {
    _timer
      ..reset()
      ..start();
    if (!_reduceMotion) _water.physics.splash(0.7);
  });

  void _start() => _change(() {
    _timer.start();
    if (!_reduceMotion) _water.physics.splash(0.25);
  });

  void _pause() => _change(_timer.pause);
  void _reset() => _change(_timer.reset);

  void _select(Duration duration) {
    widget.settings.duration = duration;
    _change(() => _timer.select(duration));
  }

  Future<void> _pickDuration() async {
    final picked = await showDurationSheet(context, _timer.selected);
    if (picked != null && mounted) _select(picked);
  }

  void _onFinished() {
    SystemBridge.keepAwake(false);
    SemanticsService.sendAnnouncement(
      View.of(context),
      'Time’s up',
      TextDirection.ltr,
    );
    widget.vibrate();
  }

  // --- Frames

  bool get _countsOvertime =>
      _timer.phase == TimerPhase.finished && widget.settings.countOvertime;

  List<String> _rows() {
    if (_countsOvertime) return TimeHelper.rows(_timer.overtime);
    if (_timer.phase == TimerPhase.finished) return const ['TIME', 'UP'];
    return TimeHelper.rows(TimeHelper.roundUp(_timer.remaining));
  }

  /// Asks for a frame unless one is on its way. Water never stands still, so
  /// this goes on while the app is on screen. The phone is kept awake only
  /// while the timer runs, so a forgotten timer still lets it lock.
  void _wake([Duration delay = Duration.zero]) {
    if (_frame != null) return;
    if (delay > Duration.zero) {
      _frameDelay ??= Timer(delay, () {
        _frameDelay = null;
        _wake();
      });
      return;
    }
    _frameDelay?.cancel();
    _frameDelay = null;
    _frame = SchedulerBinding.instance.scheduleFrameCallback(_onFrame);
  }

  void _onFrame(Duration now) {
    _frame = null;
    if (!mounted) return;
    final dt = _lastFrame == null
        ? 1 / 60
        : ((now - _lastFrame!).inMicroseconds / 1e6).clamp(0.0, 0.25);

    if (_timer.checkFinished()) _onFinished();
    final rows = _rows();
    final secondChanged = !listEquals(rows, _shown);
    if (secondChanged) setState(() => _shown = rows);

    final physics = _water.physics;
    final level = _timer.progress;
    bool calm;
    if (_reduceMotion) {
      physics.settle(0, level);
      _water.flow = 0;
      calm = true;
      if (secondChanged || !_isRunning) _water.changed();
    } else {
      final gap = _targetSlope - physics.slope;
      physics
        ..tiltTo(physics.slope + gap * (1 - math.exp(-dt * 14)))
        ..update(dt, level);
      calm = gap.abs() < 0.012 && physics.isSettled(level);
      _water.flow = 1;
      _water.time += dt;
      _water.changed();
    }

    if (_isRunning || _countsOvertime || !_reduceMotion) {
      _lastFrame = now;
      _wake(
        _reduceMotion
            ? _stillDelay
            : calm
            ? _calmDelay
            : Duration.zero,
      );
    } else {
      _lastFrame = null;
    }
  }

  // --- Layout

  ui.Image _digitsFor(Size size, Rect area, double pixelRatio) {
    final key = (_shown.join(':'), size, area, pixelRatio);
    if (key != _digitsKey) {
      _digits?.dispose();
      _digits = renderDigits(
        rows: _shown,
        size: size,
        area: area,
        pixelRatio: pixelRatio,
      );
      _digitsKey = key;
    }
    return _digits!;
  }

  String get _timeLabel => switch (_timer.phase) {
    TimerPhase.finished =>
      _countsOvertime
          ? 'Time’s up. Over by ${TimeHelper.spoken(_timer.overtime)}'
          : 'Time’s up',
    TimerPhase.idle => TimeHelper.spoken(_timer.selected),
    _ =>
      '${TimeHelper.spoken(TimeHelper.roundUp(_timer.remaining))} left'
          '${_isRunning ? '' : ', paused'}',
  };

  @override
  Widget build(BuildContext context) {
    final colors = widget.settings.colors(Theme.of(context).brightness);
    final media = MediaQuery.of(context);
    final phase = _timer.phase;
    // Turned over, the status bar is at the bottom of the tank.
    final statusBarWet =
        _timer.progress > (widget.upsideDown.value ? 0.05 : 0.95);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value:
          (colors.isDark || statusBarWet
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark)
              .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarContrastEnforced: false,
              ),
      child: Scaffold(
        backgroundColor: colors.wall,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            final side = size.width * 0.07;
            final area = Rect.fromLTRB(
              side,
              media.padding.top + 56,
              size.width - side,
              size.height -
                  media.padding.bottom -
                  (_tablet && !_showButtons ? 130 : 190),
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  excludeFromSemantics: true,
                  onHorizontalDragUpdate: _reduceMotion
                      ? null
                      : (d) {
                          final pull = (_dragSlope ?? _water.physics.slope);
                          _dragSlope = (pull - d.delta.dx / size.width * 1.4)
                              .clamp(-0.6, 0.6);
                          _wake();
                        },
                  onHorizontalDragEnd: (_) => _letGo(),
                  onHorizontalDragCancel: _letGo,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: LiquidPainter(
                        shader: _shader,
                        digits: _digitsFor(size, area, media.devicePixelRatio),
                        water: _water,
                        colors: colors,
                      ),
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: area,
                  child: Semantics(
                    button: true,
                    label: _timeLabel,
                    hint: 'Change the time',
                    onTap: _pickDuration,
                    child: GestureDetector(
                      excludeFromSemantics: true,
                      behavior: HitTestBehavior.translucent,
                      onTap: _pickDuration,
                    ),
                  ),
                ),
                SafeArea(
                  minimum: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  // Text shares this screen with the digits, so it grows only
                  // until it would cover them. The sheets grow in full.
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.5,
                    child: Column(
                      children: [
                        _top(colors, phase),
                        const Spacer(),
                        // Between the other controls when there is room.
                        if (!_presetsInRow) _presets(colors, phase),
                        const SizedBox(height: 20),
                        _controls(colors, phase),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _letGo() {
    _dragSlope = null;
    _wake();
  }

  Widget _top(PoolColors colors, TimerPhase phase) {
    final note = switch (phase) {
      TimerPhase.paused => 'Paused',
      TimerPhase.finished when _countsOvertime => 'Time’s up, over by',
      _ => null,
    };
    if (note != null) {
      return ExcludeSemantics(
        child: _Plaque(
          colors: colors,
          child: Text(note, style: _plaqueText(colors)),
        ),
      );
    }
    if (widget.settings.flipHintSeen || phase == TimerPhase.finished) {
      return const SizedBox.shrink();
    }
    return _Plaque(
      colors: colors,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.screen_rotation_rounded, color: colors.ink, size: 22),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'Turn your ${deviceName(context)} over to start. '
              'Turn it again to restart.',
              style: _plaqueText(colors),
            ),
          ),
          IconButton(
            tooltip: 'Got it',
            icon: Icon(Icons.close_rounded, color: colors.ink, size: 20),
            onPressed: () => setState(widget.settings.markFlipHintSeen),
          ),
        ],
      ),
    );
  }

  TextStyle _plaqueText(PoolColors colors) =>
      Theme.of(context).textTheme.titleSmall!.copyWith(color: colors.ink);

  /// Off by default: flipping is the control. A screen reader user cannot be
  /// expected to flip, and a paused timer must always offer a way on.
  bool get _showButtons =>
      widget.settings.showButtons ||
      _timer.phase == TimerPhase.paused ||
      MediaQuery.accessibleNavigationOf(context);

  bool get _presetsInRow => _tablet && !_showButtons;

  /// Tablets are read and tapped from further away.
  double get _controlScale => _tablet ? 1.3 : 1;

  Widget _presets(PoolColors colors, TimerPhase phase) {
    if (phase != TimerPhase.idle && phase != TimerPhase.finished) {
      return const SizedBox.shrink();
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 420 * _controlScale),
      child: Row(
        children: [
          for (final minutes in _presetMinutes)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _preset(colors, minutes),
              ),
            ),
        ],
      ),
    );
  }

  Widget _preset(PoolColors colors, int minutes) {
    final duration = Duration(minutes: minutes);
    final selected = _timer.selected == duration;
    final text = Theme.of(context).textTheme;
    final color = selected ? colors.wall : colors.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: TimeHelper.spoken(duration),
      excludeSemantics: true,
      onTap: () => _select(duration),
      child: Material(
        color: selected ? colors.ink : colors.wall.withValues(alpha: 0.88),
        shape: StadiumBorder(
          side: BorderSide(color: colors.ink.withValues(alpha: 0.35)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _select(duration),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: 52 * _controlScale),
            child: Center(
              widthFactor: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text.rich(
                  TextSpan(
                    text: '$minutes',
                    style: (_tablet ? text.titleLarge : text.titleMedium)!
                        .copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                    children: [
                      TextSpan(
                        text: '\nmin',
                        style: (_tablet ? text.labelLarge : text.labelSmall)!
                            .copyWith(color: color, height: 1.1),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls(PoolColors colors, TimerPhase phase) {
    final (icon, label, action) = switch (phase) {
      TimerPhase.idle => (Icons.play_arrow_rounded, 'Start', _start),
      TimerPhase.running => (Icons.pause_rounded, 'Pause', _pause),
      TimerPhase.paused => (Icons.play_arrow_rounded, 'Resume', _start),
      TimerPhase.finished => (Icons.replay_rounded, 'Start again', _restart),
    };
    final canReset =
        _showButtons &&
        (phase == TimerPhase.paused || phase == TimerPhase.finished);
    return Row(
      children: [
        Expanded(
          child: canReset
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size.square(52 * _controlScale),
                      foregroundColor: colors.ink,
                      backgroundColor: colors.wall.withValues(alpha: 0.88),
                      side: BorderSide(
                        color: colors.ink.withValues(alpha: 0.35),
                      ),
                    ),
                    onPressed: _reset,
                    child: const Text('Reset'),
                  ),
                )
              : const SizedBox(),
        ),
        if (_presetsInRow)
          Expanded(flex: 4, child: Center(child: _presets(colors, phase))),
        if (_showButtons)
          PoolButton(
            scale: _controlScale,
            icon: icon,
            label: label,
            colors: colors,
            onPressed: action,
            primary: true,
          ),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: PoolButton(
              scale: _controlScale,
              icon: Icons.tune_rounded,
              label: 'Settings',
              colors: colors,
              onPressed: _openSettings,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openSettings() async {
    await showSettingsSheet(
      context,
      widget.settings,
      onFlip: _hasSensor
          ? null
          : () => _onFlip(_flip.isUpsideDown = !_flip.isUpsideDown),
    );
    if (mounted) _change(() {}); // overtime may have been switched
  }
}

/// A small label set into the wall, readable over wall or water.
class _Plaque extends StatelessWidget {
  const _Plaque({required this.colors, required this.child});

  final PoolColors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.wall.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.ink.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: child,
      ),
    );
  }
}
