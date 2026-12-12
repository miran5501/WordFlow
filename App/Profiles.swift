import SwiftUI

struct ModeSettings: View {
    @Binding var style: Style
    var body: some View {
        Choices("Gösterim", $style.mode, Style.modes)
        if style.mode == 9 {
            DisclosureGroup("Dönüşümlü modlar") {
                ForEach(0..<9, id: \.self) { i in
                    Toggle(Style.modes[i], isOn: Binding(get: { style.mixed.contains(i) }, set: { yes in
                        if yes { style.mixed.insert(i) } else if style.mixed.count > 1 { style.mixed.remove(i) }
                    }))
                }
            }
        }
        Toggle("Örnekleri göster", isOn: $style.examples)
    }
}

struct Swatch: View {
    let label: String
    @Binding var hex: String
    var body: some View {
        ColorPicker(label, selection: Binding(get: { Color(hex: hex) }, set: { value in
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            if UIColor(value).getRed(&r, green: &g, blue: &b, alpha: &a) {
                hex = String(format: "#%02X%02X%02X", Int(r*255), Int(g*255), Int(b*255))
            }
        }), supportsOpacity: false)
    }
}

struct PreviewCard: View {
    let style: Style
    let word: Word
    @State private var back = false
    var body: some View {
        Button { back.toggle() } label: {
            VStack(alignment: .leading) {
                if style.counter { Text("WordFlow · 1").font(.caption.bold()) }
                CardFace(word: word, style: style, index: 0, back: back)
                HStack {
                    ForEach(style.buttons.sorted().filter { Style.icons.indices.contains($0) }, id: \.self) { i in
                        Image(systemName: Style.icons[i]).frame(maxWidth: .infinity)
                    }
                }
            }.padding().frame(minHeight: 155).foregroundStyle(style.ink)
                .background(style.paper, in: RoundedRectangle(cornerRadius: 21))
        }.buttonStyle(.plain).accessibilityLabel("Önizlemeyi çevir")
    }
}

struct Design: View {
    @EnvironmentObject var m: Model
    @Binding var style: Style
    var body: some View {
        Form {
            if let word = style.selected(m.db.words).first { PreviewCard(style: style, word: word) }
            Choices("Tema", $style.theme, ["Sistem","Açık","Koyu","Özel"])
            if style.theme == 3 {
                Swatch(label: "Zemin", hex: $style.background)
                Swatch(label: "Metin", hex: $style.foreground)
                Swatch(label: "İngilizce", hex: $style.english)
                Swatch(label: "Türkçe", hex: $style.turkish)
                Button("Deniz") { preset("#113A42","#FFFFFF","#99F6E4","#FFF3D6") }
                Button("Lavanta") { preset("#EDE9FE","#30254B","#50358B","#5C3650") }
                Button("Gece") { preset("#111827","#F9FAFB","#93C5FD","#FCD34D") }
            }
            Choices("Hizalama", $style.alignment, ["Sol","Orta","Sağ"])
            Toggle("Kalın yazı", isOn: $style.bold)
            Text("Yazı boyutu · \(Int(style.size))")
            Slider(value: $style.size, in: 14...34, step: 1)
        }.navigationTitle("Tasarım")
    }
    func preset(_ bg: String,_ fg: String,_ en: String,_ tr: String) {
        style.background = bg; style.foreground = fg; style.english = en; style.turkish = tr
    }
}

struct Profiles: View {
    @EnvironmentObject var m: Model
    @State private var style = Style()
    @State private var profile = "Ana"
    @State private var name = ""
    @State private var notice = ""
    @State private var initialized = false
    @State private var remove = false
    var body: some View {
        Form {
            Section {
                Picker("Profil", selection: $profile) {
                    ForEach(m.db.profiles.keys.sorted(), id: \.self) { Text($0).tag($0) }
                }.onChange(of: profile) { _,_ in load() }
                TextField("Yeni profil adı", text: $name)
                Button("Yeni profil oluştur") {
                    let key = name.clean
                    if m.change({ $0.profiles[key] = style }) { profile = key; name = "" }
                }.disabled(name.clean.isEmpty || m.db.profiles[name.clean] != nil)
                if profile != "Ana" { Button("Profili sil", role: .destructive) { remove = true } }
            } footer: {
                Text(Store.group == nil ? "Ayrı depolar. Kaydettikten sonra aktarım kodunu widget’ın Aktarım alanına yapıştırın. Değişiklikleri yeniden taşımanız gerekir." : "Widget’ı Düzenle → Profil alanına aynı adı yazın. Boş bırakırsanız Ana kullanılır. Bağımsız ilerleme için ayrı profiller oluşturun.")
            }
            Section("Canlı önizleme") {
                if let w = style.selected(m.db.words).first { PreviewCard(style: style, word: w) }
                else { Text("Seçime uygun kelime yok.") }
                NavigationLink("Renkler ve yazı") { Design(style: $style) }
            }
            Section("İçerik") {
                ListPicker(value: $style.list)
                ModeSettings(style: $style)
                Choices("Sıra", $style.order, Style.orders)
                Toggle("Öğrenilenleri gizle", isOn: $style.hideLearned)
                Picker("Otomatik geçiş", selection: $style.minutes) {
                    ForEach(Style.times, id: \.self) { t in
                        Text(t == 0 ? "Manuel" : (t == 1440 ? "Günlük" : t >= 60 ? "\(t/60) saat" : "\(t) dakika")).tag(t)
                    }
                }
                Text("iOS yenileme zamanını değiştirebilir. Küçük ve kilit ekranı boyutlarında uzun cümleler kelimeye indirgenir.").font(.footnote)
            }
            Section("Kontroller") {
                Toggle("Sayaç", isOn: $style.counter)
                ForEach(Style.controls.indices, id: \.self) { n in
                    Toggle(Style.controls[n], isOn: Binding(get: { style.buttons.contains(n) }, set: { yes in
                        if yes { style.buttons.insert(n) } else { style.buttons.remove(n) }
                    }))
                }
                Text("Çevirmek için metne dokunun. Küçük boyutta iki, kilit ekranında bir ek düğme görünür.").font(.footnote)
            }
            Section {
                Button("Profili kaydet") { save() }.buttonStyle(.borderedProminent)
                Button("Aktarım kodunu kopyala") {
                    do {
                        let words = m.db.words.filter { style.list.isEmpty || $0.lists.contains(style.list) }
                        guard !words.isEmpty else { throw CSV.Issue.empty }
                        UIPasteboard.general.string = try Portable(style: style, words: words).encoded()
                        notice = "\(words.count) kart kopyalandı. Büyük kodlar iOS ayar alanına sığmayabilir."
                    } catch { m.error = error.localizedDescription }
                }
                if let state = m.db.cursors[profile] {
                    Text("\(state.taps) widget işlemi")
                    if let id = state.lastID, let w = m.db.words.first(where: { $0.id == id }) { Text("Son işlem · \(w.en)") }
                    if state.verified { Text("Çevirme ve ilerleme yanıtı alındı ✓") }
                }
                Button("Widget sonucunu oku") { m.load() }
                if !notice.isEmpty { Text(notice).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("Widget")
        .onAppear { if !initialized && !m.db.words.isEmpty { load() } }
        .onChange(of: m.db.revision) { _,_ in
            if !initialized || m.db.profiles[profile] == nil || (!style.list.isEmpty && !m.db.lists.contains(style.list)) { load() }
        }
        .confirmationDialog("Profil silinsin mi?", isPresented: $remove, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                let key = profile
                m.change { $0.profiles[key] = nil; $0.cursors[key] = nil }
                profile = "Ana"
            }
        }
    }
    func load() {
        if m.db.profiles[profile] == nil { profile = "Ana" }
        style = m.db.profiles[profile] ?? Style(); initialized = true; notice = ""
    }
    func save() {
        style.start = Date()
        if m.change({ db in db.profiles[profile] = style; db.cursors[profile] = nil }) { notice = "Profil kaydedildi. Sıra başa alındı." }
    }
}
