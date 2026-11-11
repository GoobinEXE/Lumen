import 'dart:io' show Platform;

import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'lumen_glass_level.dart';

/// Papéis de superfície no chrome do Lumen (só iOS).
///
/// HIG: vidro na camada de navegação e controles ([navBar], [appBar],
/// [chip] interativo). Conteúdo ([surface]) e gavetas ([sheet]) são opacos.
enum LumenGlassRole {
  /// Cards de hub / painéis (conteúdo sólido; sem vidro).
  surface,

  /// Bottom sheets e modais (opacos: a barra de abas não aparece através).
  sheet,

  /// Barra inferior do shell.
  navBar,

  /// App bar e botões circulares.
  appBar,

  /// Pills, botões pequenos e CTAs flutuantes.
  chip,
}

/// Força o desenho Flutter (sem view nativa) em testes e diagnóstico.
bool debugLumenForceFlutterGlass = false;

/// Força a versão do iOS em testes (`null` = ler do aparelho).
int? debugLumenIosMajorVersionOverride;

/// Liquid Glass é identidade visual só do iOS.
bool lumenUsesLiquidGlass() {
  return !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
}

/// Android (e demais): chrome e superfícies Material 3.
bool lumenUsesMaterialChrome() => !lumenUsesLiquidGlass();

/// Versão principal do iOS em execução, ou `null` fora do iPhone.
///
/// Lê o sistema real ([Platform.isIOS]), não o `defaultTargetPlatform`
/// forçado nos testes, para o host (macOS) nunca criar a view nativa.
int? lumenIosMajorVersion() {
  final override = debugLumenIosMajorVersionOverride;
  if (override != null) return override;
  if (kIsWeb || !Platform.isIOS) return null;
  final match = RegExp(r'(\d+)\.').firstMatch(Platform.operatingSystemVersion);
  return match == null ? null : int.tryParse(match.group(1)!);
}

/// Regra pura do vidro nativo (testável sem aparelho).
///
/// O Liquid Glass do `cupertino_native_better` é o material do próprio
/// sistema (SwiftUI `glassEffect` / `UITabBar`), e existe do iOS 26 em
/// diante. Abaixo disso, e no nível [LumenGlassLevel.solid], o chrome é
/// desenhado opaco pelo Flutter.
bool lumenNativeGlassEligible({
  required int? iosMajorVersion,
  required LumenGlassLevel level,
}) {
  return iosMajorVersion != null &&
      iosMajorVersion >= 26 &&
      level != LumenGlassLevel.solid;
}

/// O aparelho desenha Liquid Glass nativo (iOS 26+), seja qual for o nível.
bool lumenNativeGlassAvailable() {
  if (!lumenUsesLiquidGlass() || debugLumenForceFlutterGlass) return false;
  final version = lumenIosMajorVersion();
  return version != null && version >= 26;
}

/// Se o chrome iOS usa o vidro nativo neste contexto (versão + nível).
bool lumenUsesNativeGlass(BuildContext context) {
  if (!lumenUsesLiquidGlass() || debugLumenForceFlutterGlass) return false;
  return lumenNativeGlassEligible(
    iosMajorVersion: lumenIosMajorVersion(),
    level: LumenGlassScope.levelOf(context),
  );
}

/// Variante do vidro nativo.
///
/// Seguir sistema e Colorido usam o vidro regular: o iOS aplica Reduzir
/// Transparência e o controle Liquid Glass de Ajustes. Só a escolha
/// explícita "Transparente" pede o vidro claro.
CNGlassEffect lumenNativeGlassEffectOf({
  required LumenGlassLevel level,
  required bool followsSystem,
}) {
  if (!followsSystem && level == LumenGlassLevel.clear) {
    return CNGlassEffect.clear;
  }
  return CNGlassEffect.regular;
}

/// [lumenNativeGlassEffectOf] lendo o [LumenGlassScope].
CNGlassEffect lumenNativeGlassEffectFor(BuildContext context) {
  return lumenNativeGlassEffectOf(
    level: LumenGlassScope.levelOf(context),
    followsSystem: LumenGlassScope.followsSystemOf(context),
  );
}

/// Tinta do vidro nativo: Colorido deixa o vidro mais opaco com a cor do
/// card; [tint] (ex.: CTA) tem prioridade.
Color? lumenNativeGlassTint({
  required BuildContext context,
  required LumenGlassLevel level,
  Color? tint,
}) {
  if (tint != null) return tint;
  if (level != LumenGlassLevel.tinted) return null;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return (isDark ? AppColors.cardDark : AppColors.cardLight)
      .withValues(alpha: 0.55);
}

/// Borda reforçada no chrome quando o nível pede contraste.
bool lumenGlassNeedsContrastBorder(LumenGlassLevel level) {
  return level == LumenGlassLevel.tinted || level == LumenGlassLevel.solid;
}

double lumenGlassRadius(LumenGlassRole role, {double? override}) {
  return override ??
      switch (role) {
        LumenGlassRole.navBar => 24.5,
        LumenGlassRole.appBar => 22,
        LumenGlassRole.sheet => 36,
        LumenGlassRole.chip => 16,
        LumenGlassRole.surface => 20,
      };
}

/// Cor opaca do chrome quando não há vidro nativo (iOS < 26, Sólido,
/// chips densos, toast).
Color lumenGlassFallbackFill({
  required BuildContext context,
  required LumenGlassRole role,
  Color? tint,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final alpha = switch (role) {
    LumenGlassRole.sheet => 1.0,
    LumenGlassRole.chip => isDark ? 0.92 : 0.94,
    _ => isDark ? 0.94 : 0.96,
  };
  var fill = (isDark ? AppColors.cardDark : AppColors.cardLight)
      .withValues(alpha: alpha);
  if (tint != null) {
    fill = Color.alphaBlend(
      tint.withValues(alpha: isDark ? 0.14 : 0.18),
      fill,
    );
  }
  return fill;
}

/// Envelope do chrome iOS: Liquid Glass nativo do `cupertino_native_better`
/// ([LiquidGlassContainer]) ou superfície opaca desenhada pelo Flutter.
///
/// O vidro nativo é uma platform view: fica fora de chips densos, listas,
/// gavetas e cards ([forceSolid] ou papéis [LumenGlassRole.surface] /
/// [LumenGlassRole.sheet]).
class LumenGlass extends StatelessWidget {
  const LumenGlass({
    super.key,
    required this.role,
    required this.child,
    this.cornerRadius,
    this.tint,
    this.forceSolid = false,
    this.circle = false,
  });

  final LumenGlassRole role;
  final Widget child;
  final double? cornerRadius;
  final Color? tint;

  /// Desenho Flutter opaco mesmo no iOS 26+ (chips em formulário, toast).
  final bool forceSolid;

  /// Forma circular (botões 44×44).
  final bool circle;

  bool get _roleAllowsNative =>
      role != LumenGlassRole.surface && role != LumenGlassRole.sheet;

  @override
  Widget build(BuildContext context) {
    final radius = lumenGlassRadius(role, override: cornerRadius);
    if (!forceSolid && _roleAllowsNative && lumenUsesNativeGlass(context)) {
      final level = LumenGlassScope.levelOf(context);
      return LiquidGlassContainer(
        config: LiquidGlassConfig(
          effect: lumenNativeGlassEffectFor(context),
          shape: circle ? CNGlassEffectShape.circle : CNGlassEffectShape.rect,
          cornerRadius: circle ? null : radius,
          tint: lumenNativeGlassTint(context: context, level: level, tint: tint),
          interactive: true,
        ),
        child: child,
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final level = LumenGlassScope.levelOf(context);
    final borderRadius = BorderRadius.circular(radius);
    final contrast = lumenGlassNeedsContrastBorder(level);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: lumenGlassFallbackFill(context: context, role: role, tint: tint),
        borderRadius: borderRadius,
        border: role == LumenGlassRole.sheet
            ? null
            : Border.all(
                color: contrast
                    ? AppColors.glassBorder(isDark)
                    : Colors.white.withValues(alpha: isDark ? 0.08 : 0.5),
                width: contrast ? 1 : 0.75,
              ),
      ),
      child: ClipRRect(borderRadius: borderRadius, child: child),
    );
  }
}

/// Sombra de contato suave do chrome desenhado pelo Flutter.
///
/// O vidro nativo traz a própria sombra; quem o usa passa a lista vazia
/// ([lumenUsesNativeGlass]).
List<BoxShadow> lumenGlassShadow({
  required bool isDark,
  Color? shadowColor,
  LumenGlassRole role = LumenGlassRole.surface,
}) {
  final alpha = switch (role) {
    LumenGlassRole.navBar => isDark ? 0.18 : 0.06,
    LumenGlassRole.sheet => isDark ? 0.32 : 0.12,
    LumenGlassRole.appBar => isDark ? 0.20 : 0.07,
    LumenGlassRole.chip => isDark ? 0.14 : 0.05,
    LumenGlassRole.surface => isDark ? 0.24 : 0.07,
  };
  final blurRadius = role == LumenGlassRole.chip ? 10.0 : 20.0;
  return [
    BoxShadow(
      color: (shadowColor ?? (isDark ? Colors.black : AppColors.shadow))
          .withValues(alpha: alpha),
      blurRadius: blurRadius,
      offset: Offset(0, role == LumenGlassRole.chip ? 3 : 6),
    ),
  ];
}

