import 'package:flutter/material.dart';
import 'package:time_flow/constants/app_colors.dart';

/// A round button that floats on the water. The main one is solid ink, the
/// others are wall colour, so both read the same over dry wall and water.
class PoolButton extends StatelessWidget {
  const PoolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.colors,
    required this.onPressed,
    this.primary = false,
    this.scale = 1,
  });

  final IconData icon;
  final String label;
  final PoolColors colors;
  final VoidCallback onPressed;
  final bool primary;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final size = (primary ? 80.0 : 52.0) * scale;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onPressed,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: primary ? 18 : 12,
                offset: Offset(0, primary ? 9 : 6),
              ),
            ],
          ),
          child: Material(
            clipBehavior: Clip.antiAlias,
            shape: CircleBorder(
              side: BorderSide(color: colors.ink.withValues(alpha: 0.35)),
            ),
            color: primary ? colors.ink : colors.wall.withValues(alpha: 0.88),
            child: InkWell(
              onTap: onPressed,
              child: SizedBox.square(
                dimension: size,
                child: Icon(
                  icon,
                  size: size / 2.1,
                  color: primary ? colors.wall : colors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
