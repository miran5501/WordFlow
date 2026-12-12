import SwiftUI

struct Vocabulary: View {
    @EnvironmentObject var m: Model
    @State private var query = ""
    @State private var list = ""
    @State private var seed = UInt64.random(in: 1...UInt64.max)
    @State private var order = 0
    @State private var editor: Word?
    @State private var bulk = false
    @State private var confirm = false
    @State private var importing = false
    @State private var selection: Set<UUID> = []
    var filtered: [Word] {
        Style(list: list, order: order, seed: seed).selected(m.db.words).filter { w in
            query.isEmpty || [w.en,w.tr,w.note,w.kind,w.level,w.example,w.translation].contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }
    var body: some View {
        let results = filtered
        List {
            Section {
                NavigationLink("Listeleri yönet") { ListManager() }
                ListPicker(value: $list)
                Choices("Sırala ve filtrele", $order, Style.orders)
                if bulk {
                    Button("Sonuçların tümünü seç") { selection = Set(results.map(\.id)) }
                    Menu("Seçilenler · \(selection.count)") {
                        ForEach(m.db.lists, id: \.self) { name in
                            Button("\(name) listesine kopyala") { apply(name, move: false) }
                            Button("\(name) listesine taşı") { apply(name, move: true) }
                        }
                        Button("Favorilere ekle") { apply(nil, move: false) }
                        Button("Kalıcı olarak sil", role: .destructive) { confirm = true }
                    }.disabled(selection.isEmpty)
                }
            }
            Section("\(results.count) kelime") {
                ForEach(results) { word in
                    HStack {
                        if bulk { Image(systemName: selection.contains(word.id) ? "checkmark.circle.fill" : "circle").foregroundStyle(.teal) }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(word.en).font(.headline)
                            Text(word.tr).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                        }
                        Spacer()
                        if word.learned { Image(systemName: "checkmark.seal.fill").foregroundStyle(.teal).accessibilityLabel("Öğrenildi") }
                        if word.favorite { Image(systemName: "star.fill").foregroundStyle(.orange).accessibilityLabel("Favori") }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if bulk {
                            if selection.remove(word.id) == nil { selection.insert(word.id) }
                        } else { editor = word }
                    }
                    .accessibilityAddTraits(.isButton)
                    .swipeActions {
                        Button("Sil", role: .destructive) { selection = [word.id]; confirm = true }
                        Button("Dinle") { m.say(word.en) }.tint(.teal)
                    }
                }
            }
        }
        .navigationTitle("Kelimeler")
        .searchable(text: $query, prompt: "Kelime, anlam, seviye veya not")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(bulk ? "Bitti" : "Seç") { bulk.toggle(); selection = [] }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("İçe aktar", systemImage: "square.and.arrow.down") { importing = true }
                Button("Yeni kelime", systemImage: "plus") {
                    editor = Word(lists: [list.isEmpty ? (m.db.lists.first ?? "Başlangıç") : list])
                }
            }
        }
        .onAppear { incoming(); if !m.db.lists.contains(list) { list = "" } }
        .onChange(of: m.incoming) { _,_ in incoming() }
        .sheet(item: $editor) { w in NavigationStack { EditWord(word: w) }.flowAlert() }
        .sheet(isPresented: $importing, onDismiss: { m.incoming = nil }) { NavigationStack { ImportView() }.flowAlert() }
        .confirmationDialog("\(selection.count) kelime tüm listelerden silinsin mi?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                let ids = selection
                m.change { db in
                    db.words.removeAll { ids.contains($0.id) }
                    if let s = db.session, !ids.isDisjoint(with: s.ids) { db.session = nil }
                }
                selection = []
            }
        } message: { Text("Bu kelimeleri kullanan açık oturum da kapanır.") }
    }
    func incoming() { if m.incoming != nil { importing = true } }
    func apply(_ name: String?, move: Bool) {
        let ids = selection
        m.change { db in
            for i in db.words.indices where ids.contains(db.words[i].id) {
                if let name {
                    if move {
                        if list.isEmpty { db.words[i].lists = [] }
                        else { db.words[i].lists.remove(list) }
                    }
                    db.words[i].lists.insert(name)
                } else { db.words[i].favorite = true }
            }
        }
        selection = []
    }
}

struct ListManager: View {
    @EnvironmentObject var m: Model
    @State private var name = ""
    @State private var old = ""
    @State private var removal = ""
    @State private var confirm = false
    var body: some View {
        Form {
            Section(old.isEmpty ? "Liste oluştur" : "Düzenle · \(old)") {
                TextField("Liste adı", text: $name)
                Button("Kaydet") {
                    let value = name.clean
                    if m.change({ db in
                        if old.isEmpty { db.lists.append(value) } else { db.rename(old, to: value) }
                    }) { old = ""; name = "" }
                }.disabled(name.clean.isEmpty || m.db.lists.contains(name.clean))
                if !old.isEmpty { Button("Vazgeç") { old = ""; name = "" } }
            }
            Section("Adını değiştirmek için dokun") {
                ForEach(m.db.lists, id: \.self) { item in
                    Button(item) { old = item; name = item }
                        .swipeActions {
                            if m.db.lists.count > 1 {
                                Button("Sil", role: .destructive) { removal = item; confirm = true }
                            }
                        }
                }
            }
        }
        .navigationTitle("Listeler")
        .confirmationDialog("Liste silinsin mi? Kelimeler Tümü bölümünde kalır.", isPresented: $confirm, titleVisibility: .visible) {
            Button("Listeyi sil", role: .destructive) {
                m.change { $0.rename(removal, to: nil) }
                name = ""; old = ""
            }
        }
    }
}

struct EditWord: View {
    @EnvironmentObject var m: Model
    @Environment(\.dismiss) var dismiss
    @State var word: Word
    var body: some View {
        Form {
            Section("Kart") {
                TextField("İngilizce", text: $word.en).textInputAutocapitalization(.never)
                TextField("Türkçe anlamlar · virgül veya yeni satır", text: $word.tr, axis: .vertical)
                Button("Kelimeyi dinle", systemImage: "speaker.wave.2") { m.say(word.en) }.disabled(word.en.clean.isEmpty)
            }
            Section("Her örnek için aynı sırada yeni satır") {
                TextField("İngilizce örnekler", text: $word.example, axis: .vertical)
                TextField("Türkçe çeviriler", text: $word.translation, axis: .vertical)
                if !word.example.isEmpty { Button("Örnekleri dinle") { m.say(word.example) } }
            }
            Section {
                TextField("Kelime türü", text: $word.kind)
                TextField("Seviye", text: $word.level)
                TextField("Not", text: $word.note, axis: .vertical)
                Toggle("Favori", isOn: $word.favorite)
                Toggle("Öğrenildi", isOn: $word.learned)
            }
            Section("Listeler") {
                ForEach(m.db.lists, id: \.self) { item in
                    Toggle(item, isOn: Binding(get: { word.lists.contains(item) }, set: { yes in
                        if yes { word.lists.insert(item) } else { word.lists.remove(item) }
                    }))
                }
            }
            Section("Geçmiş") {
                Text("\(word.shown) gösterim · \(word.right) doğru · \(word.wrong) yanlış")
                LabeledContent("Eklendi", value: word.created.formatted())
                if let date = word.last { LabeledContent("Son tekrar", value: date.formatted()) }
                if let date = word.due { LabeledContent("Sonraki", value: date.formatted()) }
            }
        }
        .navigationTitle("Kelime")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Kaydet") {
                    word.en = word.en.clean; word.tr = word.tr.clean
                    if m.change({ db in
                        if let i = db.words.firstIndex(where: { $0.id == word.id }) {
                            var latest = db.words[i]
                            if word.learned && !latest.learned {
                                db.history[Calendar.current.startOfDay(for: Date()), default: Day()].learned.insert(word.id)
                            }
                            latest.en = word.en; latest.tr = word.tr; latest.example = word.example
                            latest.translation = word.translation; latest.kind = word.kind; latest.level = word.level
                            latest.note = word.note; latest.lists = word.lists; latest.favorite = word.favorite; latest.learned = word.learned
                            db.words[i] = latest
                        } else {
                            db.words.append(word)
                            if word.learned { db.history[Calendar.current.startOfDay(for: Date()), default: Day()].learned.insert(word.id) }
                        }
                    }) { dismiss() }
                }.disabled(word.en.clean.isEmpty || word.tr.clean.isEmpty)
            }
        }
    }
}
