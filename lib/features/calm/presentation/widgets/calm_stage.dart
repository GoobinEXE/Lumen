import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';

/// Conteúdo no centro, que rola com texto grande, e as ações sempre à vista
/// embaixo. Com pouca altura e texto grande, três ações ou mais rolam junto
/// com o conteúdo, para não cobri-lo.
class CalmStage extends StatelessWidget {
  const CalmStage({super.key, required this.children, required this.actions});

  final List<Widget> children;
  final List<Widget> actions;

  /// Lado do círculo: cresce com a tela e deixa lugar para o texto.
  static double circleSize(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    return (size.width * 0.66).clamp(
      140.0,
      (size.height * 0.36 / scale).clamp(140.0, 280.0),
    );
  }

  /// Tela baixa para o tamanho do texto.
  static bool isCompact(BuildContext context) {
    final media = MediaQuery.of(context);
    return media.size.height / media.textScaler.scale(1) < 500;
  }

  @override
  Widget build(BuildContext context) {
    final inline = actions.length > 2 && isCompact(context);
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenH,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: box.maxHeight,
                  minWidth: box.maxWidth - 2 * AppSpacing.screenH,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 12),
                    ...children,
                    const SizedBox(height: 12),
                    if (inline)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: actions,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (!inline)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              8,
              AppSpacing.screenH,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: actions,
            ),
          ),
      ],
    );
  }
}

/// Botão de texto com 44 px de altura no tom do Acalmar agora.
class CalmTextButton extends StatelessWidget {
  const CalmTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.color,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      foregroundColor: color,
      minimumSize: const Size(44, 48),
    );
    final text = Text(label, textAlign: TextAlign.center);
    final glyph = icon;
    return glyph == null
        ? TextButton(style: style, onPressed: onPressed, child: text)
        : TextButton.icon(
            style: style,
            onPressed: onPressed,
            icon: Icon(glyph, size: 18),
            label: text,
          );
  }
}
