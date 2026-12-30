import AppIntents
import Flutter
import UIKit

/// Caixa de entrada dos sinais de sono do sistema (Filtro de Foco do Foco
/// Sono e atalhos do Relaxar). Os intents rodam com o app fechado; o Dart
/// busca e esvazia a caixa pelo canal `dev.prism.lumen/sleep_signals`.
enum SleepSignalInbox {
  private static let signalsKey = "lumen.sleepSignals.inbox"
  private static let routeKey = "lumen.sleepSignals.route"
  private static let focusActiveKey = "lumen.sleepSignals.focusActive"
  private static let lock = NSLock()

  static func append(source: String, kind: String, at date: Date = Date()) {
    lock.lock()
    let defaults = UserDefaults.standard
    var list = defaults.array(forKey: signalsKey) as? [[String: Any]] ?? []
    list.append([
      "source": source,
      "kind": kind,
      "start": Int64(date.timeIntervalSince1970 * 1000),
    ])
    if list.count > 100 { list.removeFirst(list.count - 100) }
    defaults.set(list, forKey: signalsKey)
    lock.unlock()
    SleepSignalsBridge.notifyDart()
  }

  static func requestRoute(_ route: String) {
    UserDefaults.standard.set(route, forKey: routeKey)
    SleepSignalsBridge.notifyDart()
  }

  /// Foco Sono ligou ou desligou. Só a mudança vira sinal: o sistema pode
  /// chamar o filtro mais de uma vez com o mesmo estado.
  static func focusChanged(active: Bool) {
    let defaults = UserDefaults.standard
    let wasActive = defaults.bool(forKey: focusActiveKey)
    guard wasActive != active else { return }
    defaults.set(active, forKey: focusActiveKey)
    append(source: "sleepFocus", kind: active ? "asleep" : "awake")
  }

  static func take() -> [String: Any] {
    lock.lock()
    defer { lock.unlock() }
    let defaults = UserDefaults.standard
    let signals = defaults.array(forKey: signalsKey) ?? []
    let route = defaults.string(forKey: routeKey)
    defaults.removeObject(forKey: signalsKey)
    defaults.removeObject(forKey: routeKey)
    var result: [String: Any] = ["signals": signals]
    if let route { result["route"] = route }
    return result
  }
}

/// Canal com o Dart: entrega a caixa de entrada e avisa quando chega sinal
/// com o app aberto. Não lê o HealthKit; o "Na cama" vem pelo HealthKitBridge
/// e pelo plugin `health`.
final class SleepSignalsBridge: NSObject {
  static let channelName = "dev.prism.lumen/sleep_signals"
  private static var channel: FlutterMethodChannel?

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "status":
        result(["platform": "ios"])
      case "takeInbox":
        result(SleepSignalInbox.take())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
  }

  static func notifyDart() {
    DispatchQueue.main.async {
      channel?.invokeMethod("signalsChanged", arguments: nil)
    }
  }
}

/// Filtro de Foco: em Ajustes › Foco › Sono › Filtros de Foco, a pessoa
/// adiciona o Lumen e liga "Marcar a hora de dormir". Quando o Foco Sono
/// liga, o sistema chama o filtro com o valor escolhido; quando desliga,
/// com o valor padrão (desligado).
struct LumenSleepFocusFilter: SetFocusFilterIntent {
  static let title: LocalizedStringResource = "Sono no Lumen"
  static let description: IntentDescription? = IntentDescription(
    "Avisa o Lumen quando o Foco Sono liga e desliga, para o dia terminar quando você dorme."
  )

  @Parameter(title: "Marcar a hora de dormir", default: false)
  var marksSleep: Bool

  var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(
      title: marksSleep ? "Marca a hora de dormir" : "Não marca a hora de dormir"
    )
  }

  func perform() async throws -> some IntentResult {
    SleepSignalInbox.focusChanged(active: marksSleep)
    return .result()
  }
}

/// Abre o Lumen no Dia, com a lista "Preparar para dormir".
struct LumenWindDownIntent: AppIntent {
  static let title: LocalizedStringResource = "Preparar para dormir"
  static let description = IntentDescription("Abre o Lumen no Dia, com a lista da noite.")
  static let openAppWhenRun = true

  func perform() async throws -> some IntentResult {
    SleepSignalInbox.requestRoute("windDown")
    return .result()
  }
}

/// Abre o check-in de fechamento do dia.
struct LumenCloseDayIntent: AppIntent {
  static let title: LocalizedStringResource = "Fechar o dia"
  static let description = IntentDescription("Abre o check-in que fecha o dia no Lumen.")
  static let openAppWhenRun = true

  func perform() async throws -> some IntentResult {
    SleepSignalInbox.requestRoute("closeDay")
    return .result()
  }
}

/// Anota a hora de dormir sem abrir o app.
struct LumenGoingToSleepIntent: AppIntent {
  static let title: LocalizedStringResource = "Fui dormir"
  static let description = IntentDescription(
    "Anota no Lumen a hora em que você foi dormir, sem abrir o app."
  )
  static let openAppWhenRun = false

  func perform() async throws -> some IntentResult & ProvidesDialog {
    SleepSignalInbox.append(source: "shortcut", kind: "asleep")
    return .result(dialog: "Hora de dormir anotada no Lumen.")
  }
}

/// Atalhos que aparecem no app Atalhos, na Siri e no Relaxar do Saúde.
struct LumenAppShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: LumenWindDownIntent(),
      phrases: ["Preparar para dormir no \(.applicationName)"],
      shortTitle: "Preparar para dormir",
      systemImageName: "moon.stars"
    )
    AppShortcut(
      intent: LumenCloseDayIntent(),
      phrases: ["Fechar o dia no \(.applicationName)"],
      shortTitle: "Fechar o dia",
      systemImageName: "checkmark.circle"
    )
    AppShortcut(
      intent: LumenGoingToSleepIntent(),
      phrases: ["Fui dormir no \(.applicationName)"],
      shortTitle: "Fui dormir",
      systemImageName: "bed.double"
    )
  }
}
