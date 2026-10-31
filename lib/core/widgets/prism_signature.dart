import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../theme/app_colors.dart';

/// Assinatura da marca-mãe ("from Prism"), no rodapé de Configurações e das
/// boas-vindas.
///
/// Segue o manual Prism / Dark Room: telas compactas usam o Monograma "P" V1.
/// O símbolo Master 3D fica de fora porque o manual o veta abaixo de 48 px e
/// como ícone de app, e exige substrato Marfim. O monograma vai sempre num
/// ladrilho squircle Marfim, o mesmo substrato do ícone homologado, para
/// manter o contraste no tema escuro sem recolorir o glifo.
class PrismSignature extends StatelessWidget {
  const PrismSignature({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tile = MediaQuery.textScalerOf(context).scale(24).clamp(24.0, 40.0);

    return Semantics(
      label: l10n.brandSignatureSemantics,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.brandSignatureFrom,
            style: theme.textTheme.labelMedium?.copyWith(
              color: AppColors.mutedText(isDark),
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PrismMonogramTile(size: tile),
              const SizedBox(width: 6),
              Text(
                l10n.brandSignatureName,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                  color: isDark ? AppColors.prismMarfim : AppColors.prismInk,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Monograma "P" V1 sobre o ladrilho Marfim. O manual pede no mínimo 16 px
/// para o monograma; com o recuo de 15 %, o ladrilho de 24 px já cumpre.
class PrismMonogramTile extends StatelessWidget {
  const PrismMonogramTile({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.15),
      decoration: ShapeDecoration(
        color: AppColors.prismMarfim,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(size * 0.225),
        ),
      ),
      child: const CustomPaint(painter: _PrismMonogramPainter()),
    );
  }
}

/// Vetor canônico do monograma (viewBox 492.4 × 409.16), com as cores da
/// tabela da seção 09 do manual no lugar dos tons aproximados do SVG.
class _PrismMonogramPainter extends CustomPainter {
  const _PrismMonogramPainter();

  static const Size _viewBox = Size(492.4, 409.16);

  static final Path _glyph = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(205.31, 0)
    ..lineTo(0.08, 0)
    ..lineTo(0, 409.15)
    ..lineTo(89.18, 409.15)
    ..lineTo(89.18, 267.56)
    ..lineTo(205.7, 267.56)
    ..lineTo(285.4, 185.82)
    ..lineTo(285.44, 81.3)
    ..close()
    ..moveTo(167.94, 183.93)
    ..lineTo(89.18, 183.93)
    ..lineTo(89.18, 81.93)
    ..lineTo(167.55, 81.93)
    ..lineTo(194.74, 109.15)
    ..lineTo(194.74, 153.95)
    ..lineTo(167.93, 183.94)
    ..close();

  static final List<Path> _bands = [
    Path()
      ..addPolygon(const [
        Offset(223.02, 0),
        Offset(297.4, 74.85),
        Offset(297.37, 81.78),
        Offset(492.4, 81.78),
        Offset(492.4, 0),
      ], true),
    Path()
      ..addPolygon(const [
        Offset(297.37, 81.78),
        Offset(297.01, 163.32),
        Offset(492.4, 163.32),
        Offset(492.4, 81.78),
      ], true),
    Path()
      ..addPolygon(const [
        Offset(297.01, 163.32),
        Offset(296.89, 190.02),
        Offset(297.37, 190.05),
        Offset(242.14, 245.1),
        Offset(492.4, 245.1),
        Offset(492.4, 163.32),
      ], true),
    Path()
      ..addPolygon(const [
        Offset(241.9, 245.35),
        Offset(209.34, 277.8),
        Offset(209.34, 277.91),
        Offset(102.9, 277.91),
        Offset(102.9, 327.13),
        Offset(492.4, 327.13),
        Offset(492.4, 245.35),
      ], true),
    Path()..addRect(const Rect.fromLTWH(102.9, 327.38, 389.49, 81.78)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      size.width / _viewBox.width,
      size.height / _viewBox.height,
    );
    canvas
      ..save()
      ..translate(
        (size.width - _viewBox.width * scale) / 2,
        (size.height - _viewBox.height * scale) / 2,
      )
      ..scale(scale);

    final paint = Paint()..color = AppColors.prismInk;
    canvas.drawPath(_glyph, paint);
    for (var i = 0; i < _bands.length; i++) {
      canvas.drawPath(_bands[i], paint..color = AppColors.prismSpectrum[i]);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PrismMonogramPainter oldDelegate) => false;
}
