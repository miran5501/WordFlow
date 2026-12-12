import SwiftUI
import UniformTypeIdentifiers

func readFile(_ url: URL) throws -> Data {
    let access = url.startAccessingSecurityScopedResource()
    defer { if access { url.stopAccessingSecurityScopedResource() } }
    return try Data(contentsOf: url, options: .mappedIfSafe)
}

struct ImportView: View {
    @EnvironmentObject var m: Model
    @Environment(\.dismiss) var dismiss
    @State private var input = ""
    @State private var list = ""
    @State private var picker = false
    @State private var busy = false
    @State private var separator = 0
    @State private var policy = 0
    @State private var table = TableHolder()
    @State private var preview: [Word] = []
    @State private var errors: [Int] = []
    @State private var duplicates = 0
    struct TableHolder { var value: Table? }

    var body: some View {
        Form {
            Section("CSV · TXT · TSV · Anki metni · JSON") {
                Button("Dosyalar’dan seç", systemImage: "folder") { picker = true }
                PasteButton(payloadType: String.self) { items in input = items.joined(separator: "\n"); reset() }
                if input.count < 15000 {
                    TextEditor(text: $input).frame(minHeight: 95).autocorrectionDisabled()
                        .onChange(of: input) { _,_ in reset() }
                } else { Text("\(input.utf8.count) bayt okundu") }
                Choices("Ayraç", $separator, ["Otomatik","Virgül","Noktalı virgül","Sekme"])
                    .onChange(of: separator) { _,_ in reset() }
                Button("Sütunları bul") { parse() }.disabled(input.clean.isEmpty)
            }
            if let t = table.value {
                Section("Sütunları eşleştir") {
                    Toggle("İlk satır başlık", isOn: Binding(get: { t.header }, set: { v in table.value?.header = v; preview = []; errors = [] }))
                    ForEach(Table.labels.indices, id: \.self) { i in
                        Picker(Table.labels[i], selection: Binding(get: { t.mapping[i] }, set: { v in
                            table.value?.mapping[i] = v; preview = []; errors = []
                        })) {
                            Text("Yok").tag(-1)
                            ForEach(0..<t.width, id: \.self) { n in Text("\(n+1) · \(t.rows[0][n].prefix(30))").tag(n) }
                        }
                    }
                    Button("Önizle") { check(t) }
                }
            }
            if !errors.isEmpty {
                Section("Atlanacak kayıtlar · \(errors.count)") {
                    Text(errors.prefix(100).map { String($0) }.joined(separator: ", "))
                    Text("İki zorunlu alanı ve sütun sayısını kontrol edin. İlk 100 hata gösterilir.")
                }
            }
            if !preview.isEmpty {
                Section("\(preview.count) geçerli · \(duplicates) tekrar") {
                    ForEach(preview.prefix(8)) { word in
                        VStack(alignment: .leading) {
                            Text(word.en).bold(); Text(word.tr)
                            if !word.example.isEmpty { Text(word.example).font(.caption) }
                        }
                    }
                    ListPicker(value: $list, all: false)
                    Choices("Tekrarlar", $policy, ["Atla","Güncelle","Yeniden ekle"])
                    Button("Geçerli kayıtları içe aktar") {
                        if m.change({ db in db.merge(preview, list: list, policy: policy) }) { dismiss() }
                    }.disabled(list.isEmpty)
                }
            }
        }
        .disabled(busy)
        .overlay { if busy { ProgressView() } }
        .navigationTitle("İçe aktar")
        .toolbar { Button("Kapat") { dismiss() } }
        .onAppear {
            list = m.db.lists.first ?? ""
            if let url = m.incoming { load(url) }
        }
        .fileImporter(isPresented: $picker, allowedContentTypes: [.data]) { result in
            switch result {
            case .success(let url): load(url)
            case .failure(let error): m.error = error.localizedDescription
            }
        }
    }
    func reset() { table.value = nil; preview = []; errors = [] }
    func load(_ url: URL) {
        busy = true
        Task {
            defer { busy = false }
            do {
                let data = try await Task.detached { try readFile(url) }.value
                guard let s = String(data: data, encoding: .utf8) else { throw FlowError("Dosyayı UTF-8 olarak kaydedin.") }
                reset(); input = s
            } catch { m.error = error.localizedDescription }
        }
    }
    func parse() {
        let raw = input
        let separators: [Character?] = [nil, ",", ";", "\t"]
        let sep = separators[separator]
        reset(); busy = true
        Task {
            defer { busy = false }
            do { table.value = try await Task.detached { try Table(raw, separator: sep) }.value }
            catch { m.error = error.localizedDescription }
        }
    }
    func check(_ t: Table) {
        busy = true
        let old = m.db.words
        Task {
            defer { busy = false }
            do {
                let r = try await Task.detached { () -> ([Word],[Int],Int) in
                    let result = try t.preview()
                    var keys = Set(old.map { $0.en.normalized })
                    let repeats = result.words.reduce(0) { $0 + (keys.insert($1.en.normalized).inserted ? 0 : 1) }
                    return (result.words,result.errors,repeats)
                }.value
                preview = r.0; errors = r.1; duplicates = r.2
                if preview.isEmpty && errors.isEmpty { m.error = "İçe aktarılacak kayıt yok." }
            } catch { m.error = error.localizedDescription }
        }
    }
}

struct ExportFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json,.commaSeparatedText,.plainText] }
    var data: Data
    init(_ value: Data) { data = value }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct Backups: View {
    @EnvironmentObject var m: Model
    @State private var list = ""
    @State private var name = ""
    @State private var format = 0
    @State private var document: ExportFile?
    @State private var type: UTType = .json
    @State private var exporting = false
    @State private var restoring = false
    @State private var confirm = false
    @State private var pending: Library?
    var body: some View {
        Form {
            Section("Kelime dosyası") {
                ListPicker(value: $list)
                Choices("Biçim", $format, ["CSV","TXT (sekme)","JSON"])
                Button("Dışa aktar") { export(false) }
            }
            Section("Tam yedek") {
                Button("JSON yedeğini Dosyalar’a kaydet") { export(true) }
                Button("Yedekten geri yükle") { restoring = true }
                Button("Geri yükleme öncesine dön") {
                    do { try prepare(Data(contentsOf: Store.file("previous.json"))) }
                    catch { m.error = "Okunabilir önceki yedek yok." }
                }
                Text("Tam yedek tüm kelimeleri, listeleri, tekrarları, açık oturumu ve widget profillerini içerir. Uygulamayı silmek yerel verileri silebilir. Güncellemeden önce yedeği uygulama klasörünün dışında saklayın.").font(.footnote)
            }
        }
        .navigationTitle("Dosyalar ve yedek")
        .fileExporter(isPresented: $exporting, document: document, contentType: type, defaultFilename: name) { result in
            if case .failure(let e) = result { m.error = e.localizedDescription }
            document = nil
        }
        .fileImporter(isPresented: $restoring, allowedContentTypes: [.json]) { result in
            do { try prepare(readFile(result.get())) } catch { m.error = error.localizedDescription }
        }
        .confirmationDialog("Mevcut arşiv \(pending?.words.count ?? 0) kelimelik yedekle değişsin mi?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Değiştir", role: .destructive) {
                if let saved = pending {
                    m.change { db in try Store.write(db, to: "previous.json"); db = saved }
                    list = ""
                }
            }
        }
    }
    func prepare(_ data: Data) throws {
        let saved = try JSONDecoder().decode(Library.self, from: data)
        try saved.validate()
        pending = saved; confirm = true
    }
    func export(_ full: Bool) {
        do {
            let db = try Disk.update()
            type = full ? .json : [UTType.commaSeparatedText,.plainText,.json][format]
            name = full ? "WordFlow-Yedek" : "WordFlow-Kelimeler"
            let data = try full ? JSONEncoder().encode(db) : Table.export(db.words.filter { list.isEmpty || $0.lists.contains(list) }, format: format)
            document = ExportFile(data); exporting = true
        } catch { m.error = error.localizedDescription }
    }
}
