import AppIntents
import SwiftUI
import WidgetKit

@main
struct LumenWidgetsBundle: WidgetBundle {
  var body: some Widget {
    ExitChecklistWidget()
  }
}

/// "Cadê minhas coisas?" na tela de início, em três tamanhos.
struct ExitChecklistWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: ExitWidgetStore.kind, provider: ExitWidgetProvider()) { entry in
      ExitWidgetRoot(model: entry.model)
    }
    .configurationDisplayName("exit.title")
    .description("exit.description")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    .contentMarginsDisabled()
  }
}

private struct ExitWidgetRoot: View {
  @Environment(\.widgetFamily) private var family
  @Environment(\.widgetRenderingMode) private var renderingMode
  let model: ExitWidgetModel

  var body: some View {
    ExitWidgetView(
      model: model,
      size: ExitWidgetSize(family),
      isFullColor: renderingMode == .fullColor
    )
    .containerBackground(for: .widget) { ExitWidgetBackground() }
    // Toque fora dos itens: abre o Lumen no Dia.
    .widgetURL(ExitWidgetStore.openDayURL)
  }
}

extension ExitWidgetSize {
  fileprivate init(_ family: WidgetFamily) {
    switch family {
    case .systemSmall: self = .small
    case .systemMedium: self = .medium
    default: self = .large
    }
  }
}

struct ExitWidgetEntry: TimelineEntry {
  let date: Date
  let model: ExitWidgetModel
}

struct ExitWidgetProvider: TimelineProvider {
  func placeholder(in context: Context) -> ExitWidgetEntry {
    ExitWidgetEntry(date: .now, model: .init(snapshot: .localizedFallback, resetAt: .distantFuture))
  }

  func getSnapshot(in context: Context, completion: @escaping (ExitWidgetEntry) -> Void) {
    completion(entry(at: .now))
  }

  /// Uma entrada agora e outra na virada do dia do Lumen, já vazia: o widget
  /// zera sozinho, sem o app abrir.
  func getTimeline(in context: Context, completion: @escaping (Timeline<ExitWidgetEntry>) -> Void) {
    let current = entry(at: .now)
    completion(Timeline(entries: [current, entry(at: current.model.resetAt)], policy: .atEnd))
  }

  private func entry(at date: Date) -> ExitWidgetEntry {
    ExitWidgetEntry(
      date: date,
      model: ExitWidgetStore.model(
        at: date, fallback: .localizedFallback, in: ExitWidgetStore.shared))
  }
}

/// Marca ou desmarca um item sem abrir o app. Roda no processo da extensão.
struct ToggleExitItemIntent: AppIntent {
  static let title: LocalizedStringResource = "exit.toggle"
  static let isDiscoverable = false

  @Parameter(title: "exit.item")
  var item: String

  init() {}

  init(item: String) {
    self.item = item
  }

  func perform() async throws -> some IntentResult {
    ExitWidgetStore.toggle(
      item, at: .now, fallback: .localizedFallback, in: ExitWidgetStore.shared)
    // Outro tamanho do mesmo widget na tela acompanha.
    WidgetCenter.shared.reloadTimelines(ofKind: ExitWidgetStore.kind)
    return .result()
  }
}

extension ExitWidgetSnapshot {
  /// Textos da própria extensão, para o widget adicionado antes de o app
  /// abrir. Mesma ordem do app.
  static var localizedFallback: ExitWidgetSnapshot {
    let items: [(String, LocalizedStringResource)] = [
      ("keys", "exit.keys"), ("wallet", "exit.wallet"), ("phone", "exit.phone"),
      ("headphones", "exit.headphones"), ("medication", "exit.medication"),
      ("glasses", "exit.glasses"),
    ]
    return ExitWidgetSnapshot(
      dayStart: 0,
      resetAt: 0,
      cutoffMinutes: 5 * 60,
      title: String(localized: "exit.title"),
      counts: (0...items.count).map { count in
        count == items.count
          ? String(localized: "exit.allSet")
          : String(format: String(localized: "exit.count"), count, items.count)
      },
      checkedLabel: String(localized: "exit.checked"),
      uncheckedLabel: String(localized: "exit.unchecked"),
      items: items.map { id, label in
        Item(id: id, label: String(localized: label), checked: false, changedAt: 0)
      }
    )
  }
}
