import SwiftUI
import WidgetKit

@main
struct WordFlow: App {
    var body: some Scene { WindowGroup { Probe() } }
}

struct Probe: View {
    @Environment(\.scenePhase) private var phase
    @State private var input = ""
    @State private var status = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Bağlantı") {
                    Label(Store.group == nil ? "Ayrı depolar" : "Grup dizini bulundu",
                          systemImage: Store.group == nil ? "internaldrive" : "link")
                    Text(status)
                    Button("Widget sonucunu oku") { refresh() }
                }
                Section {
                    TextEditor(text: $input)
                        .frame(minHeight: 140).font(.body.monospaced())
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    Button("Desteyi kaydet") {
                        do {
                            let cards = try CSV.parse(input)
                            try Store.write(Deck(cards: cards), to: "deck.json")
                            WidgetCenter.shared.reloadAllTimelines()
                            refresh()
                        } catch { self.error = error.localizedDescription }
                    }
                    if let error { Text(error).foregroundStyle(.red) }
                } header: { Text("Deneme destesi") }
                footer: {
                    Text("Her satıra İngilizce,Türkçe yazın. Virgül içeren alanları çift tırnağa alın. Kaydetmek önceki desteyi değiştirir ve sayacı sıfırlar.")
                }
                if Store.group == nil {
                    Section("Elle aktarım") {
                        Text("Widget’ı Düzenle ekranında Kart alanına tek satır yapıştırın. Sayaç yalnızca widget’ta kalır.")
                        if let card = try? CSV.parse(input).first {
                            Button("İlk kartı kopyala") {
                                UIPasteboard.general.string = [card.english, card.turkish].map {
                                    "\"" + $0.replacingOccurrences(of: "\"", with: "\"\"") + "\""
                                }.joined(separator: ",")
                            }
                        }
                    }
                }
            }.navigationTitle("WordFlow")
        }
        .onAppear { refresh(load: true) }
        .onChange(of: phase) { _, value in if value == .active { refresh() } }
    }

    private func refresh(load: Bool = false) {
        do {
            let deck = try Store.deck()
            let progress = try Store.progress(deck)
            if load {
                input = deck.cards.map { card in
                    [card.english, card.turkish].map {
                        "\"" + $0.replacingOccurrences(of: "\"", with: "\"\"") + "\""
                    }.joined(separator: ",")
                }.joined(separator: "\n")
            }
            status = "\(deck.cards.count) kart · \(deck.cards[progress.position.index].english)"
            if Store.group != nil { status += "\nWidget işlem sayısı · \(progress.taps)" }
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}
