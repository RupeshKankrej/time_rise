import 'package:flutter/material.dart';
import 'package:time_flow/constants/app_colors.dart';

/// A round button that floats on the water like a drop. The main one is solid
/// ink, so it reads the same over dry tile and under water.
class PoolButton extends StatelessWidget {
  const PoolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.colors,
    required this.onPressed,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final PoolColors colors;
  final VoidCallback onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final size = primary ? 80.0 : 52.0;
    final light = colors.isDark ? 0.45 : 0.85;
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
              side: BorderSide(
                color: Colors.white.withValues(alpha: primary ? 0.18 : light),
                width: 1.2,
              ),
            ),
            color: primary
                ? colors.ink
                : colors.wall.withValues(alpha: colors.isDark ? 0.62 : 0.50),
            child: Ink(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.4, -0.65),
                  radius: 0.9,
                  colors: [
                    Colors.white.withValues(alpha: primary ? 0.30 : light),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
              child: InkWell(
                onTap: onPressed,
                child: SizedBox.square(
                  dimension: size,
                  child: Icon(
                    icon,
                    size: primary ? 40 : 24,
                    color: primary ? colors.wall : colors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
