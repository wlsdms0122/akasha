//
//  CommandTests.swift
//  AkashaTests
//

import Foundation
import Testing
@testable import Akasha

@Suite("Command Tests")
struct CommandTests {
    // MARK: - Property
    private let folder: TemporaryFolder
    private let world: URL
    private let parser = JSONParser()
    
    private let first = """
        {"rationale": "the city", "ops": [{"op": "put", "record": {"type": "entity", "id": "city", "kind": "place"}}, \
        {"op": "put", "record": {"type": "entity", "id": "mara", "kind": "person"}}]}
        """
    private let second = """
        {"rationale": "the inn", "ops": [{"op": "put", "record": {"type": "entity", "id": "inn", "kind": "place"}}, \
        {"op": "put", "record": {"type": "entity", "id": "mara", "kind": "person", "name": "Mara"}}, \
        {"op": "delete", "id": "city"}]}
        """
    private let dangling = """
        {"rationale": "a lost inn", "ops": [{"op": "put", "record": \
        {"type": "entity", "id": "inn", "kind": "place", "within": "nowhere"}}]}
        """
    
    /// Argument lists of no command's form; each path in them is one no test makes.
    private static let badArguments: [[String]] = [
        [],
        ["init"],
        ["init", ""],
        ["init", "/nonexistent-akasha/a.akasha", "extra"],
        ["apply"],
        ["apply", "/nonexistent-akasha/a.akasha", "--dry"],
        ["apply", "/nonexistent-akasha/a.akasha", "--dry-run", "extra"],
        ["export", "/nonexistent-akasha/a.akasha"],
        ["import", "/nonexistent-akasha/export"],
        ["ask", "/nonexistent-akasha/a.akasha"],
        ["ask", "/nonexistent-akasha/a.akasha", "unknown"],
        ["ask", "/nonexistent-akasha/a.akasha", "record", "--with"],
        ["ask", "/nonexistent-akasha/a.akasha", "record", "--dry-run", "/nonexistent-akasha/b.json"],
        ["apply", "/nonexistent-akasha/a.akasha", "--search", "1"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "visits"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "visits="],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "=1"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "search=1"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "Visits=1"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "visits=0"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "visits=07"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "visits=-1"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "visits=+1"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "visits=1e3"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "visits=1_000"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "visits=9007199254740992"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "visits=1", "--limit", "visits=2"],
        ["apply", "/nonexistent-akasha/a.akasha", "--limit", "visits = 1"],
        ["apply", "/nonexistent-akasha/a.akasha", "--dry-run", "--dry-run"],
        ["apply", "--limit", "visits=1", "/nonexistent-akasha/a.akasha"],
        ["ask", "/nonexistent-akasha/a.akasha", "record", "--limit", "x"],
        ["ask", "/nonexistent-akasha/a.akasha", "--limit", "visits=1", "record"],
        ["ask", "/nonexistent-akasha/a.akasha", "record", "--with", "b.json", "--with", "b.json"],
        ["import", "/nonexistent-akasha/export", "/nonexistent-akasha/a.akasha", "--dry-run"],
        ["export", "/nonexistent-akasha/a.akasha", "/nonexistent-akasha/export", "--limit", "visits=1"],
        ["init", "/nonexistent-akasha/a.akasha", "--limit", "visits=1"],
        ["Init", "/nonexistent-akasha/a.akasha"],
        ["--dry-run", "apply", "/nonexistent-akasha/a.akasha"],
        ["help", "unknown"],
        ["help", ""],
        ["help", "apply", "extra"],
        ["--help", "apply"],
        ["Help"]
    ]
    
    /// Folders that are not an export, each as its files (a path ending in `/` a folder), and the reasons it refuses
    /// with as `file`, `field`, `problem`.
    private static let notExports: [([String: String], [[String]])] = [
        (
            ["records/": "", "log.jsonl": ""],
            [["akasha.json", "", "missing"]]
        ),
        (
            ["akasha.json": #"{"akasha": "0.1.0"}"#],
            [["log.jsonl", "", "missing"], ["records", "", "missing"]]
        ),
        (
            [
                "akasha.json": #"{"akasha": "0.1.0", "more": 1}"#,
                "records/city.json": #"{"type": "entity", "id": "mara", "kind": "place"}"#,
                "records/mara.json": "not json",
                "records/inn.json": #"["inn"]"#,
                "records/notes.txt": "not read",
                "log.jsonl": """
                    {"rationale": "", "ops": [], "added": [], "replaced": [], "deleted": []}
                    {"rationale": 1, "ops": [], "added": [], "replaced": [], "deleted": []}
                    {"rationale": "", "ops": [], "added": ["b", "a"], "replaced": [], "deleted": []}
                    {"rationale": "", "ops": [], "added": [], "replaced": [], "deleted": [], "more": 1}

                    {"rationale": "", "ops": [], "added": [], "replaced": [], "deleted": []}
                    """
            ],
            [
                ["akasha.json", "", "form"],
                ["log.jsonl", "/1", "form"],
                ["log.jsonl", "/2", "form"],
                ["log.jsonl", "/3", "form"],
                ["log.jsonl", "/4", "form"],
                ["records/city.json", "", "form"],
                ["records/inn.json", "", "form"],
                ["records/mara.json", "", "form"]
            ]
        ),
        (
            ["akasha.json": #"{"akasha": "0.1"}"#, "records": "a file", "log.jsonl/": ""],
            [["akasha.json", "", "form"], ["log.jsonl", "", "form"], ["records", "", "form"]]
        )
    ]
    
    // MARK: - Initializer
    init() throws {
        folder = try TemporaryFolder()
        world = folder.url.appending(path: "sollae.akasha")
    }
    
    // MARK: - Test
    @Test("init makes an empty world of the implementation's version and outputs an empty object")
    func initMakesWorld() throws {
        // Given
        let sut = Command(arguments: ["init", path(world)])
        
        // When
        let result = sut.run { [] }
        
        // Then
        #expect(result == CommandResult(standardOutput: "{}\n", status: 0))
        #expect(try WorldBundle(url: world).read() == World(version: .implementation, records: [], log: []))
    }
    
    @Test("init over a path that exists exits 2, writes nothing and leaves the path as it was")
    func initRefusesExistingPath() throws {
        // Given
        try FileManager.default.createDirectory(at: world, withIntermediateDirectories: false)
        try Data("kept".utf8).write(to: world.appending(path: "notes.txt"))
        let sut = Command(arguments: ["init", path(world)])
        
        // When
        let result = sut.run { [] }
        
        // Then
        #expect(result == failed("akasha: path exists: \(path(world))"))
        #expect(try FileManager.default.contentsOfDirectory(atPath: path(world)) == ["notes.txt"])
    }
    
    @Test("init exits 2 and leaves nothing where its world cannot be made")
    func initFailsWithoutParent() throws {
        // Given
        let nested = folder.url.appending(path: "missing/sollae.akasha")
        let sut = Command(arguments: ["init", path(nested)])
        
        // When
        let result = sut.run { [] }
        
        // Then
        #expect(isFileFailure(result))
        #expect(!FileManager.default.fileExists(atPath: path(folder.url.appending(path: "missing"))))
    }
    
    @Test("an accepted apply outputs the impact in the indented form, exits 0 and writes the batch")
    func applyAccepts() throws {
        // Given
        try WorldBundle(url: world).create()
        let sut = Command(arguments: ["apply", path(world)])
        
        // When
        let result = sut.run { Array(first.utf8) }
        
        // Then
        let impact = Impact(records: [.added("city"), .added("mara")])
        #expect(result == CommandResult(standardOutput: text(impact.json), status: 0))
        let read = try WorldBundle(url: world).read()
        #expect(read.records.map(\.id) == ["city", "mara"])
        #expect(read.log.map(\.added) == [["city", "mara"]])
    }
    
    @Test("a refused apply outputs the refusal, exits 1 and leaves the world as it was")
    func applyRefuses() throws {
        // Given
        try WorldBundle(url: world).create()
        _ = Command(arguments: ["apply", path(world)]).run { Array(first.utf8) }
        let before = try WorldBundle(url: world).read()
        let sut = Command(arguments: ["apply", path(world)])
        
        // When
        let result = sut.run { Array(dangling.utf8) }
        
        // Then
        let refusal = """
            {"refused": {"phase": "reference", "reasons": \
            [{"id": "inn", "field": "/within", "target": "nowhere", "problem": "absent"}]}}
            """
        #expect(result.status == 1)
        #expect(try parser.parse(result.standardOutput) == parser.parse(refusal))
        #expect(try WorldBundle(url: world).read() == before)
    }
    
    @Test("standard input that is not JSON refuses with one shape reason at the whole batch, field empty")
    func applyRefusesNotJSON() throws {
        // Given
        try WorldBundle(url: world).create()
        let sut = Command(arguments: ["apply", path(world)])
        
        // When
        let result = sut.run { Array(#"{"rationale": "x", "ops": [}"#.utf8) }
        
        // Then
        let refusal = """
            {"refused": {"phase": "shape", "reasons": \
            [{"op": null, "id": null, "file": null, "field": "", "problem": "form"}]}}
            """
        #expect(result.status == 1)
        #expect(try parser.parse(result.standardOutput) == parser.parse(refusal))
    }
    
    @Test("a dry run outputs the impact apply would and leaves the world as it was")
    func dryRunLeavesWorld() throws {
        // Given
        try WorldBundle(url: world).create()
        _ = Command(arguments: ["apply", path(world)]).run { Array(first.utf8) }
        let before = try WorldBundle(url: world).read()
        let sut = Command(arguments: ["apply", path(world), "--dry-run"])
        
        // When
        let result = sut.run { Array(second.utf8) }
        
        // Then
        #expect(result.status == 0)
        #expect(try WorldBundle(url: world).read() == before)
        let applied = Command(arguments: ["apply", path(world)]).run { Array(second.utf8) }
        #expect(result == applied)
    }
    
    @Test("arguments of no command's form, a question not answered among them, exit 2 with one line on standard error",
        arguments: badArguments)
    func refusesBadArguments(arguments: [String]) {
        // Given
        let sut = Command(arguments: arguments)
        
        // When
        let result = sut.run {
            Issue.record("standard input is read")
            return []
        }
        
        // Then
        #expect(result.status == 2)
        #expect(result.standardOutput.isEmpty)
        #expect(result.standardError.hasPrefix("akasha: arguments not of a command's form: "))
        #expect(result.standardError.hasSuffix("; see akasha help\n"))
        #expect(result.standardError.filter(\.isNewline).count == 1)
    }
    
    @Test("a world or an import's folder that is missing or a file exits 2 with nothing written", arguments: [
        "apply",
        "dry run",
        "export",
        "import",
        "ask"
    ])
    func refusesNonFolder(command: String) throws {
        // Given
        let file = folder.url.appending(path: "file")
        try Data().write(to: file)
        let target = path(folder.url.appending(path: "target"))
        let paths = [path(file), path(folder.url.appending(path: "missing"))]
        
        for path in paths {
            let arguments = [
                "apply": ["apply", path],
                "dry run": ["apply", path, "--dry-run"],
                "export": ["export", path, target],
                "import": ["import", path, target],
                "ask": ["ask", path, "record"]
            ]
            let sut = Command(arguments: arguments[command] ?? [])
            
            // When
            let result = sut.run { Array(first.utf8) }
            
            // Then
            #expect(result == failed("akasha: not a folder: \(path)"))
            #expect(!FileManager.default.fileExists(atPath: target))
        }
    }
    
    @Test("export writes akasha.json, each record and log.jsonl in their forms, and nothing else")
    func exportWritesFiles() throws {
        // Given
        try WorldBundle(url: world).create()
        _ = Command(arguments: ["apply", path(world)]).run { Array(first.utf8) }
        _ = Command(arguments: ["apply", path(world)]).run { Array(second.utf8) }
        let export = folder.url.appending(path: "export")
        let sut = Command(arguments: ["export", path(world), path(export)])
        
        // When
        let result = sut.run { [] }
        
        // Then
        #expect(result == CommandResult(standardOutput: "{}\n", status: 0))
        let files = FileManager.default.subpaths(atPath: path(export))?.sorted()
        #expect(files == ["akasha.json", "log.jsonl", "records", "records/inn.json", "records/mara.json"])
        #expect(try text(export, "akasha.json") == "{\n  \"akasha\": \"0.1.0\"\n}\n")
        #expect(try text(export, "records/mara.json") == """
            {
              "id": "mara",
              "kind": "person",
              "name": "Mara",
              "type": "entity"
            }

            """)
        let log = """
            {"rationale":"the city","ops":[{"op":"put","record":{"id":"city","kind":"place","type":"entity"}},\
            {"op":"put","record":{"id":"mara","kind":"person","type":"entity"}}],"added":["city","mara"],\
            "replaced":[],"deleted":[]}
            {"rationale":"the inn","ops":[{"op":"put","record":{"id":"inn","kind":"place","type":"entity"}},\
            {"op":"put","record":{"id":"mara","kind":"person","name":"Mara","type":"entity"}},\
            {"id":"city","op":"delete"}],"added":["inn"],"replaced":["mara"],"deleted":["city"]}

            """
        #expect(try text(export, "log.jsonl") == log)
    }
    
    @Test("export of an empty world writes an empty records folder and an empty log.jsonl")
    func exportsEmptyWorld() throws {
        // Given
        try WorldBundle(url: world).create()
        let export = folder.url.appending(path: "export")
        let sut = Command(arguments: ["export", path(world), path(export)])
        
        // When
        let result = sut.run { [] }
        
        // Then
        #expect(result == CommandResult(standardOutput: "{}\n", status: 0))
        let files = FileManager.default.subpaths(atPath: path(export))?.sorted()
        #expect(files == ["akasha.json", "log.jsonl", "records"])
        #expect(try text(export, "log.jsonl") == "")
    }
    
    @Test("export into a path that exists exits 2, and of a bundle that is not a world refuses and makes nothing")
    func exportRefuses() throws {
        // Given
        try FileManager.default.createDirectory(at: world, withIntermediateDirectories: false)
        let existing = folder.url.appending(path: "existing")
        try FileManager.default.createDirectory(at: existing, withIntermediateDirectories: false)
        let export = folder.url.appending(path: "export")
        let sut = Command(arguments: ["export", path(world), path(export)])
        
        // When
        let exists = Command(arguments: ["export", path(world), path(existing)])
            .run { [] }
        let result = sut.run { [] }
        
        // Then
        #expect(exists == failed("akasha: path exists: \(path(existing))"))
        let refusal = """
            {"refused": {"phase": "shape", "reasons": \
            [{"op": null, "id": null, "file": "", "field": "", "problem": "form"}]}}
            """
        #expect(result.status == 1)
        #expect(try parser.parse(result.standardOutput) == parser.parse(refusal))
        #expect(!FileManager.default.fileExists(atPath: path(export)))
    }
    
    @Test("import of an export makes a world equal to the one exported, its records and its log")
    func importRoundTrips() throws {
        // Given
        try WorldBundle(url: world).create()
        _ = Command(arguments: ["apply", path(world)]).run { Array(first.utf8) }
        _ = Command(arguments: ["apply", path(world)]).run { Array(second.utf8) }
        let export = folder.url.appending(path: "export")
        _ = Command(arguments: ["export", path(world), path(export)])
            .run { [] }
        let copy = folder.url.appending(path: "copy.akasha")
        let sut = Command(arguments: ["import", path(export), path(copy)])
        
        // When
        let result = sut.run { [] }
        
        // Then
        #expect(result == CommandResult(standardOutput: "{}\n", status: 0))
        #expect(try WorldBundle(url: copy).read() == WorldBundle(url: world).read())
    }
    
    @Test("import of an export of an empty world makes an empty world")
    func importsEmptyWorld() throws {
        // Given
        let export = try exportFolder(["akasha.json": #"{"akasha":"0.0.1"}"#, "records/": "", "log.jsonl": ""])
        let sut = Command(arguments: ["import", path(export), path(world)])
        
        // When
        let result = sut.run { [] }
        
        // Then
        #expect(result == CommandResult(standardOutput: "{}\n", status: 0))
        #expect(try WorldBundle(url: world).read() == World(version: .implementation, records: [], log: []))
    }
    
    @Test("import of a folder that is not an export refuses with a reason for each fault and makes nothing",
        arguments: notExports)
    func importRefusesNotExport(files: [String: String], reasons: [[String]]) throws {
        // Given
        let export = try exportFolder(files)
        let sut = Command(arguments: ["import", path(export), path(world)])
        
        // When
        let result = sut.run { [] }
        
        // Then
        let expected = Refusal.shape(PhaseRefusal(reasons: reasons.map { reason in
            ShapeReason(file: reason[0], field: reason[1], problem: ShapeProblem(rawValue: reason[2]) ?? .form)
        }))
        #expect(result == CommandResult(standardOutput: text(expected.json), status: 1))
        #expect(!FileManager.default.fileExists(atPath: path(world)))
    }
    
    @Test("import of an export later than the implementation refuses with version and makes nothing")
    func importRefusesLaterVersion() throws {
        // Given
        let export = try exportFolder(["akasha.json": #"{"akasha": "0.10.0"}"#, "records/": "", "log.jsonl": ""])
        let sut = Command(arguments: ["import", path(export), path(world)])
        
        // When
        let result = sut.run { [] }
        
        // Then
        let refusal = """
            {"refused": {"phase": "shape", "reasons": \
            [{"op": null, "id": null, "file": "akasha.json", "field": "/akasha", "problem": "version"}]}}
            """
        #expect(result.status == 1)
        #expect(try parser.parse(result.standardOutput) == parser.parse(refusal))
        #expect(!FileManager.default.fileExists(atPath: path(world)))
    }
    
    @Test("import holds the records to the phases, a shape reason at the record's file, and a refusal makes nothing")
    func importRefusesRecords() throws {
        // Given
        let shape = try exportFolder([
            "akasha.json": #"{"akasha": "0.1.0"}"#,
            "records/inn.json": #"{"type": "entity", "id": "inn", "kind": "place", "bogus": 1}"#,
            "log.jsonl": ""
        ])
        let reference = try exportFolder([
            "akasha.json": #"{"akasha": "0.1.0"}"#,
            "records/inn.json": #"{"type": "entity", "id": "inn", "kind": "place", "within": "nowhere"}"#,
            "log.jsonl": ""
        ], name: "dangling")
        let sut = Command(arguments: ["import", path(shape), path(world)])
        
        // When
        let result = sut.run { [] }
        let referenceResult = Command(
            arguments: ["import", path(reference), path(world)]
        ).run { [] }
        
        // Then
        let shapeRefusal = """
            {"refused": {"phase": "shape", "reasons": \
            [{"op": null, "id": "inn", "file": "records/inn.json", "field": "/bogus", "problem": "extra"}]}}
            """
        #expect(result.status == 1)
        #expect(try parser.parse(result.standardOutput) == parser.parse(shapeRefusal))
        #expect(referenceResult.status == 1)
        #expect(referenceResult.standardOutput.contains("\"reference\""))
        #expect(!FileManager.default.fileExists(atPath: path(world)))
    }
    
    @Test("import into a path that exists exits 2 and leaves it as it was")
    func importRefusesExistingWorld() throws {
        // Given
        let export = try exportFolder(["akasha.json": #"{"akasha": "0.1.0"}"#, "records/": "", "log.jsonl": ""])
        try FileManager.default.createDirectory(at: world, withIntermediateDirectories: false)
        let sut = Command(arguments: ["import", path(export), path(world)])
        
        // When
        let result = sut.run { [] }
        
        // Then
        #expect(result == failed("akasha: path exists: \(path(world))"))
        #expect(try FileManager.default.contentsOfDirectory(atPath: path(world)).isEmpty)
    }
    
    // MARK: - Public
    @Test("ask answers of the world as stored, exits 0, and refuses a question with the question phase, exit 1")
    func askAnswers() throws {
        // Given
        try WorldBundle(url: world).create()
        _ = Command(arguments: ["apply", path(world)]).run { Array(first.utf8) }
        let sut = Command(arguments: ["ask", path(world), "find"])
        
        // When
        let found = sut.run { Array(#"{"text": "ar"}"#.utf8) }
        let refused = sut.run { Array("not json".utf8) }
        
        // Then
        #expect(found == CommandResult(standardOutput: text(try parser.parse(#"{"ids": ["mara"]}"#)), status: 0))
        let refusal = #"{"refused": {"phase": "question", "reasons": [{"field": "", "problem": "form"}]}}"#
        #expect(refused == CommandResult(standardOutput: text(try parser.parse(refusal)), status: 1))
    }
    
    @Test("ask with a batch answers of the copy it leaves and leaves the world as it was")
    func askWithAcceptedBatch() throws {
        // Given
        try WorldBundle(url: world).create()
        _ = Command(arguments: ["apply", path(world)]).run { Array(first.utf8) }
        let before = try WorldBundle(url: world).read()
        let batch = folder.url.appending(path: "batch.json")
        try Data(second.utf8).write(to: batch)
        let sut = Command(arguments: ["ask", path(world), "find", "--with", path(batch)])
        
        // When
        let result = sut.run { Array(#"{"text": "i"}"#.utf8) }
        
        // Then
        #expect(result == CommandResult(standardOutput: text(try parser.parse(#"{"ids": ["inn"]}"#)), status: 0))
        #expect(try WorldBundle(url: world).read() == before)
    }
    
    @Test("ask with a batch that refuses refuses with the batch's refusal, and with no batch file exits 2")
    func askWithRefusedBatch() throws {
        // Given
        try WorldBundle(url: world).create()
        let batch = folder.url.appending(path: "batch.json")
        try Data(dangling.utf8).write(to: batch)
        let missing = folder.url.appending(path: "missing.json")
        let sut = (
            refused: Command(arguments: ["ask", path(world), "find", "--with", path(batch)]),
            missing: Command(arguments: ["ask", path(world), "find", "--with", path(missing)])
        )
        
        // When
        let refused = sut.refused.run { Array(#"{"text": "i"}"#.utf8) }
        let failed = sut.missing.run { Array(#"{"text": "i"}"#.utf8) }
        
        // Then
        let refusal = """
            {"refused": {"phase": "reference", "reasons": \
            [{"id": "inn", "field": "/within", "target": "nowhere", "problem": "absent"}]}}
            """
        #expect(refused == CommandResult(standardOutput: text(try parser.parse(refusal)), status: 1))
        #expect(isFileFailure(failed))
    }
    
    // MARK: - Private
    /// What a command that cannot run gives, `line` on standard error.
    private func failed(_ line: String) -> CommandResult {
        CommandResult(standardOutput: "", standardError: line + "\n", status: 2)
    }
    
    /// Whether `result` is of a file that cannot be opened or made: exit 2, nothing on standard output, one line on
    /// standard error.
    private func isFileFailure(_ result: CommandResult) -> Bool {
        result.status == 2 && result.standardOutput.isEmpty
            && result.standardError.hasPrefix("akasha: file cannot be opened or made: ")
            && result.standardError.filter(\.isNewline).count == 1 && result.standardError.hasSuffix("\n")
    }
    
    private func path(_ url: URL) -> String {
        url.path(percentEncoded: false)
    }
    
    /// The indented form of `value` and a line break, as a command writes it.
    private func text(_ value: JSONValue) -> String {
        JSONWriter(form: .indented).write(value) + "\n"
    }
    
    private func text(_ export: URL, _ path: String) throws -> String {
        String(decoding: try Data(contentsOf: export.appending(path: path)), as: UTF8.self)
    }
    
    /// A folder `name` of `files`, each path relative to it; a path ending in `/` is a folder.
    private func exportFolder(_ files: [String: String], name: String = "export") throws -> URL {
        let export = folder.url.appending(path: name)
        try FileManager.default.createDirectory(at: export, withIntermediateDirectories: false)
        for (path, contents) in files.sorted(by: { $0.key < $1.key }) {
            let url = export.appending(path: path)
            try FileManager.default.createDirectory(
                at: path.hasSuffix("/") ? url : url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if !path.hasSuffix("/") {
                try Data(contents.utf8).write(to: url)
            }
        }
        
        return export
    }
}
