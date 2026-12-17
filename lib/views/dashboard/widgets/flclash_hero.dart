import 'dart:math' as math;

import 'package:bett_box/common/common.dart';
import 'package:material_ui/material_ui.dart';

/// FlClash-style dashboard presentation primitives.
///
/// Structure borrowed from FlClash's mobile dashboard (big-radius cards,
/// status pill, scalloped solid start button); colours stay on the Zaneon
/// gold/black brand via [ColorScheme.primary] instead of FlClash orange/blue.

/// Card corner radius used by the FlClash-style dashboard cards.
const double flClashCardRadius = 32;

/// Builds the scalloped (flower-edged) outline that fills [rect].
Path flClashScallopPath(Rect rect) {
  const lobes = 12;
  const steps = 180;
  final center = rect.center;
  final radius = math.min(rect.width, rect.height) / 2;
  final path = Path();
  for (var i = 0; i <= steps; i++) {
    final angle = i / steps * math.pi * 2;
    // Radius oscillates between 89% and 100% to form the flower edge.
    final r = radius * (0.945 + 0.055 * math.cos(lobes * angle));
    final point = Offset(
      center.dx + r * math.cos(angle),
      center.dy + r * math.sin(angle),
    );
    if (i == 0) {
      path.moveTo(point.dx, point.dy);
    } else {
      path.lineTo(point.dx, point.dy);
    }
  }
  return path..close();
}

class _ScallopBorder extends ShapeBorder {
  const _ScallopBorder();

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      flClashScallopPath(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      flClashScallopPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => this;
}

/// Large solid scalloped button, FlClash's start/pause affordance.
///
/// Filled with the brand primary colour; the glyph uses `onPrimary` so it
/// stays readable on the gold fill in both brightnesses.
class FlClashScallopButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final double dimension;

  const FlClashScallopButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.dimension = 60,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final enabled = onPressed != null;
    final fill = enabled
        ? colorScheme.primary
        : colorScheme.surfaceContainerHighest;
    final foreground = enabled
        ? colorScheme.onPrimary
        : colorScheme.onSurfaceVariant;
    return SizedBox.square(
      dimension: dimension,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: const _ScallopBorder(),
          shadows: enabled
              ? [
                  BoxShadow(
                    color: colorScheme.primary.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: fill,
          shape: const _ScallopBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Center(
              child: Icon(
                context.resolveIcon(icon),
                size: dimension * 0.42,
                color: foreground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Green "Running" / grey stopped status pill with a leading dot.
class FlClashStatusPill extends StatelessWidget {
  final bool running;
  final String label;

  const FlClashStatusPill({
    super.key,
    required this.running,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final background = running
        ? (isDark ? const Color(0xFF14532D) : const Color(0xFF16A34A))
        : colorScheme.surfaceContainerHighest;
    final foreground = running
        ? (isDark ? const Color(0xFF86EFAC) : Colors.white)
        : colorScheme.onSurfaceVariant;
    return AnimatedContainer(
      duration: midDuration,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: foreground,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            maxLines: 1,
            style: context.textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}
