import Flutter
import UIKit

/// Teste técnico (PLANO_LIQUID_GLASS etapa 10): cápsula de vidro nativo.
///
/// `UIGlassEffect` é o único vidro que acompanha o controle Liquid Glass do
/// iOS 27 (Ajustes › Aparência). O Flutter desenha ícones e rótulos por cima;
/// esta view só pinta o material. Abaixo do iOS 26 cai em `UIBlurEffect`.
final class NativeGlassViewFactory: NSObject, FlutterPlatformViewFactory {
  static let viewType = "dev.prism.lumen/native_glass"

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    NativeGlassPlatformView(frame: frame, arguments: args as? [String: Any])
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

final class NativeGlassPlatformView: NSObject, FlutterPlatformView {
  private let effectView: UIVisualEffectView

  init(frame: CGRect, arguments: [String: Any]?) {
    let cornerRadius = (arguments?["cornerRadius"] as? NSNumber)?.doubleValue ?? 0
    let clear = (arguments?["style"] as? String) == "clear"

    let effect: UIVisualEffect
    if #available(iOS 26.0, *) {
      let glass = UIGlassEffect(style: clear ? .clear : .regular)
      glass.isInteractive = false
      effect = glass
    } else {
      effect = UIBlurEffect(style: .systemThinMaterial)
    }

    effectView = UIVisualEffectView(effect: effect)
    effectView.frame = frame
    effectView.clipsToBounds = true
    effectView.layer.cornerRadius = cornerRadius
    effectView.layer.cornerCurve = .continuous
    // Toques ficam com o Flutter (o widget também usa IgnorePointer).
    effectView.isUserInteractionEnabled = false
    super.init()
  }

  func view() -> UIView {
    effectView
  }
}
