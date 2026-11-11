import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'lumen_glass_style.dart';

/// Overlay de toque sem ripple Material 3 (opacidade suave) — caminho iOS.
WidgetStateProperty<Color?> get glassInkOverlay =>
    WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.pressed)) {
        return Colors.white.withValues(alpha: 0.14);
      }
      if (states.contains(WidgetState.hovered)) {
        return Colors.white.withValues(alpha: 0.08);
      }
      if (states.contains(WidgetState.focused)) {
        return Colors.white.withValues(alpha: 0.1);
      }
      return null;
    });

/// Card / painel: superfície sólida no iOS (conteúdo não é vidro, HIG),
/// [Card] Material 3 no Android.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = AppRadii.card,
    this.padding,
    this.tint,
    this.onTap,
    this.shadowColor,
    this.lite = false,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? tint;
  final VoidCallback? onTap;
  final Color? shadowColor;

  /// Compat: ignorado — surface iOS é sólido (HIG).
  final bool lite;

  @override
  Widget build(BuildContext context) {
    final contentPadding = padding ?? EdgeInsets.zero;
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(borderRadius),
    );
    final baseFill = lumenUsesMaterialChrome()
        ? scheme.surfaceContainerLow
        : (isDark ? AppColors.cardDark : AppColors.cardLight);
    final fill = tint == null
        ? baseFill
        : Color.alphaBlend(tint!.withValues(alpha: 0.18), baseFill);

    Widget body = Padding(padding: contentPadding, child: child);

    if (lumenUsesMaterialChrome()) {
      if (onTap != null) {
        body = InkWell(onTap: onTap, customBorder: shape, child: body);
      }
      return Card(
        elevation: 0,
        color: fill,
        surfaceTintColor: scheme.surfaceTint,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: body,
      );
    }

    if (onTap != null) {
      body = GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: body,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.glassBorder(isDark), width: 0.75),
        boxShadow: lumenGlassShadow(
          isDark: isDark,
          shadowColor: shadowColor,
          role: LumenGlassRole.surface,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: KeyedSubtree(key: ValueKey<bool>(lite), child: body),
      ),
    );
  }
}

/// Padding de scroll para campos em [GlassSheet] — folga sob o input + CTA.
///
/// O [GlassSheet] já ergue o painel com o inset inferior; este padding é fixo
/// (não soma o teclado de novo) para [Scrollable.ensureVisible] /
/// [lumenEnsureSheetFieldVisible] manter o campo acima do teclado.
const EdgeInsets lumenSheetFieldScrollPadding = EdgeInsets.fromLTRB(
  20,
  20,
  20,
  120,
);

/// Fração da área útil acima do teclado/home indicator.
const double lumenSheetMaxHeightFraction = 0.92;

/// Altura mínima útil da gaveta com teclado aberto (debug + testes).
const double lumenSheetMinUsableHeight = 280;

/// Inset inferior único: teclado se aberto, senão home indicator.
///
/// Nunca some teclado + SafeArea + home indicator — isso esmagava a gaveta.
double lumenSheetBottomInset({
  required double keyboardBottom,
  required double viewPaddingBottom,
}) {
  return keyboardBottom > 0 ? keyboardBottom : viewPaddingBottom;
}

/// Teto da gaveta acima do [lumenSheetBottomInset].
double lumenSheetMaxHeight({
  required double screenHeight,
  required double bottomInset,
  double fraction = lumenSheetMaxHeightFraction,
}) {
  return (screenHeight - bottomInset).clamp(0.0, double.infinity) * fraction;
}

/// Rola o scroll pai até o campo focado ficar visível acima do teclado.
///
/// Agenda um segundo passe após o teclado animar — o primeiro frame ainda
/// costuma ter `viewInsets` antigo e o campo ficaria coberto.
void lumenEnsureSheetFieldVisible(BuildContext fieldContext) {
  final reduce = MediaQuery.disableAnimationsOf(fieldContext);
  void reveal() {
    if (!fieldContext.mounted) return;
    Scrollable.ensureVisible(
      fieldContext,
      alignment: 0.15,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  WidgetsBinding.instance.addPostFrameCallback((_) {
    reveal();
    Future<void>.delayed(
      reduce ? Duration.zero : const Duration(milliseconds: 320),
      reveal,
    );
  });
}

/// Abre um bottom sheet com o contrato único de teclado.
///
/// Contrato (obrigatório para forms e gavetas com teclado):
/// - Callers **não** aplicam `Padding(viewInsets)` nem `removeViewInsets`.
/// - **Não** passar `useSafeArea: true` — SafeArea do modal + teclado
///   esmagava a gaveta (desconto triplo). O inset fica em
///   [LumenKeyboardInset] / [GlassSheet].
/// - Forms glass: [GlassSheet] sem `expandChild: true`.
/// - Sheets Material / Draggable: envolver com [LumenKeyboardInset].
/// - Campos: [lumenSheetFieldScrollPadding] + [lumenEnsureSheetFieldVisible].
/// - Sempre [useRootNavigator]: a [GlassNavBar] mora fora dos Navigators
///   das abas; modal na aba ficava **atrás** da tab bar e cobria o CTA.
Future<T?> showLumenSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool useSafeArea = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
}) {
  assert(
    !useSafeArea,
    'showLumenSheet: useSafeArea: true + teclado esmaga a gaveta. '
    'Deixe false; LumenKeyboardInset/GlassSheet cuidam do inset.',
  );
  return showModalBottomSheet<T>(
    context: context,
    useSafeArea: useSafeArea,
    useRootNavigator: useRootNavigator,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    routeSettings: routeSettings,
    // O CNTabBarRouteObserver (main.dart) tira de cena o vidro nativo
    // que a gaveta cobre.
    builder: builder,
  );
}

/// Só o contrato de teclado/home indicator — sem glass.
///
/// Usar com [showLumenSheet] quando o conteúdo **não** é [GlassSheet]
/// (digest com [DraggableScrollableSheet], seletor de contato, etc.).
class LumenKeyboardInset extends StatelessWidget {
  const LumenKeyboardInset({
    super.key,
    required this.child,
    this.fraction = lumenSheetMaxHeightFraction,
    this.padHomeIndicator = true,
  });

  final Widget child;
  final double fraction;

  /// `false`: só o teclado ergue a gaveta. Sem teclado, a superfície desce
  /// até a borda da tela e o conteúdo guarda o espaço do indicador de início
  /// com `MediaQuery.viewPaddingOf(context).bottom` (ver [LumenSheetPanel]).
  final bool padHomeIndicator;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final bottomInset = lumenSheetBottomInset(
      keyboardBottom: keyboard,
      viewPaddingBottom: media.viewPadding.bottom,
    );
    // Superfície até a borda: ganha a faixa do indicador de início na altura.
    final homeBand = padHomeIndicator || keyboard > 0
        ? 0.0
        : media.viewPadding.bottom;
    final maxHeight =
        lumenSheetMaxHeight(
          screenHeight: media.size.height,
          bottomInset: bottomInset,
          fraction: fraction,
        ) +
        homeBand;
    assert(
      media.viewInsets.bottom == 0 || maxHeight >= lumenSheetMinUsableHeight,
      'LumenKeyboardInset: área útil $maxHeight < $lumenSheetMinUsableHeight '
      'com teclado — revise useSafeArea/Padding duplicado no caller.',
    );

    return AnimatedPadding(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 100),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(
        bottom: padHomeIndicator ? bottomInset : keyboard,
      ),
      child: ConstrainedBox(
        key: const Key('lumen-keyboard-inset'),
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: MediaQuery.removeViewInsets(
          context: context,
          removeBottom: true,
          child: child,
        ),
      ),
    );
  }
}

/// Envelope de bottom sheet: superfície opaca no iOS, Material 3 no Android.
///
/// Teclado via [LumenKeyboardInset] (ver [showLumenSheet]). Forms: scroll
/// único; **não** use [expandChild] em formulários longos.
class GlassSheet extends StatelessWidget {
  const GlassSheet({
    super.key,
    required this.child,
    this.padding,
    this.showHandle = true,
    this.expandChild = false,
    this.footer,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool showHandle;

  /// Fica fixo abaixo do scroll e acima do teclado (ex.: o Salvar de um form
  /// longo). Só vale com [expandChild] `false`.
  final Widget? footer;

  /// Preenche a altura disponível. Só para layouts que rolam por conta
  /// própria — forms longos devem deixar `false` (scroll do [GlassSheet]).
  final bool expandChild;

  static const EdgeInsets defaultPadding = EdgeInsets.fromLTRB(
    AppSpacing.sheetH,
    AppSpacing.sheetTop,
    AppSpacing.sheetH,
    AppSpacing.sheetBottom,
  );

  @override
  Widget build(BuildContext context) {
    final paddedChild = Padding(
      padding: padding ?? defaultPadding,
      child: child,
    );
    final handle = showHandle
        ? const <Widget>[LumenSheetHandle()]
        : const <Widget>[SizedBox(height: AppSpacing.sheetTop)];

    return LumenKeyboardInset(
      padHomeIndicator: false,
      child: LumenSheetPanel(
        child: Builder(
          builder: (context) {
            // Sem teclado, o painel desce até a borda: o conteúdo fica acima
            // do indicador de início. Com teclado, isso já vale zero.
            final homeInset = MediaQuery.viewPaddingOf(context).bottom;
            if (expandChild) {
              return Padding(
                padding: EdgeInsets.only(bottom: homeInset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...handle,
                    Expanded(child: paddedChild),
                  ],
                ),
              );
            }
            // A alça fica fora da rolagem: arrastar por ela fecha a gaveta
            // mesmo quando o formulário é mais alto que a tela.
            final scroll = SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: paddedChild,
            );
            final pinned = footer;
            return Padding(
              padding: EdgeInsets.only(bottom: pinned == null ? homeInset : 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...handle,
                  Flexible(child: scroll),
                  if (pinned != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.screenH,
                        12,
                        AppSpacing.screenH,
                        AppSpacing.sheetBottom + homeInset,
                      ),
                      child: pinned,
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Alça da gaveta, com o respiro do topo.
class LumenSheetHandle extends StatelessWidget {
  const LumenSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 14),
      child: Center(
        child: Container(
          width: AppSheetHandle.width,
          height: AppSheetHandle.height,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.22)
                : Colors.black.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppRadii.handle),
          ),
        ),
      ),
    );
  }
}

/// Superfície de toda gaveta: cantos de cima, opaca no iOS, Material 3 no
/// Android. Vai até a borda de baixo da tela; quem usa guarda o espaço do
/// indicador de início com `MediaQuery.viewPaddingOf(context).bottom`.
/// O fundo é opaco para a barra de abas não aparecer através do texto.
class LumenSheetPanel extends StatelessWidget {
  const LumenSheetPanel({super.key, required this.child});

  final Widget child;

  static const BorderRadius _topRadius = BorderRadius.vertical(
    top: Radius.circular(AppRadii.sheet),
  );

  @override
  Widget build(BuildContext context) {
    if (lumenUsesMaterialChrome()) {
      final scheme = Theme.of(context).colorScheme;
      return Material(
        color: scheme.surfaceContainerLow,
        surfaceTintColor: scheme.surfaceTint,
        elevation: 1,
        shape: const RoundedRectangleBorder(borderRadius: _topRadius),
        clipBehavior: Clip.antiAlias,
        child: child,
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final underlay = isDark ? AppColors.cardDark : AppColors.cardLight;
    return ClipRRect(
      borderRadius: _topRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: _topRadius,
          color: underlay,
          boxShadow: lumenGlassShadow(
            isDark: isDark,
            role: LumenGlassRole.sheet,
          ),
        ),
        child: child,
      ),
    );
  }
}
