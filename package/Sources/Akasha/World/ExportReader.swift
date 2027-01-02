//
//  ExportReader.swift
//  Akasha
//

import Foundation

/// Reads an export in any formatting as a world: its version, its records in ascending code point order of their ids,
/// and its log, each line's `batch` its index plus 1. A folder that is not an export refuses at the shape phase with
/// one reason for each fault, and one of a later version with one reason, whatever else it holds. Its records are not
/// held to the phases here.
struct ExportReader {
    // MARK: - Property
    let url: URL
    
    private let parser = JSONParser()
    
    // MARK: - Initializer
    init(url: URL) {
        self.url = url
    }
    
    // MARK: - Public
    func read() throws -> World {
        guard kind(of: url) == .folder else { throw WorldError.notFolder }
        
        var reasons: [ShapeReason] = []
        let version = try self.version(reasons: &reasons)
        // Read before the rest, as a later version may have changed the forms of it.
        if let version, version > .implementation {
            throw PhaseRefusal(reasons: [ShapeReason(file: "akasha.json", field: "/akasha", problem: .version)])
        }
        
        let records = try self.records(reasons: &reasons)
        let log = try self.log(reasons: &reasons)
        guard reasons.isEmpty, let version, let records, let log else { throw PhaseRefusal(reasons: reasons) }
        
        return World(version: version, records: records, log: log)
    }
    
    // MARK: - Private
    /// `{"akasha": <version>}`.
    private func version(reasons: inout [ShapeReason]) throws -> Version? {
        guard let value = try json(of: "akasha.json", reasons: &reasons) else { return nil }
        guard case let .object(object) = value, object.members.count == 1, case let .string(text) = object["akasha"],
            let version = Version(text)
        else {
            reasons.append(fault("akasha.json", .form))
            return nil
        }
        
        return version
    }
    
    /// Each file in `records/` whose name ends in `.json`: an object with a string `id` equal to its name without
    /// `.json`.
    private func records(reasons: inout [ShapeReason]) throws -> [Record]? {
        let folder = url.appending(path: "records")
        switch kind(of: folder) {
        case .none:
            reasons.append(fault("records", .missing))
            return nil
            
        case .file:
            reasons.append(fault("records", .form))
            return nil
            
        case .folder:
            break
        }
        
        var records: [Record] = []
        // `contentsOfDirectory` leaves out names starting with `._`; `subpathsOfDirectory` gives every name under it.
        let paths = try FileManager.default.subpathsOfDirectory(atPath: folder.path(percentEncoded: false))
        let names = paths.filter { !$0.contains("/") }
        for name in names where name.utf8.reversed().starts(with: ".json".utf8.reversed()) {
            let path = "records/\(name)"
            guard kind(of: url.appending(path: path)) == .file, let value = try json(of: path, reasons: &reasons) else {
                continue
            }
            
            let id = name.utf8.dropLast(".json".utf8.count)
            guard case let .object(object) = value, let record = Record(object), record.id.utf8.elementsEqual(id) else {
                reasons.append(fault(path, .form))
                continue
            }
            
            records.append(record)
        }
        
        return records.sorted { $0.id.utf8.lexicographicallyPrecedes($1.id.utf8) }
    }
    
    /// The lines of `log.jsonl`, its text split at each line break with the empty text after the last one dropped,
    /// each `{"rationale": <string>, "ops": [<op>], "added": [<id>], "replaced": [<id>], "deleted": [<id>]}`.
    private func log(reasons: inout [ShapeReason]) throws -> [LogEntry]? {
        guard let bytes = try contents(of: "log.jsonl", reasons: &reasons) else { return nil }
        
        var lines = bytes.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
        if lines.last?.isEmpty == true {
            lines.removeLast()
        }
        
        var entries: [LogEntry] = []
        for (index, line) in lines.enumerated() {
            guard let value = try? parser.parse(Array(line)), let entry = entry(value, batch: index + 1) else {
                reasons.append(ShapeReason(file: "log.jsonl", field: "/\(index)", problem: .form))
                continue
            }
            
            entries.append(entry)
        }
        
        return entries
    }
    
    private func entry(_ value: JSONValue, batch: Int) -> LogEntry? {
        guard case let .object(object) = value, object.members.count == 5,
            case let .string(rationale) = object["rationale"], case let .array(operations) = object["ops"],
            let added = ids(object["added"]), let replaced = ids(object["replaced"]),
            let deleted = ids(object["deleted"])
        else {
            return nil
        }
        
        return LogEntry(
            batch: batch,
            rationale: rationale,
            operations: operations,
            added: added,
            replaced: replaced,
            deleted: deleted
        )
    }
    
    /// An array of strings, each once, in ascending code point order.
    private func ids(_ value: JSONValue?) -> [String]? {
        guard case let .array(elements) = value else { return nil }
        
        var ids: [String] = []
        for element in elements {
            guard case let .string(id) = element else { return nil }
            guard ids.last.map({ $0.utf8.lexicographicallyPrecedes(id.utf8) }) ?? true else { return nil }
            
            ids.append(id)
        }
        
        return ids
    }
    
    /// The JSON value of the file at `path` in the export, with a reason where it is missing or not JSON.
    private func json(of path: String, reasons: inout [ShapeReason]) throws -> JSONValue? {
        guard let bytes = try contents(of: path, reasons: &reasons) else { return nil }
        guard let value = try? parser.parse(bytes) else {
            reasons.append(fault(path, .form))
            return nil
        }
        
        return value
    }
    
    /// The bytes of the file at `path` in the export, with a reason where it is missing or a folder; a file that
    /// cannot be opened throws.
    private func contents(of path: String, reasons: inout [ShapeReason]) throws -> [UInt8]? {
        let file = url.appending(path: path)
        switch kind(of: file) {
        case .none:
            reasons.append(fault(path, .missing))
            return nil
            
        case .folder:
            reasons.append(fault(path, .form))
            return nil
            
        case .file:
            return Array(try Data(contentsOf: file))
        }
    }
    
    private func fault(_ path: String, _ problem: ShapeProblem) -> ShapeReason {
        ShapeReason(file: path, field: "", problem: problem)
    }
    
    /// Whether a file or a folder is at `url`, or nothing.
    private func kind(of url: URL) -> FileKind? {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isFolder) else {
            return nil
        }
        
        return isFolder.boolValue ? .folder : .file
    }
}
