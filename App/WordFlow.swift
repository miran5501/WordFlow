import SwiftUI
import WidgetKit
import AVFoundation

@MainActor
final class Model: ObservableObject {
    @Published var db = Library()
    @Published var error: String?
    @Published var tab = 0
    @Published var playing = false
    @Published var incoming: URL?
    @Published var quickFilter = 0
    private let voice = AVSpeechSynthesizer()
    private var pendingReload: Task<Void,Never>?

    func load() {
        do { db = try Disk.update() }
        catch { self.error = error.localizedDescription }
    }

    @discardableResult
    func change(_ edit: @escaping (inout Library) throws -> Void) -> Bool {
        do {
            db = try Disk.update(file: "library.json", edit)
            pendingReload?.cancel()
            pendingReload = Task {
                try? await Task.sleep(for: .milliseconds(450))
                if !Task.isCancelled { WidgetCenter.shared.reloadAllTimelines() }
            }
            return true
        } catch { self.error = error.localizedDescription; return false }
    }

    func say(_ text: String) {
        let defaults = UserDefaults.standard
        let lang = defaults.string(forKey: "voice") ?? "en-US"
        guard let speaker = AVSpeechSynthesisVoice.speechVoices().first(where: { $0.language == lang }) else {
            error = "Bu ses cihazda yok. Ayarlar → Erişilebilirlik → Seslendirilen İçerik bölümünden İngilizce sesi indirin."
            return
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = speaker
        let rate = defaults.float(forKey: "rate")
        utterance.rate = rate == 0 ? 0.47 : rate
        voice.stopSpeaking(at: .immediate)
        voice.speak(utterance)
    }
    func stop() { voice.stopSpeaking(at: .immediate) }
}

@main
struct WordFlow: App {
    @StateObject private var model = Model()
    @Environment(\.scenePhase) private var phase
    @AppStorage("appearance") private var appearance = 0
    var body: some Scene {
        WindowGroup {
            TabView(selection: $model.tab) {
                NavigationStack { Home() }.tabItem { Label("Ana Sayfa", systemImage: "house.fill") }.tag(0)
                NavigationStack { Vocabulary() }.tabItem { Label("Kelimeler", systemImage: "books.vertical.fill") }.tag(1)
                NavigationStack { StudySetup() }.tabItem { Label("Çalış", systemImage: "rectangle.stack.fill") }.tag(2)
                NavigationStack { Profiles() }.tabItem { Label("Widget", systemImage: "square.grid.2x2.fill") }.tag(3)
                NavigationStack { Preferences() }.tabItem { Label("Ayarlar", systemImage: "gearshape.fill") }.tag(4)
            }
            .tint(.teal)
            .preferredColorScheme(appearance == 0 ? nil : appearance == 1 ? .light : .dark)
            .onAppear { model.load() }
            .onChange(of: phase) { _, state in if state == .active { model.load() } }
            .onOpenURL { url in model.incoming = url; model.tab = 1 }
            .fullScreenCover(isPresented: $model.playing) { StudyRoom().flowAlert() }
            .flowAlert()
            .environmentObject(model)
        }
    }
}
struct FailureAlert: ViewModifier {
    @EnvironmentObject var model: Model
    func body(content: Content) -> some View {
        content.alert("WordFlow", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("Tamam", role: .cancel) {}
        } message: { Text(model.error ?? "") }
    }
}

extension View {
    func flowAlert() -> some View { modifier(FailureAlert()) }
}

struct Choices: View {
    let title: String
    @Binding var value: Int
    let items: [String]
    init(_ title: String, _ value: Binding<Int>, _ items: [String]) {
        self.title = title; _value = value; self.items = items
    }
    var body: some View {
        Picker(title, selection: $value) {
            ForEach(items.indices, id: \.self) { i in Text(items[i]).tag(i) }
        }
    }
}

struct ListPicker: View {
    @EnvironmentObject var model: Model
    @Binding var value: String
    var all = true
    var body: some View {
        Picker("Liste", selection: $value) {
            if all { Text("Tümü").tag("") }
            ForEach(model.db.lists, id: \.self) { Text($0).tag($0) }
        }
    }
}
