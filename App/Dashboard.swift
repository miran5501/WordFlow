import SwiftUI
import Charts
import UserNotifications

struct Home: View {
    @EnvironmentObject var m: Model
    @AppStorage("goal") var goal = 10
    var today: Date { Calendar.current.startOfDay(for: Date()) }
    func day(_ offset: Int) -> Date { Calendar.current.date(byAdding: .day, value: offset, to: today) ?? today }
    var streak: Int {
        var i = m.db.history[today]?.studied.isEmpty == false ? 0 : 1
        let start = i
        while m.db.history[day(-i)]?.studied.isEmpty == false { i += 1 }
        return i - start
    }
    var body: some View {
        let current = m.db.history[today] ?? Day()
        let due = m.db.words.filter(\.ready)
        let total = m.db.words.count
        let learned = m.db.words.filter(\.learned).count
        let right = m.db.words.reduce(0) { $0 + $1.right }
        let wrong = m.db.words.reduce(0) { $0 + $1.wrong }
        let seconds = m.db.history.values.reduce(0) { $0 + $1.seconds }
        List {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Label("GÜNLÜK HEDEF", systemImage: "scope").font(.caption.bold())
                    Text("\(current.learned.count) / \(goal) kelime").font(.largeTitle.bold())
                    ProgressView(value: Double(min(goal,current.learned.count)), total: Double(max(goal,1))).tint(.mint)
                    Text("\(current.studied.count) çalışıldı    ·    \(streak) gün seri").font(.subheadline)
                    HStack {
                        Button("Hızlı çalış") { quick(dueOnly: false) }.buttonStyle(.borderedProminent).tint(.teal)
                        if m.db.session?.finished == false {
                            Button("Devam et") { m.playing = true }.buttonStyle(.bordered)
                        }
                    }
                }
                .padding(20).frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(.white)
                .background(LinearGradient(colors: [Color(hex: "10444B"),Color(hex: "142645")], startPoint: .topLeading,endPoint: .bottomTrailing))
                .listRowInsets(EdgeInsets())
            }
            Section("Tekrar zamanı · \(due.count)") {
                if due.isEmpty { Text("Bekleyen tekrar yok").foregroundStyle(.secondary) }
                else {
                    Button("Tekrarları çalış") { quick(dueOnly: true) }.buttonStyle(.borderless)
                    DisclosureGroup("Kelimeleri göster") {
                        ForEach(due) { w in Text(w.en) }
                    }
                }
            }
            Section("Son 7 gün") {
                Chart(Array(-6...0), id: \.self) { offset in
                    let date = day(offset)
                    BarMark(x: .value("Gün",date,unit: .day), y: .value("Çalışılan",m.db.history[date]?.studied.count ?? 0))
                        .foregroundStyle(.teal).cornerRadius(5)
                }.frame(height: 140)
                LabeledContent("Bugün", value: "\(current.right) doğru · \(current.wrong) yanlış")
                LabeledContent("Haftalık yanıt", value: "\(weekCount)")
            }
            Section("Genel") {
                LabeledContent("Toplam", value: "\(total)")
                LabeledContent("Öğrenilen / kalan", value: "\(learned) / \(total-learned)")
                LabeledContent("Doğru / yanlış", value: "\(right) / \(wrong)")
                LabeledContent("Başarı", value: right+wrong == 0 ? "—" : "%\(Int(Double(right) / Double(right+wrong) * 100))")
                LabeledContent("Çalışma süresi", value: "\(seconds/3600) sa \(seconds/60%60) dk \(seconds%60) sn")
            }
            Section("Listeler") {
                ForEach(m.db.lists, id: \.self) { name in
                    let words = m.db.words.filter { $0.lists.contains(name) }
                    let known = words.filter(\.learned).count
                    VStack {
                        LabeledContent(name, value: "\(known) / \(words.count)")
                        ProgressView(value: Double(known), total: Double(max(1,words.count)))
                    }
                }
            }
        }
        .navigationTitle("WordFlow")
    }
    var weekCount: Int {
        var sum = 0
        for n in -6...0 {
            if let stats = m.db.history[day(n)] { sum += stats.right + stats.wrong }
        }
        return sum
    }
    func quick(dueOnly: Bool) {
        if m.db.session?.finished == false { m.quickFilter = dueOnly ? 7 : 4; m.tab = 2; return }
        let style = Style(order: dueOnly ? 7 : 1)
        let ids = style.selected(m.db.words).prefix(10).map(\.id)
        if ids.isEmpty { m.tab = 1; return }
        if m.change({ $0.session = Session(ids: ids, type: 0, reverse: false, style: style) }) { m.playing = true }
    }
}

struct Preferences: View {
    @EnvironmentObject var m: Model
    @AppStorage("appearance") var appearance = 0
    @AppStorage("goal") var goal = 10
    @AppStorage("voice") var voice = "en-US"
    @AppStorage("rate") var rate = 0.47
    @AppStorage("autoRead") var autoRead = false
    @AppStorage("reminder") var reminder = false
    @AppStorage("remindTime") var time = Date().timeIntervalSince1970
    @State private var status = ""
    @State private var testName = ""
    var body: some View {
        Form {
            Section {
                Choices("Görünüm", $appearance, ["Sistem","Açık","Koyu"])
                Stepper("Günlük hedef · \(goal)", value: $goal, in: 1...10000)
                NavigationLink("Dışa aktarma ve yedekleme") { Backups() }
            }
            Section("Telaffuz") {
                Picker("Aksan", selection: $voice) {
                    Text("Amerikan").tag("en-US")
                    Text("İngiliz").tag("en-GB")
                }
                Toggle("Otomatik oku", isOn: $autoRead)
                Slider(value: $rate, in: 0.25...0.6, step: 0.01) { Text("Hız") }
                Button("Sesi dene") { m.say("A little practice every day.") }
            }
            Section("Yerel hatırlatma") {
                DatePicker("Her gün", selection: Binding(get: { Date(timeIntervalSince1970: time) }, set: { time = $0.timeIntervalSince1970 }), displayedComponents: .hourAndMinute)
                Button(reminder ? "Saati güncelle" : "Hatırlatma kur") { schedule() }
                if reminder {
                    Button("Kapat",role: .destructive) {
                        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["practice"])
                        reminder = false; status = ""
                    }
                }
                if !status.isEmpty { Text(status) }
            }
            Section("iPhone bağlantı testi") {
                Text(Store.group == nil ? "Ayrı depolar · elle aktarım" : "Grup dizini bulundu · iki yönü test edin")
                if Store.group != nil {
                    Button("Benzersiz test profili oluştur") {
                        let code = String(UUID().uuidString.prefix(5))
                        let name = "Test \(code)"
                        let a = Word(en: "Harbor \(code)", tr: "Liman \(code)", lists: [name])
                        let b = Word(en: "River \(code)", tr: "Nehir \(code)", lists: [name])
                        if m.change({ db in
                            db.words += [a,b]; db.lists.append(name); db.profiles[name] = Style(list: name); db.testID = a.id
                        }) { testName = name }
                    }
                    if !testName.isEmpty { Text("Widget profil adı · \(testName)").textSelection(.enabled) }
                    Text("Profil adını widget düzenleyicisine yazın. Aktarım boş kalsın. Harbor kartını çevirip sağ oka basın. Widget sekmesinde test profilini seçip sonucu okuyun.")
                }
            }
        }.navigationTitle("Ayarlar")
    }
    func schedule() {
        Task {
            do {
                let center = UNUserNotificationCenter.current()
                guard try await center.requestAuthorization(options: [.alert,.sound]) else { throw FlowError("Bildirim izni kapalı. Ayarlar’dan izin verin.") }
                let content = UNMutableNotificationContent()
                content.title = "WordFlow"; content.body = "Bugünkü kelimelerini tekrar et."; content.sound = .default
                let parts = Calendar.current.dateComponents([.hour,.minute], from: Date(timeIntervalSince1970: time))
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
                try await center.add(UNNotificationRequest(identifier: "practice", content: content, trigger: trigger))
                reminder = true; status = "Günlük hatırlatma kuruldu."
            } catch { m.error = error.localizedDescription }
        }
    }
}
