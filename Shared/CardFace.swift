#if canImport(UIKit)
import SwiftUI

extension Color {
    init(hex: String) {
        let v = Int(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
        self.init(red: Double(v >> 16 & 255)/255, green: Double(v >> 8 & 255)/255, blue: Double(v & 255)/255)
    }
}
extension Style {
    var paper: Color {
        switch theme {
        case 0: return Color(uiColor: .secondarySystemBackground)
        case 1: return .white
        case 2: return Color(hex: "162137")
        default: return Color(hex: background)
        }
    }
    var ink: Color {
        switch theme {
        case 0: return .primary
        case 1: return .black
        case 2: return .white
        default: return Color(hex: foreground)
        }
    }
}
struct CardFace: View {
    let word: Word
    let style: Style
    let index: Int
    let back: Bool
    var compact = false
    var exampleIndex = 0
    var large = false
    @ScaledMetric private var scale: CGFloat = 1

    var body: some View {
        let mode = style.resolved(word, index: index, compact: compact)
        let align: HorizontalAlignment = style.alignment == 0 ? .leading : (style.alignment == 1 ? .center : .trailing)
        VStack(alignment: align, spacing: compact ? 2 : 6) {
            switch mode {
            case 0: en; tr
            case 2: if back { en } else { tr }
            case 3: en; tr; example; translation
            case 4: if back { tr; translation } else { en; example }
            case 5: if back { example; translation } else { en; tr }
            case 6: if back { translation } else { example }
            case 7: if back { example } else { translation }
            case 8: en; example
            default: if back { tr } else { en }
            }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: align, vertical: .center))
        .multilineTextAlignment(style.alignment == 0 ? .leading : (style.alignment == 1 ? .center : .trailing))
        .minimumScaleFactor(0.74)
        .lineLimit(large ? nil : (mode == 3 ? 1 : 3))
        .accessibilityElement(children: .combine)
    }
    private var point: CGFloat { min(style.size * scale, large ? 60 : (compact ? 19 : 25)) }
    private var en: some View {
        Text(word.en).font(.system(size: point, weight: style.bold ? .bold : .regular, design: .rounded))
            .foregroundStyle(style.theme == 3 ? Color(hex: style.english) : style.ink)
    }
    private var tr: some View {
        Text(word.tr).font(.system(size: point * 0.91, weight: style.bold ? .semibold : .regular))
            .foregroundStyle(style.theme == 3 ? Color(hex: style.turkish) : style.ink.opacity(0.87))
    }
    private func line(_ value: String) -> String {
        let lines = value.components(separatedBy: "\n")
        return lines.indices.contains(exampleIndex) ? lines[exampleIndex] : value
    }
    private var example: some View {
        var value = AttributedString(line(word.example))
        if let range = value.range(of: word.en, options: .caseInsensitive) {
            value[range].inlinePresentationIntent = .stronglyEmphasized
            value[range].backgroundColor = Color.yellow.opacity(0.32)
        }
        return Text(value).font(large ? .title3 : .subheadline).foregroundStyle(style.ink)
    }
    private var translation: some View {
        Text(line(word.translation)).font(large ? .title3 : .subheadline).foregroundStyle(style.ink.opacity(0.83))
    }
}
#endif
