import SwiftUI
import AppIntents
import WidgetKit

struct Options: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "WordFlow ayarları"
    @Parameter(title: "Kart (İngilizce,Türkçe)")
    var card: String?
}

actor Actions {
    static let shared = Actions()
    func apply(next: Bool) throws {
        let deck = try Store.deck()
        var state = try Store.progress(deck)
        if next { state.position.next(count: deck.cards.count) }
        else { state.position.reverse.toggle() }
        state.taps += 1
        try Store.write(state, to: "progress.json")
    }
}

struct ChangeCard: AppIntent {
    static var title: LocalizedStringResource = "Kartı değiştir"
    static var isDiscoverable: Bool { false }
    static var openAppWhenRun: Bool = false
    @Parameter(title: "Sonraki") var next: Bool

    init() {}
    init(next: Bool) { self.next = next }

    func perform() async throws -> some IntentResult {
        try await Actions.shared.apply(next: next)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct Entry: TimelineEntry {
    let date = Date()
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
        current(configuration)
    }

    func timeline(for configuration: Options, in context: Context) async -> Timeline<Entry> {
        Timeline(entries: [current(configuration)], policy: .never)
    }

    private func current(_ config: Options) -> Entry {
        do {
            let deck = try Store.deck()
            let state = try Store.progress(deck)
            let p = state.position
            let raw = (config.card ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let manual = !raw.isEmpty
            let card = manual ? try CSV.parse(raw)[0] : deck.cards[p.index]
            let label = manual ? "Elle" : (Store.group == nil ? "Yerel" : "Grup")
            return Entry(text: p.reverse ? card.turkish : card.english,
                         caption: "\(label) · \(state.taps)", multiple: !manual && deck.cards.count > 1)
        } catch {
            return Entry(text: "Veri okunamadı", caption: "Kartı kontrol edin", multiple: false, valid: false)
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
                    Button(intent: ChangeCard(next: false)) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.text).font(family == .accessoryRectangular ? .headline : .title3.bold())
                                .minimumScaleFactor(0.75).lineLimit(3)
                            Label("Çevir", systemImage: "arrow.triangle.2.circlepath").font(.caption)
                        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    if entry.multiple {
                        Button(intent: ChangeCard(next: true)) {
                            Image(systemName: "chevron.right").frame(width: 28, height: 32)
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
