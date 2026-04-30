import Foundation
import SQLite3

// SQLite uses these sentinels for sqlite3_bind_text destructor argument.
// SQLITE_TRANSIENT means SQLite makes its own copy of the buffer before
// returning, so we don't need to keep our Swift String alive ourselves.
private let SQLITE_TRANSIENT = unsafeBitCast(
    OpaquePointer(bitPattern: -1),
    to: sqlite3_destructor_type.self
)

/// Read-only SQLite C-API wrapper.
///
/// Phase 3B uses this to pull historical F1 data out of the bundled
/// `PitlineArchive.sqlite`. The connection itself is not Sendable; pin it
/// to MainActor at the call site (we only read at app start in
/// `LocalRepository.init`, so MainActor is fine).
final class SQLiteConnection {
    private var db: OpaquePointer?

    /// Opens the sqlite file at `url` in read-only mode.
    /// Returns `nil` if the file doesn't exist or cannot be opened.
    init?(url: URL) {
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        let result = sqlite3_open_v2(url.path, &db, flags, nil)
        guard result == SQLITE_OK else {
            sqlite3_close(db)
            db = nil
            return nil
        }
    }

    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    /// Bind value variants. Add cases as needed; integer + text covers our
    /// current Phase 3B query surface.
    enum BindValue {
        case text(String)
        case int(Int)
    }

    /// Run a SELECT and reduce each row through `read`. Returns an empty
    /// array if the prepare or step fails. Any per-row decoding errors must
    /// be handled inside `read`.
    func query<T>(_ sql: String,
                  bind: [BindValue] = [],
                  read: (Row) -> T) -> [T] {
        guard let db else { return [] }

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            sqlite3_finalize(statement)
            return []
        }
        defer { sqlite3_finalize(statement) }

        for (index, value) in bind.enumerated() {
            let position = Int32(index + 1)
            switch value {
            case .text(let s):
                _ = sqlite3_bind_text(statement, position, s, -1, SQLITE_TRANSIENT)
            case .int(let n):
                _ = sqlite3_bind_int64(statement, position, Int64(n))
            }
        }

        var results: [T] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let stmt = statement {
                results.append(read(Row(stmt: stmt)))
            }
        }
        return results
    }

    /// Light wrapper over a single result row, exposing typed column access
    /// with `nil` returned for `NULL` cells.
    struct Row {
        let stmt: OpaquePointer

        func text(_ index: Int32) -> String? {
            guard sqlite3_column_type(stmt, index) != SQLITE_NULL,
                  let cstr = sqlite3_column_text(stmt, index) else {
                return nil
            }
            return String(cString: cstr)
        }

        func int(_ index: Int32) -> Int? {
            guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
            return Int(sqlite3_column_int64(stmt, index))
        }

        func double(_ index: Int32) -> Double? {
            guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
            return sqlite3_column_double(stmt, index)
        }
    }
}
