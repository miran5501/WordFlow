import SwiftUI
import UIKit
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
    @Parameter(title: "Devam konumu") var continuation: Int?
    init() {}
    init(_ action: Int,_ data: String, next: Int? = nil) {
        operation = action
        payload = data
        continuation = next
    }
    func perform() async throws -> some IntentResult {
        let action = try JSONDecoder().decode(WidgetAction.self, from: Data(payload.utf8))
        guard action.token.isEmpty || (action.token.count == 64 && action.token.allSatisfy(\.isHexDigit)),
              (0...6).contains(operation) else { throw FlowError("Geçersiz işlem.") }
        _ = try Disk.update(file: action.file) { action.apply(operation, to: &$0, continuation: continuation) }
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
    var lockOffset = 0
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
                return Entry(date: date, word: word, style: style, index: pos.index, count: words.count, back: pos.reverse, payload: payload, label: title, lockOffset: step == 0 && state.lastID == word.id ? (state.lockOffset ?? 0) : 0)
            }
        } catch { return [Entry(issue: "Veri okunamadı. Aktarım kodunu veya arşivi kontrol edin.")] }
    }
}

private struct LockWord: View {
    let entry: Entry

    var body: some View {
        let style = entry.style
        let mode = style.resolved(entry.word, index: entry.index, compact: true)
        let reversible = mode != 0 && style.buttons.contains(1)
        let english = (mode == 2) == entry.back
        let raw = mode == 0 ? entry.word.en + " · " + entry.word.tr : (english ? entry.word.en : entry.word.tr)
        let text = raw.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        GeometryReader { box in
            let layout = layoutFor(text, size: box.size)
            let page = layout.0
            let label = VStack(spacing: 0) {
                ForEach(page.lines.indices, id: \.self) { i in
                    Text(verbatim: page.lines[i])
                        .font(.system(size: layout.1, weight: style.bold ? .semibold : .regular))
                        .lineLimit(1).minimumScaleFactor(0.88)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            if reversible || page.next != nil || entry.lockOffset > 0 {
                Button(intent: ChangeCard(1, entry.payload, next: page.next)) { label }
                    .buttonStyle(.plain)
                    .accessibilityHint(page.next != nil ? "Devamını göster" : reversible ? "Kartı çevir" : "Başa dön")
            } else { label }
        }
    }

    private func layoutFor(_ text: String, size: CGSize) -> (LockPage, CGFloat) {
        let upper = min(21, max(13, Int(entry.style.size)))
        for points in stride(from: upper, through: 12, by: -1) {
            let font = UIFont.systemFont(ofSize: CGFloat(points), weight: entry.style.bold ? .semibold : .regular)
            let rows = max(1, min(3, Int((size.height - 1) / ceil(font.lineHeight))))
            let page = LockPage.make(text, offset: entry.lockOffset, rows: rows) { part in
                ceil((part as NSString).size(withAttributes: [.font: font]).width) <= size.width - 3
            }
            let wholeWords = text.dropFirst(min(text.count, max(0, entry.lockOffset))).trimmingCharacters(in: .whitespaces)
            if points == 12 || (page.next == nil && page.lines.joined(separator: " ") == wholeWords) {
                return (page, CGFloat(points))
            }
        }
        return (LockPage(lines: [text], next: nil), 12)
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
        let options = [2,0,3,4,5,6].filter { entry.style.buttons.contains($0) && (!lock || entry.count > 1 || $0 > 2) }
        return HStack(spacing: 2) {
            ForEach(Array(options.prefix(lock ? 1 : small ? 2 : 6)), id: \.self) { i in
                Button(intent: ChangeCard(i,entry.payload)) {
                    Image(systemName: i == 6 && entry.word.favorite ? "star.fill" : Style.icons[i])
                        .frame(minWidth: lock ? 28 : nil, maxWidth: lock ? 28 : .infinity, minHeight: lock ? 40 : small ? 29 : 34)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(Style.controls[i])
            }
        }
    }
    var body: some View {
        Group {
            if let issue = entry.issue { Text(issue).font(.caption) }
            else if lock {
                HStack(spacing: 0) {
                    LockWord(entry: entry)
                    if entry.count > 1 || !entry.style.buttons.isDisjoint(with: [3,4,5,6]) {
                        controls.fixedSize(horizontal: true, vertical: false)
                    }
                }
            } else {
                VStack(spacing: 3) {
                    if entry.style.counter {
                        HStack {
                            Text("\(entry.label) · \(entry.index+1)/\(entry.count)")
                            Spacer()
                            if canFlip { Image(systemName: "arrow.triangle.2.circlepath") }
                        }.font(.caption2.bold()).lineLimit(1)
                    }
                    if canFlip {
                        Button(intent: ChangeCard(1,entry.payload)) { content }.buttonStyle(.plain).accessibilityHint("Çevir")
                    } else { content }
                    controls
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
