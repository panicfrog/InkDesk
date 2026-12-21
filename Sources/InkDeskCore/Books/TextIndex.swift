import Foundation
import SQLite3

package final class TextIndex {
    var db: OpaquePointer?
    static let issue = BookError(L10n.indexError)
    package init(_ dir: URL, readOnly: Bool = false) throws {
        let flags = readOnly ? SQLITE_OPEN_READONLY : SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE
        guard sqlite3_open_v2(dir.appendingPathComponent("text.sqlite").path, &db, flags, nil) == SQLITE_OK
        else { throw Self.issue }
    }
    deinit { sqlite3_close(db) }
    func statement(_ sql: String) throws -> OpaquePointer {
        var q: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &q, nil) == SQLITE_OK, let q else { throw Self.issue }
        return q
    }
    func bind(_ q: OpaquePointer, _ value: String) {
        _ = sqlite3_bind_text(q, 1, value, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
    }
    func fill(_ values: [String]) throws {
        guard
            sqlite3_exec(
                db, "CREATE VIRTUAL TABLE pages USING fts5(body,tokenize='trigram'); BEGIN", nil, nil, nil)
                == SQLITE_OK
        else { throw Self.issue }
        let q = try statement("INSERT INTO pages(body) VALUES(?)")
        defer { sqlite3_finalize(q) }
        for value in values {
            bind(q, value)
            guard sqlite3_step(q) == SQLITE_DONE else { throw Self.issue }
            sqlite3_reset(q)
        }
        guard sqlite3_exec(db, "COMMIT", nil, nil, nil) == SQLITE_OK else { throw Self.issue }
    }
    package func chapter(_ n: Int) throws -> String {
        let q = try statement("SELECT body FROM pages WHERE rowid=?")
        defer { sqlite3_finalize(q) }
        sqlite3_bind_int64(q, 1, Int64(n + 1))
        guard sqlite3_step(q) == SQLITE_ROW, let s = sqlite3_column_text(q, 0) else { throw Self.issue }
        return String(cString: s)
    }
    package func search(_ raw: String, id: String, limit: Int = 24) throws -> [BookHit] {
        let word = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(100))
        if word.isEmpty { return [] }
        let fts = word.count >= 3
        let q = try statement(
            "SELECT rowid,body FROM pages WHERE " + (fts ? "pages MATCH ?" : "instr(lower(body),lower(?))>0")
                + " ORDER BY rowid LIMIT " + String(limit))
        defer { sqlite3_finalize(q) }
        bind(q, fts ? "\"" + word.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : word)
        var hits = [BookHit]()
        while sqlite3_step(q) == SQLITE_ROW, let s = sqlite3_column_text(q, 1) {
            try Task.checkCancellation()
            let str = String(cString: s)
            guard let match = str.range(of: word, options: .caseInsensitive) else { continue }
            let start =
                str.index(match.lowerBound, offsetBy: -14, limitedBy: str.startIndex) ?? str.startIndex
            hits.append(
                BookHit(
                    volume: id, section: Int(sqlite3_column_int64(q, 0)) - 1,
                    preview: String(str[start...].prefix(64)).replacingOccurrences(of: "\n", with: " ")))
        }
        return hits
    }
}
