import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Asks for an exact time. Returns null when dismissed, so opening it by
/// accident never disturbs a running timer.
Future<Duration?> showDurationSheet(BuildContext context, Duration initial) {
  return showModalBottomSheet<Duration>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _DurationSheet(initial: initial),
  );
}

class _DurationSheet extends StatefulWidget {
  const _DurationSheet({required this.initial});

  final Duration initial;

  @override
  State<_DurationSheet> createState() => _DurationSheetState();
}

class _DurationSheetState extends State<_DurationSheet> {
  late Duration _duration = widget.initial;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Set the time', style: theme.textTheme.headlineSmall),
            CupertinoTheme(
              data: CupertinoThemeData(
                brightness: theme.brightness,
                primaryColor: theme.colorScheme.primary,
                textTheme: CupertinoTextThemeData(
                  pickerTextStyle: theme.textTheme.titleLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              child: CupertinoTimerPicker(
                mode: CupertinoTimerPickerMode.hms,
                initialTimerDuration: widget.initial,
                onTimerDurationChanged: (d) => setState(() => _duration = d),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              onPressed: _duration > Duration.zero
                  ? () => Navigator.pop(context, _duration)
                  : null,
              child: const Text('Set time'),
            ),
          ],
        ),
      ),
    );
  }
}
