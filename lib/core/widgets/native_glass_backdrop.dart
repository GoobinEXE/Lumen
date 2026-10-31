import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/lumen_glass_level.dart';
import '../theme/lumen_glass_style.dart';

/// Força a versão do iOS em testes (`null` = ler do aparelho).
int? debugLumenIosMajorVersionOverride;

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
/// `UIGlassEffect` existe do iOS 26 em diante e acompanha o controle Liquid
/// Glass do sistema. Só entra com "Seguir sistema": Transparente/Colorido
/// escolhidos no app ficam no shader, e [LumenGlassLevel.solid] no opaco.
bool lumenNativeGlassEligible({
  required int? iosMajorVersion,
  required bool followsSystem,
  required LumenGlassLevel level,
}) {
  return iosMajorVersion != null &&
      iosMajorVersion >= 26 &&
      followsSystem &&
      level != LumenGlassLevel.solid;
}

/// Se o chrome iOS usa o vidro do sistema no lugar do shader Flutter.
bool lumenUsesNativeGlass(BuildContext context) {
  if (!lumenUsesLiquidGlass()) return false;
  return lumenNativeGlassEligible(
    iosMajorVersion: lumenIosMajorVersion(),
    followsSystem: LumenGlassScope.followsSystemOf(context),
    level: LumenGlassScope.levelOf(context),
  );
}

/// Material de vidro do sistema atrás de conteúdo Flutter.
///
/// Só pinta; toques seguem para os widgets por cima.
class NativeGlassBackdrop extends StatelessWidget {
  const NativeGlassBackdrop({
    super.key,
    required this.cornerRadius,
    this.clear = false,
  });

  final double cornerRadius;

  /// `UIGlassEffect.Style.clear`; senão `.regular`.
  final bool clear;

  static const String viewType = 'dev.prism.lumen/native_glass';

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return const SizedBox.expand();
    }
    return IgnorePointer(
      child: UiKitView(
        // Muda a view nativa quando o raio ou o estilo mudam.
        key: ValueKey('$cornerRadius-$clear'),
        viewType: viewType,
        creationParams: <String, Object>{
          'cornerRadius': cornerRadius,
          'style': clear ? 'clear' : 'regular',
        },
        creationParamsCodec: const StandardMessageCodec(),
      ),
    );
  }
}
