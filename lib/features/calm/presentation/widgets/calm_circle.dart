import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../calm_copy.dart';

/// Círculo da respiração: um disco que enche e esvazia dentro de um contorno
/// parado. Com reduzir movimento o disco fica no tamanho cheio.
class CalmCircle extends StatelessWidget {
  const CalmCircle({
    super.key,
    required this.size,
    required this.level,
    required this.child,
  });

  final double size;
  final ValueListenable<double> level;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _CirclePainter(
            level: MediaQuery.disableAnimationsOf(context)
                ? const AlwaysStoppedAnimation(1)
                : level,
            isDark: isDark,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _CirclePainter extends CustomPainter {
  _CirclePainter({required this.level, required this.isDark})
    : super(repaint: level);

  final ValueListenable<double> level;
  final bool isDark;

  /// Vazio ainda cabe o número da contagem.
  static const _smallest = 0.46;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    final radius = outer * (_smallest + (0.94 - _smallest) * level.value);
    Paint fill(double alpha) =>
        Paint()..color = calmColor.withValues(alpha: alpha);

    canvas
      ..drawCircle(center, outer, fill(isDark ? 0.10 : 0.16))
      ..drawCircle(
        center,
        outer - 0.75,
        fill(isDark ? 0.35 : 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      )
      ..drawCircle(center, radius, fill(isDark ? 0.22 : 0.30))
      ..drawCircle(center, radius * 0.86, fill(isDark ? 0.30 : 0.42));
  }

  @override
  bool shouldRepaint(_CirclePainter old) =>
      old.level != level || old.isDark != isDark;
}
