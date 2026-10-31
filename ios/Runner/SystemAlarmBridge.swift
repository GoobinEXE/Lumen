import Flutter
import Foundation

#if canImport(AlarmKit)
import AlarmKit
import AppIntents
import SwiftUI
#endif

/// Alarme do sistema (AlarmKit, iOS 26+) para o nível "Alarme" de remédio e
/// tarefa. Toca em tela cheia, no silencioso e no Foco.
///
/// O Dart é a fonte da verdade: `replace` troca todos os alarmes de um grupo
/// (`med` / `task`). Os botões do alarme rodam no processo do app sem o Dart
/// e só deixam o toque numa fila (`drainPending`); o adiamento já reagenda um
/// alarme único aqui mesmo, para tocar de novo com o app fechado.
final class SystemAlarmBridge: NSObject {
  static let channelName = "dev.prism.lumen/system_alarm"

  static let pendingKey = "noa_system_alarm_pending_v1"
  static let registryKey = "noa_system_alarm_registry_v1"

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "status":
        result(status())
      case "requestAuthorization":
        requestAuthorization(result: result)
      case "replace":
        replace(args: args, result: result)
      case "cancelRef":
        cancelRef(args: args)
        result(nil)
      case "drainPending":
        result(drainPending())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  // MARK: - Fila de toques

  static func enqueue(action: String, payload: String) {
    let defaults = UserDefaults.standard
    var items = defaults.array(forKey: pendingKey) as? [[String: Any]] ?? []
    items.append([
      "action": action,
      "payload": payload,
      "at": Int(Date().timeIntervalSince1970 * 1000),
    ])
    defaults.set(items, forKey: pendingKey)
  }

  private static func drainPending() -> [[String: Any]] {
    let defaults = UserDefaults.standard
    let items = defaults.array(forKey: pendingKey) as? [[String: Any]] ?? []
    defaults.removeObject(forKey: pendingKey)
    return items
  }

  // MARK: - Registro uuid → spec (grupo, ref, textos, payload)

  static func registry() -> [String: [String: Any]] {
    UserDefaults.standard.dictionary(forKey: registryKey) as? [String: [String: Any]] ?? [:]
  }

  static func saveRegistry(_ value: [String: [String: Any]]) {
    UserDefaults.standard.set(value, forKey: registryKey)
  }

  // MARK: - Métodos

  private static func status() -> String {
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      return stateName(AlarmManager.shared.authorizationState)
    }
    #endif
    return "unsupported"
  }

  private static func requestAuthorization(result: @escaping FlutterResult) {
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      Task {
        let state = (try? await AlarmManager.shared.requestAuthorization())
          ?? AlarmManager.shared.authorizationState
        await MainActor.run { result(stateName(state)) }
      }
      return
    }
    #endif
    result("unsupported")
  }

  private static func replace(args: [String: Any], result: @escaping FlutterResult) {
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      let group = args["group"] as? String ?? ""
      let alarms = args["alarms"] as? [[String: Any]] ?? []
      let activeRefs = Set(args["activeRefs"] as? [String] ?? [])
      Task {
        let count = await LumenAlarmScheduler.replace(
          group: group,
          specs: alarms,
          activeRefs: activeRefs
        )
        await MainActor.run { result(count) }
      }
      return
    }
    #endif
    result(0)
  }

  private static func cancelRef(args: [String: Any]) {
    #if canImport(AlarmKit)
    if #available(iOS 26.0, *) {
      let group = args["group"] as? String ?? ""
      let ref = args["ref"] as? String ?? ""
      LumenAlarmScheduler.cancelSnoozes(group: group, ref: ref)
    }
    #endif
  }

  #if canImport(AlarmKit)
  @available(iOS 26.0, *)
  private static func stateName(_ state: AlarmManager.AuthorizationState) -> String {
    switch state {
    case .authorized: return "authorized"
    case .denied: return "denied"
    case .notDetermined: return "notDetermined"
    @unknown default: return "denied"
    }
  }
  #endif
}

#if canImport(AlarmKit)

@available(iOS 26.0, *)
struct LumenAlarmMetadata: AlarmMetadata {
  var group: String
  var ref: String
}

@available(iOS 26.0, *)
enum LumenAlarmScheduler {
  /// Teal do CTA (`#1FAF8A`).
  static let tint = Color(red: 0.122, green: 0.686, blue: 0.541)

  /// Cancela os alarmes do grupo e agenda [specs]. Adiamentos criados pelo
  /// botão do alarme ficam enquanto o `ref` seguir em [activeRefs].
  static func replace(
    group: String,
    specs: [[String: Any]],
    activeRefs: Set<String>
  ) async -> Int {
    var registry = SystemAlarmBridge.registry()
    for (uuid, spec) in registry where spec["group"] as? String == group {
      let isSnooze = spec["snooze"] as? Bool ?? false
      let ref = spec["ref"] as? String ?? ""
      if isSnooze && activeRefs.contains(ref) { continue }
      if let id = UUID(uuidString: uuid) { try? AlarmManager.shared.cancel(id: id) }
      registry.removeValue(forKey: uuid)
    }
    SystemAlarmBridge.saveRegistry(registry)

    guard AlarmManager.shared.authorizationState == .authorized else { return 0 }

    var scheduled = 0
    for raw in specs {
      var spec = raw
      spec["group"] = group
      if await schedule(spec: spec, schedule: alarmSchedule(from: spec)) {
        scheduled += 1
      }
    }
    return scheduled
  }

  static func cancelSnoozes(group: String, ref: String) {
    var registry = SystemAlarmBridge.registry()
    for (uuid, spec) in registry
    where spec["group"] as? String == group
      && spec["ref"] as? String == ref
      && (spec["snooze"] as? Bool ?? false)
    {
      if let id = UUID(uuidString: uuid) { try? AlarmManager.shared.cancel(id: id) }
      registry.removeValue(forKey: uuid)
    }
    SystemAlarmBridge.saveRegistry(registry)
  }

  /// Adiamento vindo do botão: alarme único daqui a `snoozeMinutes`.
  static func snooze(alarmID: String) async {
    var registry = SystemAlarmBridge.registry()
    guard let spec = registry[alarmID] else { return }
    if spec["snooze"] as? Bool ?? false {
      registry.removeValue(forKey: alarmID)
      SystemAlarmBridge.saveRegistry(registry)
    }
    let minutes = max(1, spec["snoozeMinutes"] as? Int ?? 15)
    var next = spec
    next["snooze"] = true
    let at = Date().addingTimeInterval(TimeInterval(minutes * 60))
    _ = await schedule(spec: next, schedule: .fixed(at))
  }

  private static func alarmSchedule(from spec: [String: Any]) -> Alarm.Schedule? {
    if let ms = spec["atMs"] as? Int {
      let date = Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
      return date > Date() ? .fixed(date) : nil
    }
    guard let hour = spec["hour"] as? Int, let minute = spec["minute"] as? Int else {
      return nil
    }
    let days = (spec["weekdays"] as? [Int] ?? []).compactMap(weekday)
    let time = Alarm.Schedule.Relative.Time(hour: hour, minute: minute)
    let repeats: Alarm.Schedule.Relative.Recurrence = days.isEmpty ? .never : .weekly(days)
    return .relative(.init(time: time, repeats: repeats))
  }

  /// Dart: 1 = segunda … 7 = domingo.
  private static func weekday(_ value: Int) -> Locale.Weekday? {
    switch value {
    case 1: return .monday
    case 2: return .tuesday
    case 3: return .wednesday
    case 4: return .thursday
    case 5: return .friday
    case 6: return .saturday
    case 7: return .sunday
    default: return nil
    }
  }

  private static func schedule(spec: [String: Any], schedule: Alarm.Schedule?) async -> Bool {
    guard let schedule else { return false }
    let id = UUID()
    let title = spec["title"] as? String ?? "Lumen"
    let stopLabel = spec["stopLabel"] as? String ?? "OK"
    let snoozeLabel = spec["snoozeLabel"] as? String
    let payload = spec["payload"] as? String ?? ""

    let secondary = snoozeLabel.map {
      AlarmButton(
        text: LocalizedStringResource(stringLiteral: $0),
        textColor: .white,
        systemImageName: "zzz"
      )
    }
    let alert = AlarmPresentation.Alert(
      title: LocalizedStringResource(stringLiteral: title),
      stopButton: AlarmButton(
        text: LocalizedStringResource(stringLiteral: stopLabel),
        textColor: .white,
        systemImageName: "checkmark"
      ),
      secondaryButton: secondary,
      secondaryButtonBehavior: secondary == nil ? nil : .custom
    )
    let attributes = AlarmAttributes<LumenAlarmMetadata>(
      presentation: AlarmPresentation(alert: alert),
      metadata: LumenAlarmMetadata(
        group: spec["group"] as? String ?? "",
        ref: spec["ref"] as? String ?? ""
      ),
      tintColor: tint
    )
    let configuration = AlarmManager.AlarmConfiguration<LumenAlarmMetadata>(
      schedule: schedule,
      attributes: attributes,
      stopIntent: LumenAlarmStopIntent(alarmID: id.uuidString, payload: payload),
      secondaryIntent: secondary == nil
        ? nil
        : LumenAlarmSnoozeIntent(alarmID: id.uuidString, payload: payload)
    )

    var registry = SystemAlarmBridge.registry()
    registry[id.uuidString] = spec
    SystemAlarmBridge.saveRegistry(registry)
    do {
      _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
      return true
    } catch {
      registry.removeValue(forKey: id.uuidString)
      SystemAlarmBridge.saveRegistry(registry)
      return false
    }
  }
}

/// Botão principal (Tomei / Concluir): o Dart grava quando o app abrir.
@available(iOS 26.0, *)
struct LumenAlarmStopIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "Lumen alarm"
  static var isDiscoverable: Bool = false

  @Parameter(title: "Alarm") var alarmID: String
  @Parameter(title: "Payload") var payload: String

  init() {}

  init(alarmID: String, payload: String) {
    self.alarmID = alarmID
    self.payload = payload
  }

  func perform() async throws -> some IntentResult {
    SystemAlarmBridge.enqueue(action: "stop", payload: payload)
    var registry = SystemAlarmBridge.registry()
    if registry[alarmID]?["snooze"] as? Bool ?? false {
      registry.removeValue(forKey: alarmID)
      SystemAlarmBridge.saveRegistry(registry)
    }
    return .result()
  }
}

/// Botão Adiar: reagenda aqui e avisa o Dart.
@available(iOS 26.0, *)
struct LumenAlarmSnoozeIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "Lumen alarm snooze"
  static var isDiscoverable: Bool = false

  @Parameter(title: "Alarm") var alarmID: String
  @Parameter(title: "Payload") var payload: String

  init() {}

  init(alarmID: String, payload: String) {
    self.alarmID = alarmID
    self.payload = payload
  }

  func perform() async throws -> some IntentResult {
    if let id = UUID(uuidString: alarmID) {
      try? AlarmManager.shared.stop(id: id)
    }
    SystemAlarmBridge.enqueue(action: "snooze", payload: payload)
    await LumenAlarmScheduler.snooze(alarmID: alarmID)
    return .result()
  }
}

#endif
