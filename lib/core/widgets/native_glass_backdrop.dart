import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../theme/lumen_glass_level.dart';
import '../theme/lumen_glass_style.dart';

/// Teste técnico (PLANO_LIQUID_GLASS etapa 10): liga o vidro nativo na dock.
///
/// `flutter run --profile --dart-define=LUMEN_NATIVE_GLASS=true`
const bool lumenNativeGlassSpike = bool.fromEnvironment('LUMEN_NATIVE_GLASS');

/// Se a dock iOS usa o `UIGlassEffect` nativo no lugar do shader Flutter.
///
/// Só no iOS, só com a flag, e nunca em [LumenGlassLevel.solid] (Reduzir
/// Transparência ou escolha "Sólido"): aí o caminho atual já pinta opaco.
bool lumenUsesNativeGlass(LumenGlassLevel level) {
  return lumenNativeGlassSpike &&
      lumenUsesLiquidGlass() &&
      level != LumenGlassLevel.solid;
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
