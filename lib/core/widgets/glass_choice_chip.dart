import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/responsive.dart';
import 'glass_chip.dart';

/// [GlassChip] de escolha única com 44 px de altura tocável: no iOS a pílula
/// tem 34. O leitor de tela ouve que é uma opção de um grupo.
class GlassChoiceChip extends StatelessWidget {
  const GlassChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedColor,
    this.checkColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? selectedColor;
  final Color? checkColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!MediaQuery.disableAnimationsOf(context)) {
            HapticFeedback.selectionClick();
          }
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: kMinTapTarget,
            minHeight: kMinTapTarget,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: GlassChip(
              label: label,
              selected: selected,
              selectedColor: selectedColor,
              checkColor: checkColor,
              onTap: onTap,
            ),
          ),
        ),
      ),
    );
  }
}
