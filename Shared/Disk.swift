import Foundation
import SQLite3

// Row zero contains library metadata. Ordered word rows are changed independently.
// BEGIN IMMEDIATE protects against competing edits from the app and its extension.
enum Disk {
    static func url(_ file: String) throws -> URL {
        try Store.file(file).deletingPathExtension().appendingPathExtension("sqlite")
    }
    private static let lock = NSLock()
    private static var cache: (URL, Library)?

    static func update(file: String = "library.json", _ edit: ((inout Library) throws -> Void)? = nil) throws -> Library {
        lock.lock()
        defer { lock.unlock() }
        let path = try url(file)
        var handle: OpaquePointer?
        let result = sqlite3_open(path.path, &handle)
        defer { sqlite3_close(handle) }
        guard result == SQLITE_OK, let db = handle else { throw FlowError("Arşiv açılamadı.") }
        sqlite3_busy_timeout(db, 2000)
        func failure() -> FlowError { FlowError("Arşiv hatası · " + String(cString: sqlite3_errmsg(db))) }
        func execute(_ query: String) throws {
            guard sqlite3_exec(db, query, nil, nil, nil) == SQLITE_OK else { throw failure() }
        }
        func prepare(_ query: String) throws -> OpaquePointer {
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db,query,-1,&statement,nil) == SQLITE_OK, let statement else { throw failure() }
            return statement
        }
        let decoder = JSONDecoder()
        func decode<T: Decodable>(_ type: T.Type, _ statement: OpaquePointer) throws -> T {
            guard let bytes = sqlite3_column_blob(statement,1) else { throw FlowError("Boş kayıt bulundu.") }
            let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement,1)))
            return try decoder.decode(T.self, from: data)
        }
        func read() throws -> Library? {
            let stmt = try prepare("SELECT n,data FROM archive ORDER BY n")
            defer { sqlite3_finalize(stmt) }
            let first = sqlite3_step(stmt)
            if first == SQLITE_DONE { return nil }
            guard first == SQLITE_ROW, sqlite3_column_int64(stmt,0) == 0 else { throw failure() }
            var meta = try decode(Library.self,stmt)
            if let (other, saved) = cache, other == path, saved.revision == meta.revision {
                return saved
            }
            while true {
                let step = sqlite3_step(stmt)
                if step == SQLITE_DONE { return meta }
                guard step == SQLITE_ROW, sqlite3_column_int64(stmt,0) == Int64(meta.words.count+1) else { throw failure() }
                meta.words.append(try decode(Word.self,stmt))
            }
        }

        try execute("BEGIN IMMEDIATE")
        do {
            try execute("CREATE TABLE IF NOT EXISTS archive (n INTEGER PRIMARY KEY, data BLOB NOT NULL)")
            let existing = try read()
            var library: Library
            if let existing { library = existing }
            else if FileManager.default.fileExists(atPath: try Store.file(file).path) {
                library = try decoder.decode(Library.self, from: Data(contentsOf: Store.file(file)))
                try library.validate()
            } else { library = try Library.initial() }
            if let edit { try edit(&library) }
            if existing == nil || edit != nil {
                library.revision = UUID()
                let stmt = try prepare("INSERT OR REPLACE INTO archive(n,data) VALUES(?,?)")
                defer { sqlite3_finalize(stmt) }
                let encoder = JSONEncoder()
                func save<T: Encodable>(_ value: T, at index: Int) throws {
                    let data = try encoder.encode(value)
                    sqlite3_reset(stmt)
                    guard sqlite3_bind_int64(stmt,1,Int64(index)) == SQLITE_OK else { throw failure() }
                    let success = data.withUnsafeBytes { bytes in
                        sqlite3_bind_blob64(stmt,2,bytes.baseAddress,UInt64(bytes.count),unsafeBitCast(-1,to: sqlite3_destructor_type.self)) == SQLITE_OK
                    }
                    guard success, sqlite3_step(stmt) == SQLITE_DONE else { throw failure() }
                }
                var metadata = library
                metadata.words = []
                try save(metadata, at: 0)
                for i in library.words.indices {
                    if let existing, existing.words.indices.contains(i), existing.words[i] == library.words[i] { continue }
                    try save(library.words[i], at: i+1)
                }
                if (existing?.words.count ?? 0) > library.words.count {
                    try execute("DELETE FROM archive WHERE n > \(library.words.count)")
                }
            }
            try execute("COMMIT")
            cache = (path,library)
            return library
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }
}
