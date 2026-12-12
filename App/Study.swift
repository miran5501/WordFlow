import SwiftUI

struct StudySetup: View {
    @EnvironmentObject var m: Model
    @State private var style = Style()
    @State private var type = 0
    @State private var limit = 20
    @State private var direction = 0
    @State private var custom = "15"
    @State private var shuffle = true
    @State private var replace = false
    static let types = ["Kartlar","Çoktan seçmeli","Yazarak","Eşleştirme","Örnek cümle"]
    var body: some View {
        Form {
            if let s = m.db.session {
                Section {
                    Button(s.finished ? "Sonuçları görüntüle" : "Devam et · \(s.index+1)/\(s.ids.count)") { m.playing = true }
                }
            }
            Section("Oturum") {
                Choices("Çalışma", $type, Self.types)
                ListPicker(value: $style.list)
                Choices("Seçim", $style.order, Style.orders)
                Toggle("Karıştır", isOn: $shuffle)
                Picker("Sayı", selection: $limit) {
                    ForEach([10,20,30,40,60,100], id: \.self) { Text("\($0)").tag($0) }
                    Text("Özel").tag(-1)
                    Text("Sınırsız").tag(0)
                }
                if limit == -1 { TextField("Sayı", text: $custom).keyboardType(.numberPad) }
                if type == 0 {
                    ModeSettings(style: $style)
                    NavigationLink("Kart tasarımı") { Design(style: $style) }
                } else if type != 3 {
                    Choices("Yön", $direction, ["İngilizce → Türkçe","Türkçe → İngilizce"])
                }
            }
            Section {
                Button("Çalışmaya başla", systemImage: "play.fill") {
                    if m.db.session?.finished == false { replace = true } else { start() }
                }
                if type == 1 { Text("Dört ayrı karşılık yoksa daha az seçenek kullanılır. En az iki farklı karşılık gerekir.") }
                if type == 4 { Text("Yalnızca iki dilde örneği olan kelimeler seçilir.") }
                if type == 0 { Text("Kartlara dokunarak çevirin. Önceki ve sonraki kart için kaydırın.").font(.footnote) }
            }
        }
        .navigationTitle("Çalış")
        .onAppear {
            if m.quickFilter > 0 { style.order = m.quickFilter; style.list = ""; m.quickFilter = 0 }
            if !m.db.lists.contains(style.list) { style.list = "" }
        }
        .confirmationDialog("Açık oturum kapatılsın mı? İşlenmiş sonuçlar korunur.", isPresented: $replace, titleVisibility: .visible) {
            Button("Yeni oturum", role: .destructive) { start() }
        }
    }
    func start() {
        var words = style.selected(m.db.words)
        if type == 4 { words.removeAll { !$0.hasExample } }
        if shuffle { words.shuffle() }
        let count = limit == -1 ? (Int(custom) ?? 0) : limit
        guard limit == 0 || count > 0 else { m.error = "Pozitif bir sayı girin."; return }
        if count > 0 { words = Array(words.prefix(count)) }
        guard !words.isEmpty else { m.error = "Bu seçime uygun kelime yok."; return }
        if type == 1 {
            words.removeAll { w in !m.db.words.contains { d in w.id != d.id && !w.accepts(direction == 1 ? d.en : d.tr, reverse: direction == 1) } }
            if words.isEmpty { m.error = "Farklı bir cevap için daha fazla kelime ekleyin."; return }
        }
        if type == 3 && words.count < 2 { m.error = "Eşleştirme için en az iki kelime seçin."; return }
        var card = style
        if type == 4 { card.mode = direction == 1 ? 7 : 6; card.examples = true }
        let s = Session(ids: words.map(\.id), type: type, reverse: direction == 1, style: card)
        if m.change({ $0.session = s }) { m.playing = true }
    }
}

struct StudyRoom: View {
    @EnvironmentObject var m: Model
    @Environment(\.scenePhase) var phase
    @AppStorage("autoRead") var autoRead = false
    @State private var back = false
    @State private var typed = ""
    @State private var feedback = ""
    @State private var options = [String]()
    @State private var started: Date?
    @State private var exampleIndex = 0
    @FocusState private var focus: Bool
    var body: some View {
        NavigationStack {
            Group {
                if let s = m.db.session {
                    if s.finished { Summary(session: s) }
                    else if s.type == 3 { MatchBoard(s: s) }
                    else if let w = m.db.words.first(where: { $0.id == s.ids[s.index] }) {
                        content(s,w).id(w.id)
                            .onChange(of: w.id, initial: true) { _,_ in configure(s,w) }
                    } else { Text("Kelime bulunamadı. Yeni oturum başlatın.") }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Kapat") { m.playing = false } }
                ToolbarItem(placement: .confirmationAction) {
                    if m.db.session?.finished == false { Button("Bitir") { finish() } }
                }
            }
        }
        .onAppear { if m.db.session?.finished == false { started = Date() } }
        .onChange(of: phase) { _,state in
            if state == .active && m.db.session?.finished == false { started = Date() } else { saveTime() }
        }
        .onChange(of: m.db.session?.finished) { _,done in if done == true { saveTime() } }
        .onDisappear { saveTime(); m.stop() }
    }
    func saveTime() {
        guard let start = started else { return }
        started = nil
        let elapsed = Int(Date().timeIntervalSince(start))
        if elapsed > 0 {
            m.change { $0.history[Calendar.current.startOfDay(for: start), default: Day()].seconds += elapsed }
        }
    }
    func finish() { m.change { $0.session?.finished = true } }
    func configure(_ s: Session, _ w: Word) {
        back = false; typed = ""; feedback = ""; exampleIndex = 0
        if s.scores[w.id] == nil { m.change { $0.record(w.id, grade: nil) } }
        if autoRead && (s.type == 0 ? ![2,7].contains(s.style.resolved(w, index: s.index, compact: false)) : !s.reverse) { m.say(s.type == 4 ? w.example : w.en) }
        if s.type == 1 {
            var seen = Set<String>()
            var answers = [s.reverse ? w.en : w.tr]
            for item in m.db.words.shuffled() where item.id != w.id {
                let text = s.reverse ? item.en : item.tr
                if !w.accepts(text, reverse: s.reverse) && seen.insert(text.normalized).inserted { answers.append(text) }
                if answers.count == 4 { break }
            }
            options = answers.shuffled()
        }
    }
    func content(_ s: Session,_ w: Word) -> some View {
        ScrollView {
            VStack(spacing: 18) {
                ProgressView(value: Double(s.index + 1), total: Double(s.ids.count))
                HStack {
                    Text("\(s.index + 1) / \(s.ids.count)").monospacedDigit()
                    Spacer()
                    Button("Dinle", systemImage: "speaker.wave.2") { m.say(w.en) }
                    if !w.example.isEmpty { Button("Cümleyi dinle", systemImage: "text.bubble") { m.say(w.example) } }
                    Button("Favori", systemImage: w.favorite ? "star.fill" : "star") {
                        m.change { db in if let i = db.words.firstIndex(where: { $0.id == w.id }) { db.words[i].favorite.toggle() } }
                    }
                }.labelStyle(.iconOnly).font(.title3)
                if s.type == 0 || s.type == 4 {
                    flash(s,w)
                } else { quiz(s,w) }
                HStack {
                    Button("Önceki", systemImage: "chevron.left") { move(-1) }.disabled(s.index == 0)
                    Spacer()
                    Button(s.index + 1 == s.ids.count ? "Sonuçlar" : "Sonraki") { move(1) }
                }
            }.padding()
        }
        .scrollDismissesKeyboard(.interactively)
    }
    func flash(_ s: Session,_ w: Word) -> some View {
        let mode = s.style.resolved(w, index: s.index, compact: false)
        let flip = ![0,3,8].contains(mode)
        let count = min(w.example.lines.count, w.translation.lines.count)
        return VStack(spacing: 18) {
            ZStack {
                ForEach([false,true], id: \.self) { side in
                    CardFace(word: w, style: s.style, index: s.index, back: side, exampleIndex: exampleIndex, large: true)
                        .padding(24).frame(minHeight: 315)
                        .background(s.style.paper, in: RoundedRectangle(cornerRadius: 28))
                        .modifier(Turn(angle: (back ? 180 : 0) + (side ? 180 : 0)))
                        .accessibilityHidden(side != back)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { if flip { withAnimation(.easeInOut(duration: 0.38)) { back.toggle() } } }
            .gesture(DragGesture(minimumDistance: 35).onEnded { value in
                if abs(value.translation.width) > max(65,abs(value.translation.height)) { move(value.translation.width < 0 ? 1 : -1) }
            })
            if flip { Button(back ? "Ön yüz" : "Kartı çevir") { withAnimation(.easeInOut(duration: 0.38)) { back.toggle() } } }
            if count > 1 && mode > 2 { Button("Örnek \(exampleIndex+1)/\(count) →") { exampleIndex = (exampleIndex+1) % count } }
            if let score = s.scores[w.id] { Text(["Bilemedim","Zor","Bildim","Kolay"][min(3,max(0,score))]) }
            else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())]) {
                    ForEach(0..<4, id: \.self) { n in
                        Button { grade(w,n,advance: true) } label: {
                            Text(["Bilemedim","Zor","Bildim","Kolay"][n]).frame(maxWidth: .infinity).padding(.vertical,6)
                        }.buttonStyle(.borderedProminent).tint([Color.red,.orange,.teal,.blue][n])
                    }
                }
            }
        }
    }
    func quiz(_ s: Session,_ w: Word) -> some View {
        let answer = s.reverse ? w.en : w.tr
        return VStack(spacing: 14) {
            Text(s.reverse ? w.tr : w.en).font(.largeTitle.bold()).frame(maxWidth: .infinity, minHeight: 140)
            if let score = s.scores[w.id] {
                Label(score == 0 ? "Yanlış" : "Doğru", systemImage: score == 0 ? "xmark.circle" : "checkmark.circle")
                    .foregroundStyle(score == 0 ? Color.red : .teal)
                if !feedback.isEmpty { Text("Yanıtın · \(feedback)") }
                Text(answer).font(.title2.bold())
            } else if s.type == 1 {
                ForEach(options, id: \.self) { item in
                    Button { feedback = item; grade(w, item == answer ? 2 : 0) } label: {
                        Text(item).frame(maxWidth: .infinity).padding(10)
                    }.buttonStyle(.bordered)
                }
            } else {
                TextField("Yanıtın", text: $typed).textFieldStyle(.roundedBorder).focused($focus)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Kontrol et") {
                    focus = false; feedback = typed; grade(w,w.accepts(typed, reverse: s.reverse) ? 2 : 0)
                }.buttonStyle(.borderedProminent).disabled(typed.clean.isEmpty)
            }
        }
    }
    func grade(_ w: Word,_ grade: Int, advance: Bool = false) {
        m.change { db in
            guard db.session?.scores[w.id] == nil else { return }
            db.record(w.id, grade: grade)
            db.session?.scores[w.id] = grade
            if advance, let s = db.session {
                if s.index+1 == s.ids.count { db.session?.finished = true }
                else { db.session?.index += 1 }
            }
        }
    }
    func move(_ step: Int) {
        m.change { db in
            guard let s = db.session else { return }
            if s.index + step >= s.ids.count { db.session?.finished = true }
            else { db.session?.index = max(0,s.index+step) }
        }
    }
}

struct Turn: AnimatableModifier {
    var angle: Double
    var animatableData: Double { get { angle } set { angle = newValue } }
    func body(content: Content) -> some View {
        content.opacity(cos(angle * .pi / 180) >= 0 ? 1 : 0)
            .rotation3DEffect(.degrees(angle), axis: (x: 0,y: 1,z: 0), perspective: 0.55)
    }
}

struct MatchBoard: View {
    @EnvironmentObject var m: Model
    let s: Session
    @State private var selected: UUID?
    @State private var message = ""
    var body: some View {
        let batch = Array(s.ids.filter { s.scores[$0] == nil }.prefix(5))
        let words = m.db.words.filter { batch.contains($0.id) }.sorted { $0.id.uuidString > $1.id.uuidString }
        ScrollView {
            VStack(spacing: 16) {
                Text("Eşleştir · \(s.scores.count)/\(s.ids.count)").font(.title2.bold())
                Text(message.isEmpty ? "Önce İngilizceye, sonra Türkçesine dokun." : message)
                HStack(alignment: .top) {
                    VStack { ForEach(words) { w in
                        Button { selected = w.id } label: { Text(w.en).frame(maxWidth: .infinity, minHeight: 52) }
                            .buttonStyle(.borderedProminent).tint(selected == w.id ? .indigo : .teal)
                    } }
                    VStack { ForEach(alternatives(words)) { w in
                        Button { match(w, words) } label: { Text(w.tr).frame(maxWidth: .infinity, minHeight: 52) }
                            .buttonStyle(.bordered).disabled(selected == nil)
                    } }
                }
            }.padding()
        }
    }
    func alternatives(_ words: [Word]) -> [Word] {
        var random = StableRandom(state: s.style.seed)
        var result = words.shuffled(using: &random)
        if words.count > 1 && result == words { let first = result.removeFirst(); result.append(first) }
        return result
    }
    func match(_ target: Word,_ words: [Word]) {
        guard let word = words.first(where: { $0.id == selected }) else { return }
        let correct = word.tr.normalized == target.tr.normalized
        selected = nil
        message = correct ? "Doğru ✓" : "Tekrar dene"
        m.change { db in
            db.record(word.id, grade: nil)
            db.record(word.id, grade: correct ? 2 : 0)
            if correct {
                db.session?.scores[word.id] = s.mistakes.contains(word.id) ? 0 : 2
                if s.scores.count+1 == s.ids.count { db.session?.finished = true }
            } else { db.session?.mistakes.insert(word.id) }
        }
    }
}

struct Summary: View {
    @EnvironmentObject var m: Model
    let session: Session
    var body: some View {
        let words = m.db.words.filter { session.scores[$0.id] != nil }
        List {
            Section("Oturum sonucu") {
                Text("\(words.count) yanıt · \(session.ids.count - words.count) boş").font(.headline)
                if session.type == 3 { Text("Eşleştirmede ilk deneme sayılır.").font(.footnote) }
            }
            group("Doğru", words.filter { (session.scores[$0.id] ?? 0) > 0 })
            group("Yanlış", words.filter { session.scores[$0.id] == 0 })
            group("Öğrenilen", words.filter(\.learned))
            group("Tekrar çalış", words.filter { (session.scores[$0.id] ?? 0) < 2 })
        }
    }
    func group(_ title: String,_ words: [Word]) -> some View {
        DisclosureGroup("\(title) · \(words.count)") {
            ForEach(words) { w in Text("\(w.en) · \(w.tr)") }
        }
    }
}
