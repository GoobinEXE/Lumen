import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/lumen_glass_style.dart';

/// CTA flutuante — Liquid Glass nativo tingido no iOS 26+; pílula teal
/// opaca abaixo disso; [FloatingActionButton] Material 3 no Android.
class LumenFab extends StatelessWidget {
  const LumenFab({
    super.key,
    required this.onPressed,
    required this.icon,
    this.label,
    this.tooltip,
  });

  final VoidCallback onPressed;
  final IconData icon;
  final String? label;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    if (lumenUsesMaterialChrome()) {
      void handlePress() {
        if (!reduceMotion) HapticFeedback.lightImpact();
        onPressed();
      }

      if (label == null) {
        return FloatingActionButton(
          onPressed: handlePress,
          tooltip: tooltip,
          child: Icon(icon),
        );
      }
      return FloatingActionButton.extended(
        onPressed: handlePress,
        tooltip: tooltip,
        icon: Icon(icon),
        label: Text(label!),
      );
    }

    final child = label == null
        ? Padding(
            padding: const EdgeInsets.all(16),
            child: Icon(icon, color: Colors.white, size: 22),
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(
                  label!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          );

    final native = lumenUsesNativeGlass(context);
    final button = GestureDetector(
      onTap: () {
        if (!reduceMotion) HapticFeedback.lightImpact();
        onPressed();
      },
      behavior: HitTestBehavior.opaque,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.button),
          // O vidro nativo traz a própria sombra.
          boxShadow: native
              ? const []
              : lumenGlassShadow(
                  isDark: Theme.of(context).brightness == Brightness.dark,
                  role: LumenGlassRole.chip,
                  shadowColor: AppColors.primary,
                ),
        ),
        // iOS 26+: vidro nativo tingido com o teal do CTA. Abaixo disso,
        // ou no nível Sólido, pílula teal opaca.
        child: native
            ? LumenGlass(
                role: LumenGlassRole.chip,
                cornerRadius: AppRadii.button,
                tint: AppColors.primary,
                child: child,
              )
            : ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.button),
                child: ColoredBox(color: AppColors.primary, child: child),
              ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
