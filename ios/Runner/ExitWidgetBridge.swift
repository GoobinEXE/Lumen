import Flutter
import UIKit
import WidgetKit

/// Canal do app com o widget "Cadê minhas coisas?". O Dart manda o estado
/// pronto e confirma os toques que já aplicou; a memória compartilhada fica
/// em `ExitWidgetStore`.
final class ExitWidgetBridge: NSObject {
  static let channelName = "dev.prism.lumen/widgets"
  private static var channel: FlutterMethodChannel?
  private static var opensDay = false

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "status":
        result(["platform": "ios", "canPin": false])
      case "readInbox":
        result(readInbox())
      case "update":
        result(update(call.arguments as? [String: Any]))
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
  }

  /// Toque no widget fora dos itens. O Dart abre o Dia ao ler a caixa.
  static func handle(_ url: URL) {
    guard url.scheme == ExitWidgetStore.openDayURL.scheme else { return }
    opensDay = true
    channel?.invokeMethod("exitWidgetChanged", arguments: nil)
  }

  private static func readInbox() -> [String: Any] {
    let taps = ExitWidgetStore.pendingTaps(in: ExitWidgetStore.shared)
    defer { opensDay = false }
    return [
      "openDay": opensDay,
      "taps": taps.map { tap in
        ["seq": tap.seq, "item": tap.item, "checked": tap.checked, "at": tap.at] as [String: Any]
      },
    ]
  }

  private static func update(_ arguments: [String: Any]?) -> Bool {
    guard let json = arguments?["snapshot"] as? String,
      let ack = arguments?["ack"] as? Int,
      let snapshot = try? JSONDecoder().decode(ExitWidgetSnapshot.self, from: Data(json.utf8)),
      ExitWidgetStore.save(snapshot, ack: ack, in: ExitWidgetStore.shared)
    else { return false }
    WidgetCenter.shared.reloadTimelines(ofKind: ExitWidgetStore.kind)
    return true
  }
}
