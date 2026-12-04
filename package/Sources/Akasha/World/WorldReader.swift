//
//  WorldReader.swift
//  Akasha
//

import Foundation

// Reads the world's tables within the transaction its caller holds, and refuses a bundle that is not a world
// (AKASHA-7) with every fault it finds.
struct WorldReader {
    // MARK: - Property
    private let database: Database
    private let parser = JSONParser()
    
    // MARK: - Initializer
    init(database: Database) {
        self.database = database
    }
    
    // MARK: - Public
    func read() throws -> World {
        var reasons: [ShapeReason] = []
        let akasha = try rows(of: "akasha", columns: ["version"], reasons: &reasons)
        try refuseLaterVersion(akasha)
        
        let recordRows = try rows(of: "records", columns: ["id", "record"], reasons: &reasons)
        let logRows = try rows(
            of: "log",
            columns: ["batch", "rationale", "ops", "added", "replaced", "deleted"],
            reasons: &reasons
        )
        let version = akashaVersion(of: akasha, reasons: &reasons)
        let records = self.records(of: recordRows ?? [], reasons: &reasons)
        let entries = self.entries(of: logRows ?? [], reasons: &reasons)
        guard reasons.isEmpty, let version else { throw ShapeRefusal(reasons: reasons) }
        
        return World(version: version, records: records, log: entries)
    }
    
    // MARK: - Private
    // A world later than the implementation is read no further, since its other tables may be of a later form.
    private func refuseLaterVersion(_ rows: [[String: DatabaseValue]]?) throws(ShapeRefusal) {
        guard let rows, rows.count == 1, let value = rows[0]["version"], let later = version(value),
            later > .implementation
        else {
            return
        }
        
        throw ShapeRefusal(reasons: [ShapeReason(file: "akasha", field: "/version", problem: .version)])
    }
    
    // The rows of a table of the world, each by the names of the columns it holds of `columns`; `nil` where the
    // table is missing. A name is SQLite's, the same however the case of its ASCII letters is written.
    private func rows(
        of table: String,
        columns: [String],
        reasons: inout [ShapeReason]
    ) throws(DatabaseError) -> [[String: DatabaseValue]]? {
        let found = try database.execute(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?1 COLLATE NOCASE",
            [DatabaseValue(table)]
        )
        guard !found.isEmpty else {
            reasons.append(ShapeReason(file: table, field: "", problem: .missing))
            return nil
        }
        
        let declared = try database.execute("SELECT name FROM pragma_table_xinfo(?1)", [DatabaseValue(table)])
            .compactMap { $0.first.flatMap(text) }
        let held = columns.filter { column in declared.contains { isSameName($0, column) } }
        for column in columns where !held.contains(column) {
            reasons.append(ShapeReason(file: table, field: "/\(column)", problem: .missing))
        }
        for column in declared where !columns.contains(where: { isSameName($0, column) }) {
            reasons.append(ShapeReason(file: table, field: pointer(column), problem: .extra))
        }
        
        let selection = held.isEmpty ? "1" : held.map { "\"\($0)\"" }.joined(separator: ", ")
        
        return try database.execute("SELECT \(selection) FROM \"\(table)\"").map { row in
            Dictionary(uniqueKeysWithValues: zip(held, row))
        }
    }
    
    private func akashaVersion(of rows: [[String: DatabaseValue]]?, reasons: inout [ShapeReason]) -> Version? {
        guard let rows else { return nil }
        
        if rows.count != 1 {
            reasons.append(ShapeReason(file: "akasha", field: "", problem: .form))
        }
        let versions = rows.map { field("version", of: $0, file: "akasha", reasons: &reasons, reading: version) }
        guard rows.count == 1 else { return nil }
        
        return versions[0]
    }
    
    private func records(of rows: [[String: DatabaseValue]], reasons: inout [ShapeReason]) -> [Record] {
        var ids: [String] = []
        var records: [Record] = []
        for row in rows {
            let id = field("id", of: row, file: "records", reasons: &reasons, reading: text)
            let file = id.map { "records/\($0)" } ?? "records"
            let stored = field("record", of: row, file: file, reasons: &reasons) { record($0, id: id) }
            ids += id.map { [$0] } ?? []
            records += stored.map { [$0] } ?? []
        }
        
        let sorted = ids.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        for (previous, next) in zip(sorted, sorted.dropFirst()) where previous.utf8.elementsEqual(next.utf8) {
            reasons.append(ShapeReason(file: "records/\(next)", field: "/id", problem: .form))
        }
        
        return records.sorted { $0.id.utf8.lexicographicallyPrecedes($1.id.utf8) }
    }
    
    private func entries(of rows: [[String: DatabaseValue]], reasons: inout [ShapeReason]) -> [LogEntry] {
        var entries: [LogEntry] = []
        for row in rows {
            let batch = field("batch", of: row, file: "log", reasons: &reasons, reading: integer)
            let file = batch.map { "log/\($0)" } ?? "log"
            let rationale = field("rationale", of: row, file: file, reasons: &reasons, reading: text)
            let operations = field("ops", of: row, file: file, reasons: &reasons, reading: array)
            let added = field("added", of: row, file: file, reasons: &reasons, reading: ids)
            let replaced = field("replaced", of: row, file: file, reasons: &reasons, reading: ids)
            let deleted = field("deleted", of: row, file: file, reasons: &reasons, reading: ids)
            guard let batch, let rationale, let operations, let added, let replaced, let deleted else { continue }
            
            entries.append(
                LogEntry(
                    batch: batch,
                    rationale: rationale,
                    operations: operations,
                    added: added,
                    replaced: replaced,
                    deleted: deleted
                )
            )
        }
        
        let batches = rows.compactMap { $0["batch"] }
        let numbers = batches.compactMap { integer($0) }.sorted()
        if !batches.isEmpty, numbers != (0..<rows.count).map({ $0 + 1 }) {
            reasons.append(ShapeReason(file: "log", field: "/batch", problem: .form))
        }
        
        return entries.sorted { $0.batch < $1.batch }
    }
    
    // A column's value read by `read`, with a reason where it is not of its column's form; `nil` also where the
    // table lacks the column, whose reason is the table's.
    private func field<Value>(
        _ column: String,
        of row: [String: DatabaseValue],
        file: String,
        reasons: inout [ShapeReason],
        reading read: (DatabaseValue) -> Value?
    ) -> Value? {
        guard let value = row[column] else { return nil }
        guard let read = read(value) else {
            reasons.append(ShapeReason(file: file, field: "/\(column)", problem: .form))
            return nil
        }
        
        return read
    }
    
    // Text is read as UTF-8, which every text of the world is.
    private func text(_ value: DatabaseValue) -> String? {
        guard case let .text(bytes) = value else { return nil }
        
        return String(validating: bytes, as: UTF8.self)
    }
    
    private func integer(_ value: DatabaseValue) -> Int? {
        guard case let .integer(number) = value else { return nil }
        
        return Int(number)
    }
    
    private func version(_ value: DatabaseValue) -> Version? {
        text(value).flatMap { Version($0) }
    }
    
    private func json(_ value: DatabaseValue) -> JSONValue? {
        guard case let .text(bytes) = value else { return nil }
        
        return try? parser.parse(bytes)
    }
    
    private func array(_ value: DatabaseValue) -> [JSONValue]? {
        guard case let .array(elements) = json(value) else { return nil }
        
        return elements
    }
    
    // An array of ids, each a string, in ascending code point order.
    private func ids(_ value: DatabaseValue) -> [String]? {
        guard let elements = array(value) else { return nil }
        
        var ids: [String] = []
        for element in elements {
            guard case let .string(id) = element else { return nil }
            guard ids.last.map({ $0.utf8.lexicographicallyPrecedes(id.utf8) }) ?? true else { return nil }
            
            ids.append(id)
        }
        
        return ids
    }
    
    // A record is an object whose `id` is the row's, where the row's is of its form.
    private func record(_ value: DatabaseValue, id: String?) -> Record? {
        guard case let .object(object) = json(value), let record = Record(object) else { return nil }
        guard let id else { return record }
        
        return record.id.utf8.elementsEqual(id.utf8) ? record : nil
    }
    
    private func isSameName(_ left: String, _ right: String) -> Bool {
        left.utf8.map(foldedCase).elementsEqual(right.utf8.map(foldedCase))
    }
    
    private func foldedCase(_ byte: UInt8) -> UInt8 {
        (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(byte) ? byte + 32 : byte
    }
    
    // A column's name as a JSON Pointer (RFC 6901) within the table.
    private func pointer(_ column: String) -> String {
        "/" + column.replacingOccurrences(of: "~", with: "~0").replacingOccurrences(of: "/", with: "~1")
    }
}
