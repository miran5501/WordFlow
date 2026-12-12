import Foundation
import CryptoKit
import SwiftUI
import AppIntents
import WidgetKit

struct Options: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "WordFlow ayarları"
    @Parameter(title: "Kart (İngilizce,Türkçe)")
    var card: String?
    @Parameter(title: "İlerleme adı (ayrı takip için farklı ad verin)")
    var slot: String?
    @Parameter(title: "30 dakikada bir ilerle", default: false)
    var automatic: Bool

    func key(for raw: String) -> String {
        let name = (slot ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty && raw.isEmpty && !automatic { return "" }
        let value = "\(name.utf8.count):\(name):\(automatic):\(raw)"
        return SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

actor Actions {
    static let shared = Actions()
    func apply(next: Bool, key: String, index: Int, deckID: String, flipped: Bool) throws {
        let deck = try Store.deck()
        guard deck.id.uuidString == deckID, deck.cards.indices.contains(index) else { return }
        var state = try Store.progress(deck, key: key)
        state.position = Position(index: index, reverse: flipped)
        state.changed = Date()
        if next { state.position.next(count: deck.cards.count) }
        else { state.position.reverse.toggle() }
        state.taps += 1
        try Store.write(state, to: Store.progressFile(key))
    }
}

struct ChangeCard: AppIntent {
    static var title: LocalizedStringResource = "Kartı değiştir"
    static var isDiscoverable: Bool { false }
    static var openAppWhenRun: Bool = false
    @Parameter(title: "Sonraki") var next: Bool

    @Parameter(title: "Takip") var key: String
    @Parameter(title: "Sıra") var index: Int
    @Parameter(title: "Deste") var deckID: String
    @Parameter(title: "Arka yüz") var flipped: Bool

    init() {}
    init(next: Bool, entry: Entry) {
        self.next = next
        key = entry.key.isEmpty ? "main" : entry.key
        index = entry.position.index
        deckID = entry.deckID
        flipped = entry.position.reverse
    }

    func perform() async throws -> some IntentResult {
        try await Actions.shared.apply(next: next, key: key == "main" ? "" : key, index: index, deckID: deckID, flipped: flipped)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct Entry: TimelineEntry {
    var date = Date()
    var key = ""
    var deckID = ""
    var position = Position()
    let text: String
    let caption: String
    let multiple: Bool
    var valid = true
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(text: "Identify", caption: "Örnek", multiple: true)
    }

    func snapshot(for configuration: Options, in context: Context) async -> Entry {
        entries(configuration)[0]
    }

    func timeline(for configuration: Options, in context: Context) async -> Timeline<Entry> {
        let items = entries(configuration)
        return Timeline(entries: items, policy: items.count > 1 ? .atEnd : .never)
    }

    private func entries(_ config: Options) -> [Entry] {
        do {
            let deck = try Store.deck()
            let raw = (config.card ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let manual = !raw.isEmpty
            let cards = manual ? try CSV.parse(raw) : deck.cards
            if manual && cards.count != 1 { throw CSV.Issue.invalid(2) }
            let key = config.key(for: raw)
            let state = try Store.progress(deck, key: key)
            let label = manual ? "Elle" : (Store.group == nil ? "Yerel" : "Grup")
            let timed = config.automatic && cards.count > 1
            let now = Date()
            let anchor = state.changed ?? deck.created ?? Date(timeIntervalSince1970: 0)
            let elapsed = timed ? max(0, Int(now.timeIntervalSince(anchor) / 1800)) : 0
            return (0..<(timed ? 49 : 1)).map { offset in
                let steps = elapsed + offset
                let date = offset == 0 ? now : anchor.addingTimeInterval(Double(steps) * 1800)
                let pos = state.position.advanced(by: steps, count: cards.count)
                let card = cards[pos.index]
                let caption = "\(label) · \(state.taps)" + (timed ? " · 30 dk" : "")
                return Entry(date: date, key: key, deckID: deck.id.uuidString, position: pos,
                             text: pos.reverse ? card.turkish : card.english,
                             caption: caption, multiple: cards.count > 1)
            }
        } catch {
            return [Entry(text: "Kartı kontrol edin", caption: "Veri okunamadı", multiple: false, valid: false)]
        }
    }
}

struct Face: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if family != .accessoryRectangular {
                Text(entry.caption).font(.caption.bold()).foregroundStyle(.secondary)
            }
            HStack {
                if entry.valid {
                    Button(intent: ChangeCard(next: false, entry: entry)) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.text).font(family == .accessoryRectangular ? .headline : .title3.bold())
                                .minimumScaleFactor(0.75).lineLimit(3)
                            Label("Çevir", systemImage: "arrow.triangle.2.circlepath").font(.caption)
                        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    if entry.multiple {
                        Button(intent: ChangeCard(next: true, entry: entry)) {
                            Image(systemName: "chevron.right").frame(width: 36, height: 44)
                        }.accessibilityLabel("Sonraki")
                    }
                } else { Text(entry.text).font(.caption) }
            }
        }.containerBackground(for: .widget) { Color.teal.opacity(0.13) }
    }
}

@main
struct CardsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "WordFlowCards", intent: Options.self, provider: Provider()) {
            Face(entry: $0)
        }
        .configurationDisplayName("WordFlow")
        .description("Dokunarak anlamı gösterin.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}
