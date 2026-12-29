import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Coral legível como texto: puro no escuro, escurecido no claro, onde o tom
/// vivo some sobre o branco.
Color unstuckInk(bool isDark) => isDark
    ? AppColors.unstuck
    : Color.lerp(AppColors.unstuck, Colors.black, 0.40)!;

/// Troca um bloco da gaveta por outro (a `key` do [child] diz quando) e leva a
/// altura junto. A gaveta é presa embaixo: só o que está acima do bloco anda,
/// o botão do rodapé fica no lugar.
class UnstuckSwap extends StatelessWidget {
  const UnstuckSwap({
    super.key,
    required this.child,
    this.slide = false,
    this.onSettled,
  });

  final Widget child;

  /// O bloco novo entra de lado, no sentido de avançar um passo.
  final bool slide;

  /// A altura nova assentou. Sem animação não há o que esperar, e não é
  /// chamado.
  final VoidCallback? onSettled;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      // Sem corte: os cards têm sombra.
      clipBehavior: Clip.none,
      onEnd: onSettled,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        reverseDuration: const Duration(milliseconds: 120),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeOut,
        transitionBuilder: (child, animation) {
          final fade = FadeTransition(opacity: animation, child: child);
          if (!slide) return fade;
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.04, 0),
              end: Offset.zero,
            ).animate(animation),
            child: fade,
          );
        },
        // Quem sai não conta na altura; senão o bloco dá um salto no fim.
        layoutBuilder: (current, previous) => Stack(
          clipBehavior: Clip.none,
          children: [
            for (final old in previous)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(child: ExcludeSemantics(child: old)),
              ),
            ?current,
          ],
        ),
        child: child,
      ),
    );
  }
}
