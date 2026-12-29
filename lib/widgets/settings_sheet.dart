import 'package:flutter/material.dart';
import 'package:time_flow/constants/app_colors.dart';
import 'package:time_flow/utils/form_factor.dart';
import 'package:time_flow/utils/settings.dart';

/// [onFlip] is given only when the phone has no motion sensor.
Future<void> showSettingsSheet(
  BuildContext context,
  Settings settings, {
  VoidCallback? onFlip,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => ListenableBuilder(
      listenable: settings,
      builder: (context, _) =>
          _SettingsSheet(settings: settings, onFlip: onFlip),
    ),
  );
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet({required this.settings, this.onFlip});

  final Settings settings;
  final VoidCallback? onFlip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final flip = onFlip;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Settings', style: theme.textTheme.headlineSmall),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Colour', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) => Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final palette in PoolPalette.values)
                    _Swatch(
                      width: (constraints.maxWidth - 24) / 3,
                      label: palette.label,
                      colors: settings.colors(theme.brightness, palette),
                      selected: settings.palette == palette,
                      onTap: () => settings.palette = palette,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${theme.platform == TargetPlatform.android ? 'System matches your wallpaper.' : 'System is Apple’s standard blue.'}'
              ' Every colour follows light and dark mode.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Count overtime'),
              subtitle: const Text('Show how long ago the timer ended'),
              value: settings.countOvertime,
              onChanged: (value) => settings.countOvertime = value,
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show play and pause'),
              subtitle: Text(
                'When off, turn the ${deviceName(context)} over to start and '
                'restart',
              ),
              value: settings.showButtons,
              onChanged: (value) => settings.showButtons = value,
            ),
            if (flip != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Flip the ${deviceName(context)}'),
                subtitle: const Text(
                  'No motion sensor found. Flip from here, and drag sideways '
                  'on the water to tilt it.',
                ),
                trailing: const Icon(Icons.screen_rotation_rounded),
                onTap: () {
                  Navigator.pop(context);
                  flip();
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// A small sample, half under water, in the colours it stands for.
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.width,
    required this.label,
    required this.colors,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final String label;
  final PoolColors colors;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(12);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              Container(
                height: 64,
                width: double.infinity,
                foregroundDecoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color: selected
                        ? theme.colorScheme.onSurface
                        : theme.colorScheme.outlineVariant,
                    width: selected ? 3 : 1,
                  ),
                ),
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.28, 0.28, 1],
                    colors: [
                      colors.wall,
                      colors.wall,
                      colors.shallow,
                      colors.deep,
                    ],
                  ),
                ),
                child: selected
                    ? Icon(Icons.check_rounded, color: colors.wetInk, size: 28)
                    : null,
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: theme.textTheme.labelLarge),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }
}
