import Foundation

/// O que o Dart manda para o widget "Cadê minhas coisas?": itens escolhidos,
/// textos no idioma ativo e a janela do dia do Lumen. Horas em milissegundos.
struct ExitWidgetSnapshot: Codable {
  struct Item: Codable {
    let id: String
    let label: String
    var checked: Bool
    /// Última marcação deste item; toque mais antigo não vale.
    var changedAt: Int64
  }

  /// As marcações valem de `dayStart` a `resetAt`. Depois disso o dia pode ter
  /// virado e o widget aparece vazio.
  let dayStart: Int64
  let resetAt: Int64
  /// Corte do relógio (minutos depois da meia-noite) para os dias seguintes,
  /// enquanto o app não abre.
  let cutoffMinutes: Int
  let title: String
  /// Texto da contagem para 0, 1, 2… itens marcados.
  let counts: [String]
  let checkedLabel: String
  let uncheckedLabel: String
  var items: [Item]
}

/// Toque num item. Guarda como o item ficou, na ordem de `seq`.
struct ExitWidgetTap: Codable {
  let seq: Int
  let item: String
  let checked: Bool
  let at: Int64
}

/// Estado do widget num instante.
struct ExitWidgetModel {
  let snapshot: ExitWidgetSnapshot
  /// Quando as marcações deixam de valer.
  let resetAt: Date

  var items: [ExitWidgetSnapshot.Item] { snapshot.items }
  var checkedCount: Int { items.count { $0.checked } }
  var allChecked: Bool { !items.isEmpty && checkedCount == items.count }
  var countText: String {
    let index = checkedCount
    return snapshot.counts.indices.contains(index)
      ? snapshot.counts[index] : "\(index)/\(items.count)"
  }
}

/// Itens de Keychain num grupo que só o Lumen e a extensão dele leem. Faz o
/// papel de um App Group sem precisar de registro no portal da Apple. Cada
/// item é trocado inteiro, e abre com o iPhone bloqueado depois do primeiro
/// desbloqueio, para o widget redesenhar.
struct ExitWidgetKeychain {
  /// Prefixo do time + o grupo de `keychain-access-groups` nos entitlements.
  private static let accessGroup = "UXJP4APP32.dev.prism.lumen.shared"
  private static let service = "dev.prism.lumen.exitWidget"

  func data(forKey key: String) -> Data? {
    var query = Self.query(key)
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var result: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
    return result as? Data
  }

  @discardableResult
  func set(_ data: Data, forKey key: String) -> Bool {
    let query = Self.query(key)
    let value: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    let status = SecItemUpdate(query as CFDictionary, value as CFDictionary)
    guard status == errSecItemNotFound else { return status == errSecSuccess }
    let item = query.merging(value) { $1 }
    return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
  }

  private static func query(_ key: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: key,
      kSecAttrAccessGroup as String: accessGroup,
    ]
  }
}

/// Memória compartilhada entre o app e a extensão (`ExitWidgetKeychain`).
///
/// Cada chave tem um só autor, então os dois processos nunca sobrescrevem um
/// ao outro: o app grava o estado e até que toque já aplicou (`ack`); a
/// extensão grava a fila de toques. O que se vê é o estado mais os toques que
/// o app ainda não confirmou.
enum ExitWidgetStore {
  static let kind = "LumenExitChecklist"
  static let openDayURL = URL(string: "lumen-widget://day")!

  private static let stateKey = "exitWidget.state"
  private static let tapsKey = "exitWidget.taps"
  private static let maxTaps = 200
  private static let lock = NSLock()

  private struct State: Codable {
    let ack: Int
    let snapshot: ExitWidgetSnapshot
  }

  static let shared = ExitWidgetKeychain()

  // MARK: App

  static func save(_ snapshot: ExitWidgetSnapshot, ack: Int, in defaults: ExitWidgetKeychain) -> Bool {
    let state = State(ack: max(ack, loadState(defaults)?.ack ?? 0), snapshot: snapshot)
    guard let data = try? JSONEncoder().encode(state) else { return false }
    return defaults.set(data, forKey: stateKey)
  }

  /// Toques que o app ainda não confirmou, em ordem.
  static func pendingTaps(in defaults: ExitWidgetKeychain) -> [ExitWidgetTap] {
    let ack = loadState(defaults)?.ack ?? 0
    return loadTaps(defaults).filter { $0.seq > ack }.sorted { $0.seq < $1.seq }
  }

  // MARK: Extensão

  /// Inverte o que a pessoa está vendo e guarda o resultado com a hora.
  static func toggle(
    _ id: String, at now: Date, fallback: ExitWidgetSnapshot, in defaults: ExitWidgetKeychain
  ) {
    lock.lock()
    defer { lock.unlock() }
    let shown = model(at: now, fallback: fallback, in: defaults)
    guard let item = shown.items.first(where: { $0.id == id }) else { return }
    let pending = pendingTaps(in: defaults)
    let ack = loadState(defaults)?.ack ?? 0
    // A fila guarda os toques já confirmados até o próximo, então o número
    // nunca volta atrás.
    let last = loadTaps(defaults).map(\.seq).max() ?? 0
    let seq = max(last, ack) + 1
    // Se o relógio voltou, a hora continua depois da última mudança.
    let at = max(milliseconds(now), item.changedAt + 1)
    let taps =
      pending.suffix(maxTaps - 1)
      + [ExitWidgetTap(seq: seq, item: id, checked: !item.checked, at: at)]
    guard let data = try? JSONEncoder().encode(Array(taps)) else { return }
    defaults.set(data, forKey: tapsKey)
  }

  /// O que o widget mostra em `now`. `fallback` vale antes de o app abrir.
  static func model(
    at now: Date, fallback: ExitWidgetSnapshot, in defaults: ExitWidgetKeychain,
    calendar: Calendar = .current
  ) -> ExitWidgetModel {
    var snapshot = loadState(defaults)?.snapshot ?? fallback
    let start: Int64
    let end: Date
    if milliseconds(now) < snapshot.resetAt {
      start = snapshot.dayStart
      end = date(snapshot.resetAt)
    } else {
      let window = cutoffWindow(around: now, minutes: snapshot.cutoffMinutes, calendar: calendar)
      start = max(milliseconds(window.start), snapshot.resetAt)
      end = window.end
      for index in snapshot.items.indices {
        snapshot.items[index].checked = false
        snapshot.items[index].changedAt = 0
      }
    }
    for tap in pendingTaps(in: defaults) where tap.at >= start && tap.at < milliseconds(end) {
      guard let index = snapshot.items.firstIndex(where: { $0.id == tap.item }),
        tap.at > snapshot.items[index].changedAt
      else { continue }
      snapshot.items[index].checked = tap.checked
      snapshot.items[index].changedAt = tap.at
    }
    return ExitWidgetModel(snapshot: snapshot, resetAt: end)
  }

  /// Dia de relógio em volta de `now`, de um corte ao outro.
  private static func cutoffWindow(
    around now: Date, minutes: Int, calendar: Calendar
  ) -> DateInterval {
    func cutoff(_ dayOffset: Int) -> Date {
      let midnight = calendar.startOfDay(for: now)
      let day = calendar.date(byAdding: .day, value: dayOffset, to: midnight) ?? midnight
      return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
        ?? day.addingTimeInterval(Double(minutes) * 60)
    }
    let today = cutoff(0)
    return now < today
      ? DateInterval(start: cutoff(-1), end: today)
      : DateInterval(start: today, end: cutoff(1))
  }

  private static func loadState(_ defaults: ExitWidgetKeychain) -> State? {
    guard let data = defaults.data(forKey: stateKey) else { return nil }
    return try? JSONDecoder().decode(State.self, from: data)
  }

  private static func loadTaps(_ defaults: ExitWidgetKeychain) -> [ExitWidgetTap] {
    guard let data = defaults.data(forKey: tapsKey) else { return [] }
    return (try? JSONDecoder().decode([ExitWidgetTap].self, from: data)) ?? []
  }

  private static func milliseconds(_ date: Date) -> Int64 {
    Int64((date.timeIntervalSince1970 * 1000).rounded(.down))
  }

  private static func date(_ milliseconds: Int64) -> Date {
    Date(timeIntervalSince1970: Double(milliseconds) / 1000)
  }
}
