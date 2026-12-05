//
//  ExportWriter.swift
//  Akasha
//

import Foundation

/// Writes the export of a world (AKASHA-7, Export and import) into a folder it makes: `akasha.json` and each record
/// file in the indented form, and `log.jsonl` with one line in the compact form for each entry of the log, and
/// nothing else. Where it cannot finish, it removes the folder.
struct ExportWriter {
    // MARK: - Property
    let url: URL
    
    private let indented = JSONWriter(form: .indented)
    private let compact = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    init(url: URL) {
        self.url = url
    }
    
    // MARK: - Public
    func write(_ world: World) throws {
        guard !FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { throw WorldError.exists }
        
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        do {
            try writeFiles(of: world)
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }
    
    // MARK: - Private
    private func writeFiles(of world: World) throws {
        let version = JSONObject(distinct: [JSONMember(name: "akasha", value: .string(world.version.text))])
        try write(indented.write(.object(version)) + "\n", to: url.appending(path: "akasha.json"))
        
        let folder = url.appending(path: "records")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        for record in world.records {
            // An id of the id grammar is one file name on every system; a row another program wrote may hold another.
            guard let id = RecordID(record.id) else { throw WorldError.notFileName }
            
            try write(indented.write(.object(record.object)) + "\n", to: folder.appending(path: "\(id.text).json"))
        }
        
        try write(world.log.map { line(of: $0) + "\n" }.joined(), to: url.appending(path: "log.jsonl"))
    }
    
    /// A line of `log.jsonl`, its members in the order of the export's table rather than by name.
    private func line(of entry: LogEntry) -> String {
        let members = [
            JSONMember(name: "rationale", value: .string(entry.rationale)),
            JSONMember(name: "ops", value: .array(entry.operations)),
            JSONMember(name: "added", value: .array(entry.added.map { .string($0) })),
            JSONMember(name: "replaced", value: .array(entry.replaced.map { .string($0) })),
            JSONMember(name: "deleted", value: .array(entry.deleted.map { .string($0) }))
        ]
        let written = members.map { compact.write(.string($0.name)) + ":" + compact.write($0.value) }
        
        return "{" + written.joined(separator: ",") + "}"
    }
    
    private func write(_ text: String, to file: URL) throws {
        try Data(text.utf8).write(to: file, options: .withoutOverwriting)
    }
}
