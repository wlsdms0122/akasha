//
//  Database.swift
//  SQLiteKit
//

import SQLite3

/// The handle a transaction lends to its body. It is valid only inside that body.
public final class Database {
    // MARK: - Property
    /// SQLite copies a value bound with this destructor before the call returns.
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    
    /// Waiting is SQLite's busy timeout; the longest it takes stands for waiting as long as the other connection
    /// holds its lock.
    var waitsWhenBusy = true {
        didSet {
            sqlite3_busy_timeout(handle, waitsWhenBusy ? Int32.max : 0)
        }
    }
    
    var isInsideTransaction: Bool {
        sqlite3_get_autocommit(handle) == 0
    }
    
    private let handle: OpaquePointer
    
    // MARK: - Initializer
    init(path: String, creating: Bool) throws(DatabaseError) {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | (creating ? SQLITE_OPEN_CREATE : 0)
        let code = sqlite3_open_v2(path, &handle, flags, nil)
        guard let handle else { throw DatabaseError(code: code, message: "no memory for a connection") }
        guard code == SQLITE_OK else {
            let error = DatabaseError(code: code, message: String(cString: sqlite3_errmsg(handle)))
            sqlite3_close_v2(handle)
            throw error
        }
        
        self.handle = handle
        sqlite3_busy_timeout(handle, Int32.max)
    }
    
    // MARK: - Public
    /// Runs one statement. `arguments` fill its placeholders `?1`, `?2` and so on.
    public func execute(_ statement: String, _ arguments: [Value] = []) throws(DatabaseError) {
        _ = try fetch(statement, arguments)
    }
    
    /// The rows one statement gives, copied out of it.
    public func fetch(_ statement: String, _ arguments: [Value] = []) throws(DatabaseError) -> [Row] {
        var prepared: OpaquePointer?
        let code = sqlite3_prepare_v2(handle, statement, -1, &prepared, nil)
        guard code == SQLITE_OK, let prepared else { throw error(code) }
        defer {
            sqlite3_finalize(prepared)
        }
        
        for (index, argument) in arguments.enumerated() {
            let code = bind(argument, at: Int32(index + 1), in: prepared)
            guard code == SQLITE_OK else { throw error(code) }
        }
        
        let indexes = 0..<sqlite3_column_count(prepared)
        let columns = indexes.map { String(cString: sqlite3_column_name(prepared, $0)) }
        var rows: [Row] = []
        var step = sqlite3_step(prepared)
        while step == SQLITE_ROW {
            rows.append(Row(columns: columns, values: indexes.map { value(at: $0, in: prepared) }))
            step = sqlite3_step(prepared)
        }
        guard step == SQLITE_DONE else { throw error(step) }
        
        return rows
    }
    
    // MARK: - Private
    private func bind(_ value: Value, at index: Int32, in prepared: OpaquePointer) -> Int32 {
        switch value {
        case .null:
            return sqlite3_bind_null(prepared, index)
            
        case let .integer(number):
            return sqlite3_bind_int64(prepared, index, number)
            
        case let .real(number):
            return sqlite3_bind_double(prepared, index, number)
            
        case let .text(bytes):
            // An empty array may have no address, and SQLite binds a null address as NULL rather than as a value.
            guard !bytes.isEmpty else { return sqlite3_bind_text(prepared, index, "", 0, Self.transient) }
            
            return bytes.withUnsafeBytes { buffer in
                let start = buffer.baseAddress?.assumingMemoryBound(to: CChar.self)
                let count = UInt64(buffer.count)
                return sqlite3_bind_text64(prepared, index, start, count, Self.transient, UInt8(SQLITE_UTF8))
            }
            
        case let .blob(bytes):
            guard !bytes.isEmpty else { return sqlite3_bind_zeroblob(prepared, index, 0) }
            
            return bytes.withUnsafeBytes { buffer in
                sqlite3_bind_blob64(prepared, index, buffer.baseAddress, UInt64(buffer.count), Self.transient)
            }
        }
    }
    
    private func value(at column: Int32, in prepared: OpaquePointer) -> Value {
        switch sqlite3_column_type(prepared, column) {
        case SQLITE_INTEGER:
            return .integer(sqlite3_column_int64(prepared, column))
            
        case SQLITE_FLOAT:
            return .real(sqlite3_column_double(prepared, column))
            
        case SQLITE_TEXT:
            guard let start = sqlite3_column_text(prepared, column) else { return .text([]) }
            
            let count = Int(sqlite3_column_bytes(prepared, column))
            return .text(Array(UnsafeBufferPointer(start: start, count: count)))
            
        case SQLITE_BLOB:
            guard let start = sqlite3_column_blob(prepared, column) else { return .blob([]) }
            
            let count = Int(sqlite3_column_bytes(prepared, column))
            return .blob(Array(UnsafeRawBufferPointer(start: start, count: count)))
            
        default:
            return .null
        }
    }
    
    private func error(_ code: Int32) -> DatabaseError {
        DatabaseError(code: code, message: String(cString: sqlite3_errmsg(handle)))
    }
    
    deinit {
        // Closing a connection rolls back the transaction it holds open.
        sqlite3_close_v2(handle)
    }
}
