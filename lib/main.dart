import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:time_flow/screens/timer_screen.dart';
import 'package:time_flow/utils/form_factor.dart';
import 'package:time_flow/utils/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Phones stay upright and the app turns itself. Tablets rotate freely; the
  // screen sets this again once its size is certain.
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  if (!isTabletSize(view.physicalSize / view.devicePixelRatio)) {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final (settings, liquid) = await (
    Settings.load(),
    ui.FragmentProgram.fromAsset('shaders/liquid.frag'),
  ).wait;
  runApp(WaterTimerApp(settings: settings, liquid: liquid));
}

class WaterTimerApp extends StatefulWidget {
  const WaterTimerApp({
    super.key,
    required this.settings,
    required this.liquid,
  });

  final Settings settings;
  final ui.FragmentProgram liquid;

  @override
  State<WaterTimerApp> createState() => _WaterTimerAppState();
}

class _WaterTimerAppState extends State<WaterTimerApp> {
  final ValueNotifier<bool> _upsideDown = ValueNotifier(false);

  @override
  void dispose() {
    _upsideDown.dispose();
    super.dispose();
  }

  ThemeData _theme(Brightness brightness) =>
      ThemeData(colorScheme: widget.settings.colors(brightness).scheme);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) => MaterialApp(
        title: 'Time Flow',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        builder: (context, child) => _TurnWithPhone(
          upsideDown: _upsideDown,
          background: widget.settings
              .colors(MediaQuery.platformBrightnessOf(context))
              .wall,
          child: child!,
        ),
        home: TimerScreen(
          settings: widget.settings,
          liquid: widget.liquid,
          upsideDown: _upsideDown,
        ),
      ),
    );
  }
}

/// The app is locked to portrait, so it turns itself when the phone is turned
/// over. Sheets turn too, because this sits above the navigator.
class _TurnWithPhone extends StatelessWidget {
  const _TurnWithPhone({
    required this.upsideDown,
    required this.background,
    required this.child,
  });

  final ValueNotifier<bool> upsideDown;
  final Color background;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    EdgeInsets turned(EdgeInsets e) =>
        EdgeInsets.fromLTRB(e.right, e.bottom, e.left, e.top);
    return ColoredBox(
      color: background,
      child: ValueListenableBuilder(
        valueListenable: upsideDown,
        // Fades out, turns, fades in: rotating a full screen would show its
        // empty corners.
        builder: (context, down, child) => TweenAnimationBuilder<double>(
          tween: Tween(end: down ? 1 : 0),
          duration: reduceMotion(context)
              ? Duration.zero
              : const Duration(milliseconds: 420),
          builder: (context, t, child) => Opacity(
            opacity: (2 * t - 1).abs(),
            child: RotatedBox(
              quarterTurns: t < 0.5 ? 0 : 2,
              child: MediaQuery(
                data: t < 0.5
                    ? media
                    : media.copyWith(
                        padding: turned(media.padding),
                        viewPadding: turned(media.viewPadding),
                        viewInsets: turned(media.viewInsets),
                      ),
                child: child!,
              ),
            ),
          ),
          child: child,
        ),
        child: child,
      ),
    );
  }
}
