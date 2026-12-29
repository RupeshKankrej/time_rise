import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  static const _quickMinutes = [1, 3, 5, 10, 25, 45];

  late final _hours = _field(widget.initial.inHours);
  late final _minutes = _field(widget.initial.inMinutes.remainder(60));
  late final _seconds = _field(widget.initial.inSeconds.remainder(60));

  TextEditingController _field(int value) =>
      TextEditingController(text: '$value')..addListener(() => setState(() {}));

  int _value(TextEditingController field) => int.tryParse(field.text) ?? 0;

  /// Any two digits are fine: 90 minutes is an hour and a half.
  Duration get _duration => Duration(
    hours: _value(_hours),
    minutes: _value(_minutes),
    seconds: _value(_seconds),
  );

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duration = _duration;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Set the time', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _unit('Hours', _hours, 23)),
                  const SizedBox(width: 12),
                  Expanded(child: _unit('Minutes', _minutes, 59)),
                  const SizedBox(width: 12),
                  Expanded(child: _unit('Seconds', _seconds, 59)),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  for (final minutes in _quickMinutes)
                    ChoiceChip(
                      label: Text('$minutes min'),
                      selected: duration == Duration(minutes: minutes),
                      labelStyle: TextStyle(color: theme.colorScheme.onSurface),
                      showCheckmark: false,
                      onSelected: (_) {
                        _hours.text = '0';
                        _minutes.text = '$minutes';
                        _seconds.text = '0';
                      },
                    ),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: duration > Duration.zero
                    ? () => Navigator.pop(context, duration)
                    : null,
                child: const Text('Set time'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _unit(String name, TextEditingController field, int max) {
    final theme = Theme.of(context);
    // Wraps round, so 0 minus 1 is a quick way to the top.
    void step(int by) {
      final next = (_value(field) + by) % (max + 1);
      field.text = '$next';
    }

    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: ExcludeSemantics(
            child: Text(name, style: theme.textTheme.labelLarge),
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          label: name,
          child: TextField(
            controller: field,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
            // Typing replaces the number instead of adding to it.
            onTap: () => field.selection = TextSelection(
              baseOffset: 0,
              extentOffset: field.text.length,
            ),
            style: theme.textTheme.displaySmall?.copyWith(
              fontFamily: 'Anybody',
              fontVariations: const [FontVariation('wght', 750)],
            ),
            decoration: InputDecoration(
              filled: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              tooltip: '$name down',
              icon: const Icon(Icons.remove_rounded),
              onPressed: () => step(-1),
            ),
            IconButton(
              tooltip: '$name up',
              icon: const Icon(Icons.add_rounded),
              onPressed: () => step(1),
            ),
          ],
        ),
      ],
    );
  }
}
