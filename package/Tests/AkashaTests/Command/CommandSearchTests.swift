//
//  CommandSearchTests.swift
//  AkashaTests
//

import Foundation
import Testing
@testable import Akasha

@Suite("Command Search Tests")
struct CommandSearchTests {
    // MARK: - Property
    private let folder: TemporaryFolder
    private let world: URL
    private let parser = JSONParser()
    
    private static let mara = #"{"type": "entity", "id": "mara", "kind": "person"}"#
    private static let saysX = #"{"kind": "says", "entity": "mara", "that": {"text": "x"}}"#
    /// Events on days 1, 3 and 5 in one branch, Mara born on day 3 and saying x on days 1 and 5, and an event of no
    /// time, which a search of one visit cannot place.
    private static let days = [
        TimeFixture.calendar,
        mara,
        #"{"type": "branch", "id": "br"}"#,
        TimeFixture.event("ev_a", #"\#(TimeFixture.day(1)), "effects": [\#(saysX)]"#),
        TimeFixture.event("ev_b", #"\#(TimeFixture.day(3)), "effects": [{"kind": "exists", "entity": "mara"}]"#),
        TimeFixture.event("ev_c", #"\#(TimeFixture.day(5)), "effects": [\#(saysX)]"#),
        TimeFixture.event("ev_free", "")
    ]
    /// Whether the event of no time lies on day 4: `open` across the histories.
    private static let dayFour = """
        {"items": [{"label": "day 4", "proposition": \
        {"when": {"point": "ev_free", "time": {"at": {"year": 1, "month": 1, "day": 4}}}}}]}
        """
    
    // MARK: - Initializer
    init() throws {
        folder = try TemporaryFolder()
        world = folder.url.appending(path: "sollae.akasha")
    }
    
    // MARK: - Test
    @Test("--search follows a command's other arguments in any order, and without it the default limit is taken")
    func readsSearch() {
        // Given
        let sut = [
            ["apply", "w.akasha", "--search", "5", "--dry-run"],
            ["apply", "w.akasha", "--dry-run"],
            ["ask", "w.akasha", "truth", "--search", "1", "--with", "b.json"],
            ["ask", "w.akasha", "truth", "--with", "b.json", "--search", "9007199254740991"],
            ["import", "export", "w.akasha", "--search", "200"]
        ]
        
        // When
        let forms = sut.map { CommandForm($0) }
        
        // Then
        #expect(forms == [
            .apply(world: url("w.akasha"), isDryRun: true, search: 5),
            .apply(world: url("w.akasha"), isDryRun: true, search: WorkBudget.defaultSearch),
            .ask(world: url("w.akasha"), question: "truth", batch: url("b.json"), search: 1),
            .ask(world: url("w.akasha"), question: "truth", batch: url("b.json"), search: 9_007_199_254_740_991),
            .import(folder: url("export"), world: url("w.akasha"), search: 200)
        ])
    }
    
    @Test("a truth a small --search leaves undecided, saying it is cut, is decided under the default and not cut")
    func decidesUnderLargerLimit() throws {
        // Given
        try WorldBundle(url: world).create()
        let applied = Command(arguments: ["apply", path(world), "--search", "1"]).run { batch(Self.days) }
        let sut = (
            small: Command(arguments: ["ask", path(world), "truth", "--search", "1"]),
            large: Command(arguments: ["ask", path(world), "truth"])
        )
        
        // When
        let small = sut.small.run { Array(Self.dayFour.utf8) }
        let large = sut.large.run { Array(Self.dayFour.utf8) }
        
        // Then
        #expect(applied.status == 0)
        #expect(small == CommandResult(standardOutput: try answer("undecided", isCut: true), status: 0))
        #expect(large == CommandResult(standardOutput: try answer("open", isCut: false), status: 0))
    }
    
    @Test("apply reads the world before and after under one --search, so the impact lists no truth the limit changes")
    func comparesUnderOneLimit() throws {
        // Given
        try WorldBundle(url: world).create()
        _ = Command(arguments: ["apply", path(world)]).run { batch(Self.days) }
        let inn = #"{"type": "entity", "id": "inn", "kind": "place"}"#
        let sut = Command(arguments: ["apply", path(world), "--dry-run", "--search", "1"])
        
        // When
        let result = sut.run { batch([inn]) }
        
        // Then
        #expect(result.status == 0)
        let impact = try parser.parse(Array(result.standardOutput.utf8))
        guard case let .object(object) = impact else {
            Issue.record("the impact is not an object")
            return
        }
        #expect(object["truth"] == .array([]))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func batch(_ records: [String]) -> [UInt8] {
        let operations = records.map { #"{"op": "put", "record": \#($0)}"# }.joined(separator: ", ")
        
        return Array(#"{"rationale": "r", "ops": [\#(operations)]}"#.utf8)
    }
    
    /// The answer of `truth` to `dayFour` in the one branch, with `truth`, as a command writes it, cut or not.
    private func answer(_ truth: String, isCut: Bool) throws -> String {
        let items = #"[{"label": "day 4", "truth": "\#(truth)"}]"#
        let answer = #"{"branches": [{"branch": "br", "items": \#(items)}]\#(isCut ? #", "cut": true"# : "")}"#
        
        return JSONWriter(form: .indented).write(try parser.parse(Array(answer.utf8))) + "\n"
    }
    
    private func path(_ url: URL) -> String {
        url.path(percentEncoded: false)
    }
    
    private func url(_ argument: String) -> URL {
        URL(filePath: argument, relativeTo: .currentDirectory()).absoluteURL
    }
}
