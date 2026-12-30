import SwiftUI
import WidgetKit

enum ExitWidgetSize {
  case small, medium, large
}

/// Cores do Lumen (AppColors). No modo tingido ou transparente o sistema
/// troca as cores por branco: ali só a opacidade separa um item do outro.
private struct ExitWidgetPalette {
  let isDark: Bool
  let isFullColor: Bool

  var text: Color { isFullColor ? (isDark ? .hex(0xF2F5F3) : .hex(0x1A1F1C)) : .primary }
  var muted: Color { isFullColor ? (isDark ? .hex(0x9AA39C) : .hex(0x5C635E)) : .secondary }
  var accent: Color { isFullColor ? (isDark ? .hex(0x3DDC97) : .hex(0x2E856E)) : .primary }

  func tile(checked: Bool) -> Color {
    guard isFullColor else { return .primary.opacity(checked ? 0.3 : 0.1) }
    if checked { return isDark ? .hex(0x3DDC97).opacity(0.2) : .hex(0x1FAF8A).opacity(0.18) }
    return isDark ? .white.opacity(0.07) : .hex(0xE8EEEA)
  }
}

extension Color {
  fileprivate static func hex(_ value: UInt32) -> Color {
    Color(
      red: Double((value >> 16) & 0xFF) / 255,
      green: Double((value >> 8) & 0xFF) / 255,
      blue: Double(value & 0xFF) / 255)
  }
}

struct ExitWidgetBackground: View {
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    colorScheme == .dark ? Color.hex(0x1C211E) : Color.white
  }
}

struct ExitWidgetView: View {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.dynamicTypeSize) private var typeSize
  let model: ExitWidgetModel
  let size: ExitWidgetSize
  let isFullColor: Bool

  /// No pequeno cabem quatro com alvo de toque confortável; a contagem segue
  /// valendo para todos os itens escolhidos.
  private static let smallCapacity = 4

  private var palette: ExitWidgetPalette {
    ExitWidgetPalette(isDark: colorScheme == .dark, isFullColor: isFullColor)
  }

  var body: some View {
    Group {
      switch size {
      case .small: small
      case .medium: medium
      case .large: large
      }
    }
    .foregroundStyle(palette.text)
    .padding(size == .large ? 14 : 12)
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
  }

  // MARK: Tamanhos

  private var small: some View {
    VStack(spacing: 6) {
      HStack {
        count.font(.headline)
        Spacer()
        Image(systemName: model.allChecked ? "checkmark.circle.fill" : "backpack.fill")
          .font(.subheadline)
          .foregroundStyle(model.allChecked ? palette.accent : palette.muted)
          .widgetAccentable()
      }
      .lineLimit(1)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("\(model.snapshot.title) \(model.countText)")
      grid(Array(model.items.prefix(Self.smallCapacity)), columns: 2) { item in
        stackedTile(item, font: .caption2)
      }
    }
  }

  private var medium: some View {
    VStack(spacing: 8) {
      header(font: .subheadline)
      // Quatro itens ficam em duas linhas de dois, sem buraco na grade.
      grid(model.items, columns: model.items.count == 4 ? 2 : 3) { item in
        if model.items.count <= 3 {
          stackedTile(item, font: .footnote)
        } else {
          inlineTile(item)
        }
      }
    }
  }

  private var large: some View {
    VStack(spacing: 10) {
      header(font: .headline)
      grid(model.items, columns: 1) { item in row(item) }
    }
  }

  // MARK: Partes

  private var count: some View {
    Text(verbatim: "\(model.checkedCount)/\(model.items.count)")
      .monospacedDigit()
      .fontWeight(.bold)
      .contentTransition(.numericText())
  }

  private func header(font: Font) -> some View {
    HStack(spacing: 8) {
      // Com tudo marcado, o título vira a resposta.
      Text(verbatim: model.allChecked ? model.countText : model.snapshot.title)
        .fontWeight(.bold)
        .minimumScaleFactor(0.7)
      Spacer(minLength: 0)
      count.foregroundStyle(model.allChecked ? palette.accent : palette.muted)
        .widgetAccentable(model.allChecked)
    }
    .font(font)
    .lineLimit(1)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(model.snapshot.title) \(model.countText)")
  }

  /// Linhas de até `columns` itens que dividem todo o espaço.
  private func grid<Tile: View>(
    _ items: [ExitWidgetSnapshot.Item], columns: Int,
    @ViewBuilder tile: @escaping (ExitWidgetSnapshot.Item) -> Tile
  ) -> some View {
    VStack(spacing: 6) {
      ForEach(Array(stride(from: 0, to: items.count, by: columns)), id: \.self) { start in
        HStack(spacing: 6) {
          ForEach(items[start..<min(start + columns, items.count)], id: \.id) { item in
            Button(intent: ToggleExitItemIntent(item: item.id)) {
              tile(item)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette.tile(checked: item.checked), in: .rect(cornerRadius: 14))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.label)
            .accessibilityValue(
              item.checked ? model.snapshot.checkedLabel : model.snapshot.uncheckedLabel)
          }
        }
      }
    }
  }

  private func stackedTile(_ item: ExitWidgetSnapshot.Item, font: Font) -> some View {
    VStack(spacing: 2) {
      if typeSize.isAccessibilitySize {
        iconOnly(item)
      } else {
        icon(item, showsCheck: true).font(.title3)
        label(item).font(font)
      }
    }
    .padding(.horizontal, 4)
  }

  private func inlineTile(_ item: ExitWidgetSnapshot.Item) -> some View {
    HStack(spacing: 5) {
      if typeSize.isAccessibilitySize {
        iconOnly(item)
      } else {
        icon(item, showsCheck: true).font(.body)
        label(item).font(.footnote)
      }
    }
    .padding(.horizontal, 6)
  }

  /// Com letra de acessibilidade o nome não cabe: o ícone cresce e continua
  /// ali quando o item é marcado, para a pessoa saber qual é.
  private func iconOnly(_ item: ExitWidgetSnapshot.Item) -> some View {
    HStack(spacing: 2) {
      icon(item, showsCheck: false).font(.body)
      if item.checked {
        icon(item, showsCheck: true).font(.caption2)
      }
    }
    .minimumScaleFactor(0.6)
  }

  private func row(_ item: ExitWidgetSnapshot.Item) -> some View {
    HStack(spacing: 12) {
      icon(item, showsCheck: false)
        .frame(width: 28)
      label(item)
      Spacer(minLength: 0)
      Image(systemName: item.checked ? "checkmark.circle.fill" : "circle")
        .font(.title3)
        .foregroundStyle(item.checked ? palette.accent : palette.muted)
        .widgetAccentable(item.checked)
    }
    .font(.body)
    .padding(.horizontal, 12)
  }

  private func label(_ item: ExitWidgetSnapshot.Item) -> some View {
    Text(verbatim: item.label)
      .fontWeight(.semibold)
      .lineLimit(1)
      .minimumScaleFactor(0.7)
  }

  private func icon(_ item: ExitWidgetSnapshot.Item, showsCheck: Bool) -> some View {
    let checked = showsCheck && item.checked
    return Image(systemName: checked ? "checkmark" : Self.symbol(for: item.id))
      .fontWeight(checked ? .bold : .regular)
      .foregroundStyle(checked ? palette.accent : palette.text)
      .widgetAccentable(checked)
  }

  private static func symbol(for id: String) -> String {
    switch id {
    case "keys": "key"
    case "wallet": "creditcard"
    case "phone": "smartphone"
    case "headphones": "headphones"
    case "medication": "pills"
    case "glasses": "eyeglasses"
    default: "circle"
    }
  }
}
