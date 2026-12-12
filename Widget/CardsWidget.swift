import SwiftUI
import AppIntents
import WidgetKit

struct Options: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "WordFlow ayarları"
    @Parameter(title: "Profil (boşsa Ana)") var slot: String?
    @Parameter(title: "Aktarım (isteğe bağlı kod veya İngilizce,Türkçe)") var card: String?
}

struct ChangeCard: AppIntent {
    static var title: LocalizedStringResource = "Kart işlemi"
    static var isDiscoverable: Bool { false }
    static var openAppWhenRun: Bool = false
    @Parameter(title: "İşlem") var operation: Int
    @Parameter(title: "Kart") var payload: String
    init() {}
    init(_ action: Int,_ data: String) { operation = action; payload = data }
    func perform() async throws -> some IntentResult {
        let action = try JSONDecoder().decode(WidgetAction.self, from: Data(payload.utf8))
        guard action.token.isEmpty || (action.token.count == 64 && action.token.allSatisfy(\.isHexDigit)),
              (0...6).contains(operation) else { throw FlowError("Geçersiz işlem.") }
        _ = try Disk.update(file: action.file) { action.apply(operation, to: &$0) }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct Entry: TimelineEntry {
    var date = Date()
    var word = Word(en: "Identify", tr: "Belirlemek")
    var style = Style()
    var index = 0, count = 1
    var back = false
    var payload = "", label = "WordFlow"
    var issue: String?
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry() }
    func snapshot(for configuration: Options, in context: Context) async -> Entry { items(configuration)[0] }
    func timeline(for configuration: Options, in context: Context) async -> Timeline<Entry> {
        let entries = items(configuration)
        return Timeline(entries: entries, policy: entries.count > 1 ? .atEnd : .after(Date().addingTimeInterval(3600)))
    }
    func items(_ config: Options) -> [Entry] {
        do {
            let raw = (config.card ?? "").clean
            let token = raw.isEmpty ? "" : try Portable.install(raw)
            let name = (config.slot ?? "").clean
            let profile = name.isEmpty || !token.isEmpty ? "Ana" : name
            let db = try Disk.update(file: token.isEmpty ? "library.json" : "manual-\(token).json")
            guard let style = db.profiles[profile] else { return [Entry(issue: "Profil bulunamadı. Profili veya aktarım kodunu kontrol edin.")] }
            let words = style.selected(db.words)
            guard !words.isEmpty else { return [Entry(issue: "Bu filtrede kart yok.")] }
            let state = db.cursors[profile] ?? Cursor(changed: style.start)
            let now = Date()
            let seconds = Double(style.minutes)*60
            let timed = seconds > 0 && words.count > 1
            let elapsed = timed ? Int(min(1e9, max(0,now.timeIntervalSince(state.changed)/seconds))) : 0
            let size = timed ? min(48,max(2,Int(86400/seconds))) : 1
            let start = Position(index: state.index % words.count, reverse: state.flipped)
            return try (0..<size).map { offset in
                let step = elapsed + offset
                let pos = start.advanced(by: step, count: words.count)
                let word = words[pos.index]
                let action = WidgetAction(profile: profile, token: token, id: word.id, index: pos.index, back: pos.reverse, generation: style.start)
                let payload = String(decoding: try JSONEncoder().encode(action), as: UTF8.self)
                let date = offset == 0 ? now : state.changed.addingTimeInterval(Double(step)*seconds)
                let title = !raw.isEmpty ? "Elle" : Store.group == nil ? "Yerel" : "Grup"
                return Entry(date: date, word: word, style: style, index: pos.index, count: words.count, back: pos.reverse, payload: payload, label: title)
            }
        } catch { return [Entry(issue: "Veri okunamadı. Aktarım kodunu veya arşivi kontrol edin.")] }
    }
}

struct Face: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry
    var lock: Bool { family == .accessoryRectangular }
    var small: Bool { lock || family == .systemSmall }
    var canFlip: Bool {
        let mode = entry.style.resolved(entry.word, index: entry.index, compact: small)
        return ![0,3,8].contains(mode) && entry.style.buttons.contains(1)
    }
    var content: some View {
        CardFace(word: entry.word, style: entry.style, index: entry.index, back: entry.back, compact: small)
            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
    }
    var controls: some View {
        let options = [2,0,3,4,5,6].filter { entry.style.buttons.contains($0) }
        return HStack(spacing: 2) {
            ForEach(Array(options.prefix(lock ? 1 : small ? 2 : 6)), id: \.self) { i in
                Button(intent: ChangeCard(i,entry.payload)) {
                    Image(systemName: i == 6 && entry.word.favorite ? "star.fill" : Style.icons[i])
                        .frame(maxWidth: lock ? 32 : .infinity, minHeight: small ? 29 : 34)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(Style.controls[i])
            }
        }
    }
    var body: some View {
        Group {
            if let issue = entry.issue { Text(issue).font(.caption) }
            else {
                VStack(spacing: 3) {
                    if !lock && entry.style.counter {
                        HStack {
                            Text("\(entry.label) · \(entry.index+1)/\(entry.count)")
                            Spacer()
                            if canFlip { Image(systemName: "arrow.triangle.2.circlepath") }
                        }.font(.caption2.bold()).lineLimit(1)
                    }
                    HStack(spacing: 2) {
                        if canFlip {
                            Button(intent: ChangeCard(1,entry.payload)) { content }.buttonStyle(.plain).accessibilityHint("Çevir")
                        } else { content }
                        if lock { controls }
                    }
                    if !lock { controls }
                }
            }
        }
        .foregroundStyle(entry.style.ink)
        .containerBackground(for: .widget) { entry.style.paper }
    }
}

@main
struct CardsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "WordFlowCards", intent: Options.self, provider: Provider()) {
            Face(entry: $0)
        }
        .configurationDisplayName("WordFlow")
        .description("Kartlara dokunarak çalışın.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}
