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

    @State private var pending: [Card]?
    @State private var restoring = false
    @State private var backup: Deck?
    @State private var loaded = false
    @FocusState private var editing: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("Kelime destem", systemImage: "rectangle.stack.fill")
                        .font(.title2.bold()).foregroundStyle(.teal)
                    Text(status).font(.headline)
                    if let error { Text(error).foregroundStyle(.red) }
                }
                Section("Widget bağlantısı") {
                    Label(Store.group == nil ? "Ayrı depolar" : "Grup dizini bulundu",
                          systemImage: Store.group == nil ? "internaldrive" : "link")
                    if Store.group != nil {
                        Text("Widget’ta Kart ve İlerleme adı boş, otomatik geçiş kapalı olsun. Test destesini kaydedin. Widget’ta aynı kodu görünce Çevir’e, ardından sağ oka dokunun.")
                            .font(.footnote)
                        Button("Benzersiz test destesi hazırla") {
                            let code = String(UUID().uuidString.prefix(6))
                            restoring = false
                            pending = [Card(english: "Harbor \(code)", turkish: "Liman \(code)"),
                                       Card(english: "River \(code)", turkish: "Nehir \(code)")]
                        }
                    }
                    Button("Widget sonucunu oku") { refresh() }
                }
                Section {
                    TextEditor(text: $input)
                        .frame(minHeight: 140).font(.body.monospaced())
                        .focused($editing)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    Button("Desteyi kaydet", systemImage: "checkmark.circle") {
                        editing = false
                        do {
                            restoring = false
                            pending = try CSV.parse(input)
                        } catch { self.error = error.localizedDescription }
                    }
                    if let backup {
                        Button("Önceki desteyi geri yükle", systemImage: "arrow.uturn.backward") {
                            restoring = true
                            pending = backup.cards
                        }
                    }
                } header: { Text("Kelimeler") }
                footer: {
                    Text("Her satıra İngilizce,Türkçe yazın. Virgül içeren alanları çift tırnağa alın. Kaydetmek önceki desteyi değiştirir ve sayacı sıfırlar.")
                }
                if Store.group == nil {
                    Section("Elle aktarım") {
                        Text("Widget’ı Düzenle ekranında Kart alanına tek satır yapıştırın. Sayaç yalnızca widget’ta kalır.")
                        if let card = try? CSV.parse(input).first {
                            Button("İlk kartı kopyala") {
                                UIPasteboard.general.string = CSV.encode([card])
                            }
                        }
                    }
                }
            }.navigationTitle("WordFlow")
        }
        .tint(.teal)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Bitti") { editing = false }
            }
        }
        .confirmationDialog(restoring ? "Önceki deste geri yüklensin mi?" : "Deste değiştirilsin mi?",
                            isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                            titleVisibility: .visible, presenting: pending) { cards in
            Button(restoring ? "Geri yükle" : "Değiştir", role: .destructive) { save(cards) }
            Button("Vazgeç", role: .cancel) {}
        } message: { cards in
            Text("\(cards.count) kart kaydedilecek. Mevcut deste tek yedek olarak saklanacak. Önceki yedek, kaydedilmemiş düzenlemeler ve widget ilerlemesi değişecek.")
        }
        .onAppear { refresh(load: !loaded) }
        .onChange(of: phase) { _, value in if value == .active { refresh() } }
    }

    private func save(_ cards: [Card]) {
        do {
            let previous = try Store.deck()
            try Store.write(previous, to: "backup.json")
            try Store.write(Deck(cards: cards), to: "deck.json")
            WidgetCenter.shared.reloadAllTimelines()
            refresh(load: true)
        } catch { self.error = error.localizedDescription }
    }

    private func refresh(load: Bool = false) {
        do {
            let deck = try Store.deck()
            let progress = try Store.progress(deck)
            if load {
                input = CSV.encode(deck.cards)
                loaded = true
                error = nil
            }
            backup = try Store.read("backup.json", fallback: Optional<Deck>.none)
            status = "\(deck.cards.count) kart · \(deck.cards[progress.position.index].english)"
            if Store.group != nil {
                status += "\nVarsayılan widget işlem sayısı · \(progress.taps)"
                if deck.id != Deck.sample.id && progress.completedProbe == true {
                    status += "\nBu destede widget yanıtı alındı ✓"
                } else {
                    status += "\nÇevir → sonraki yanıtı bekleniyor"
                }
            }
        } catch { self.error = error.localizedDescription }
    }
}
