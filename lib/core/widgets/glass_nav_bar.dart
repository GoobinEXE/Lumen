import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/lumen_glass_level.dart';
import '../theme/lumen_glass_style.dart';

/// Destino de uma aba na [GlassNavBar].
class GlassNavDestination {
  const GlassNavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.hint,
    this.symbol,
    this.selectedSymbol,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;

  /// SF Symbol da barra nativa do iOS 26+ (ex.: `clock`). Sem ele, a barra
  /// nativa desenha o [icon] do Material.
  final String? symbol;

  /// SF Symbol da aba ativa (ex.: `clock.fill`).
  final String? selectedSymbol;

  /// Hint de acessibilidade (ex.: "Abre a aba Dia").
  final String? hint;
}

/// Dock do shell — no iOS 26+ a barra de abas do sistema ([CNTabBar], Liquid
/// Glass nativo); no iOS < 26 ou no nível Sólido, cápsula opaca desenhada
/// pelo Flutter; [NavigationBar] Material 3 no Android.
///
/// Contrato com o shell:
/// - iOS: [PageView] full-bleed atrás da barra; inset via [reservedBottom].
/// - Android: barra Material na borda inferior (sem cápsula flutuante).
/// - [position] fracionário (0..n−1) acompanha o swipe.
///
/// Haptic da troca de aba fica no shell ([LumenShell]).
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({
    super.key,
    required this.destinations,
    required this.position,
    required this.onSelected,
    this.selectedIndex,
  });

  final List<GlassNavDestination> destinations;
  final double position;
  final ValueChanged<int> onSelected;

  /// Aba de destino do shell. A barra nativa usa este valor, e não o
  /// [position] da animação: assim a pílula vai direto ao toque, sem passar
  /// pelas abas do meio.
  final int? selectedIndex;

  static const double horizontalInset = 20;
  static const double bottomGap = 10;
  static const double contentGap = 10;
  static const double barHeight = AppSpacing.navBar;
  static const double materialBarHeight = 72;

  /// Barra do sistema sem a faixa do indicador de início: 49 pt + 14 pt de
  /// folga que o pacote deixa acima para a pílula de vidro.
  static const double nativeBarHeight = 63;

  /// Folga acima da `UITabBar` dentro da view nativa (pílula ao trocar de
  /// aba). Conteúdo pode passar por ela.
  static const double nativePillRoom = 14;

  /// Altura medida da barra nativa, já com a faixa do indicador de início
  /// que a `UITabBar` inclui. `null` até o primeiro layout.
  static final ValueNotifier<double?> nativeExtent = ValueNotifier<double?>(
    null,
  );

  static double _nativeExtentOf(BuildContext context) {
    return nativeExtent.value ??
        MediaQuery.viewPaddingOf(context).bottom + nativeBarHeight;
  }

  static const Key lensKey = Key('nav-lens');
  static const Key nativeBarKey = Key('nav-native');

  static double heightFor(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);
    if (lumenUsesMaterialChrome()) {
      return materialBarHeight * scale;
    }
    if (lumenUsesNativeGlass(context)) {
      // A barra do sistema segue o Dynamic Type sozinha.
      return nativeBarHeight;
    }
    return barHeight * scale;
  }

  /// Espaço a reservar sob o conteúdo.
  ///
  /// iOS: home indicator + gap + cápsula (overlay full-bleed).
  /// Android: o [Scaffold.bottomNavigationBar] já empurra o body — só folga
  /// de scroll (`contentGap`).
  static double reservedBottom(BuildContext context) {
    if (lumenUsesMaterialChrome()) {
      return contentGap;
    }
    if (lumenUsesNativeGlass(context)) {
      // A barra do sistema encosta na borda e já cobre o indicador.
      return _nativeExtentOf(context) - nativePillRoom + contentGap;
    }
    final indicator = MediaQuery.viewPaddingOf(context).bottom;
    return indicator + bottomGap + heightFor(context) + contentGap;
  }

  /// Folga extra sob FABs.
  ///
  /// iOS: cápsula overlay — o [Scaffold] da página só limpa o home indicator.
  /// Android: body já fica acima da [NavigationBar] — zero.
  static double fabClearance(BuildContext context) {
    if (lumenUsesMaterialChrome()) {
      return 0;
    }
    return reservedBottom(context) - MediaQuery.viewPaddingOf(context).bottom;
  }

  /// Inset horizontal da dock no shell (0 no Material edge-to-edge).
  static double shellHorizontalInset() {
    return lumenUsesMaterialChrome() ? 0 : horizontalInset;
  }

  /// Distância da dock até a borda de baixo da tela.
  ///
  /// Material e barra nativa: 0 (a `UITabBar` já guarda o indicador de
  /// início). Cápsula do Flutter: indicador + [bottomGap].
  static double shellBottomOffset(BuildContext context) {
    if (lumenUsesMaterialChrome() || lumenUsesNativeGlass(context)) return 0;
    return MediaQuery.viewPaddingOf(context).bottom + bottomGap;
  }

  @override
  Widget build(BuildContext context) {
    assert(destinations.length >= 2, 'GlassNavBar precisa de ao menos 2 abas');
    final count = destinations.length;
    final selected = position.round().clamp(0, count - 1);

    if (lumenUsesMaterialChrome()) {
      return NavigationBar(
        height: heightFor(context),
        selectedIndex: selected,
        onDestinationSelected: onSelected,
        destinations: [
          for (final destination in destinations)
            NavigationDestination(
              icon: Icon(destination.icon),
              selectedIcon: Icon(destination.selectedIcon),
              label: destination.label,
              tooltip: destination.hint,
            ),
        ],
      );
    }

    if (lumenUsesNativeGlass(context)) {
      return _NativeTabBar(
        destinations: destinations,
        selected: (selectedIndex ?? selected).clamp(0, count - 1),
        onSelected: onSelected,
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final height = heightFor(context);
    final level = LumenGlassScope.levelOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          if (!width.isFinite || width <= 0) {
            return const SizedBox.shrink();
          }
          final slot = width / count;
          final lensPad = AppSpacing.navLensInset;
          final lensW = (slot - lensPad * 2).clamp(0.0, width);
          final lensH = (height - lensPad * 2).clamp(0.0, height);
          final lensLeft = position.clamp(0, count - 1) * slot + lensPad;

          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height / 2),
              boxShadow: [
                BoxShadow(
                  color: (isDark ? Colors.black : AppColors.shadow).withValues(
                    alpha: isDark ? 0.22 : 0.08,
                  ),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                  spreadRadius: -4,
                ),
              ],
            ),
            child: _NavDockChrome(
              level: level,
              isDark: isDark,
              height: height,
              lensLeft: lensLeft,
              lensWidth: lensW,
              lensHeight: lensH,
              child: Row(
                children: [
                  for (var i = 0; i < count; i++)
                    _NavSlot(
                      destination: destinations[i],
                      selected: i == selected,
                      duration: duration,
                      onTap: () => onSelected(i),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Barra de abas do sistema (iOS 26+): `UITabBar` com Liquid Glass.
///
/// A seleção acompanha a aba do shell; o arrasto do [PageView] só troca a
/// seleção quando a página assenta. Toques e VoiceOver são do UIKit.
class _NativeTabBar extends StatelessWidget {
  const _NativeTabBar({
    required this.destinations,
    required this.selected,
    required this.onSelected,
  });

  final List<GlassNavDestination> destinations;
  final int selected;
  final ValueChanged<int> onSelected;

  /// Ponto do SF Symbol, no tamanho dos ícones das barras do sistema.
  static const double symbolSize = 18;

  @override
  Widget build(BuildContext context) {
    return Align(
      key: GlassNavBar.nativeBarKey,
      alignment: Alignment.bottomCenter,
      child: _SizeReporter(
        onSize: (size) {
          if (size.width > 0) GlassNavBar.nativeExtent.value = size.height;
        },
        child: CNTabBar(
          items: [
            for (final destination in destinations)
              CNTabBarItem(
                label: destination.label,
                icon: destination.symbol == null
                    ? null
                    : CNSymbol(destination.symbol!, size: symbolSize),
                activeIcon: destination.selectedSymbol == null
                    ? null
                    : CNSymbol(destination.selectedSymbol!, size: symbolSize),
                customIcon: destination.symbol == null
                    ? destination.icon
                    : null,
                activeCustomIcon: destination.selectedSymbol == null
                    ? destination.selectedIcon
                    : null,
              ),
          ],
          currentIndex: selected,
          onTap: onSelected,
          tint: AppColors.primary,
        ),
      ),
    );
  }
}

/// Avisa o tamanho do filho depois do layout (a barra nativa mede a si
/// própria e o shell reserva exatamente esse espaço).
class _SizeReporter extends SingleChildRenderObjectWidget {
  const _SizeReporter({required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSizeReporter(onSize);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSizeReporter renderObject,
  ) {
    renderObject.onSize = onSize;
  }
}

class _RenderSizeReporter extends RenderProxyBox {
  _RenderSizeReporter(this.onSize);

  ValueChanged<Size> onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    final current = size;
    if (current == _last) return;
    _last = current;
    WidgetsBinding.instance.addPostFrameCallback((_) => onSize(current));
  }
}

/// Cápsula opaca + indicador (iOS < 26 ou nível Sólido). Os itens por cima.
class _NavDockChrome extends StatelessWidget {
  const _NavDockChrome({
    required this.level,
    required this.isDark,
    required this.height,
    required this.lensLeft,
    required this.lensWidth,
    required this.lensHeight,
    required this.child,
  });

  final LumenGlassLevel level;
  final bool isDark;
  final double height;
  final double lensLeft;
  final double lensWidth;
  final double lensHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = height / 2;
    final lensRadius = lensHeight / 2;
    final contrast = lumenGlassNeedsContrastBorder(level);
    final rimAlpha = contrast ? (isDark ? 0.28 : 0.55) : (isDark ? 0.10 : 0.42);
    final rimWidth = contrast ? 1.0 : 0.75;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: lumenGlassFallbackFill(
            context: context,
            role: LumenGlassRole.navBar,
          ),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: Colors.white.withValues(alpha: rimAlpha),
            width: rimWidth,
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              key: GlassNavBar.lensKey,
              left: lensLeft,
              top: (height - lensHeight) / 2,
              width: lensWidth,
              height: lensHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(lensRadius),
                  color: AppColors.primary.withValues(
                    alpha: isDark ? 0.18 : 0.12,
                  ),
                ),
              ),
            ),
            Positioned.fill(child: child),
          ],
        ),
      ),
    );
  }
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.destination,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final GlassNavDestination destination;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final active = AppColors.primary;
    final idle = muted;
    final labelStyle =
        Theme.of(context).textTheme.labelSmall ?? const TextStyle(fontSize: 11);

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: true,
        label: destination.label,
        hint: destination.hint,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: ExcludeSemantics(
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedSlide(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    offset: selected ? const Offset(0, -0.04) : Offset.zero,
                    child: AnimatedScale(
                      scale: selected ? 1.08 : 1.0,
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      child: _NavGlyph(
                        icon: selected
                            ? destination.selectedIcon
                            : destination.icon,
                        color: selected ? active : idle,
                        duration: duration,
                      ),
                    ),
                  ),
                  const SizedBox(height: 1),
                  AnimatedDefaultTextStyle(
                    duration: duration,
                    curve: Curves.easeOut,
                    style: labelStyle.copyWith(
                      fontSize: 10,
                      letterSpacing: selected ? -0.1 : 0,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? active : idle,
                    ),
                    child: Text(
                      destination.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavGlyph extends ImplicitlyAnimatedWidget {
  const _NavGlyph({
    required this.icon,
    required this.color,
    required super.duration,
  }) : super(curve: Curves.easeOut);

  final IconData icon;
  final Color color;

  @override
  ImplicitlyAnimatedWidgetState<_NavGlyph> createState() => _NavGlyphState();
}

class _NavGlyphState extends AnimatedWidgetBaseState<_NavGlyph> {
  ColorTween? _color;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _color =
        visitor(
              _color,
              widget.color,
              (dynamic value) => ColorTween(begin: value as Color),
            )
            as ColorTween?;
  }

  @override
  Widget build(BuildContext context) {
    return Icon(widget.icon, size: 22, color: _color?.evaluate(animation));
  }
}
