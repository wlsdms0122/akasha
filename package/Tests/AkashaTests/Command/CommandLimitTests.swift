//
//  CommandLimitTests.swift
//  AkashaTests
//

import Foundation
import Testing
@testable import Akasha

@Suite("Command Limit Tests")
struct CommandLimitTests {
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
    @Test("--limit follows the other arguments in any order, once for each limit, and sets only the limits named")
    func readsLimits() {
        // Given
        let sut = [
            ["apply", "w.akasha", "--limit", "visits=5", "--dry-run"],
            ["apply", "w.akasha", "--dry-run"],
            ["ask", "w.akasha", "truth", "--limit", "solutions=1", "--with", "b.json", "--limit", "visits=1"],
            ["ask", "w.akasha", "truth", "--with", "b.json", "--limit", "granule_steps=9007199254740991"],
            ["import", "export", "w.akasha", "--limit", "tightening_rounds=200"]
        ]
        
        // When
        let forms = sut.map { CommandForm($0) }
        
        // Then
        #expect(forms == [
            .apply(world: url("w.akasha"), isDryRun: true, limits: [.visits: 5]),
            .apply(world: url("w.akasha"), isDryRun: true, limits: [:]),
            .ask(world: url("w.akasha"), question: "truth", batch: url("b.json"), limits: [.solutions: 1, .visits: 1]),
            .ask(
                world: url("w.akasha"),
                question: "truth",
                batch: url("b.json"),
                limits: [.granuleSteps: 9_007_199_254_740_991]
            ),
            .import(folder: url("export"), world: url("w.akasha"), limits: [.tighteningRounds: 200])
        ])
    }
    
    @Test("a limit is the command line's, or else the config file's, or else its default")
    func takesPrecedence() throws {
        // Given
        try WorldBundle(url: world).create()
        _ = Command(arguments: ["apply", path(world)]).run { batch(Self.days) }
        let environment = try configured("[limits]\nvisits = 1\n")
        let sut = (
            configured: Command(arguments: ["ask", path(world), "truth"], environment: environment),
            given: Command(
                arguments: ["ask", path(world), "truth", "--limit", "visits=200000"],
                environment: environment
            ),
            unset: Command(arguments: ["ask", path(world), "truth"], environment: ["HOME": path(folder.url)])
        )
        
        // When
        let results = [sut.configured, sut.given, sut.unset].map { $0.run { Array(Self.dayFour.utf8) } }
        
        // Then
        #expect(results == [
            CommandResult(standardOutput: try answer("undecided", reached: ["visits"]), status: 0),
            CommandResult(standardOutput: try answer("open", reached: []), status: 0),
            CommandResult(standardOutput: try answer("open", reached: []), status: 0)
        ])
    }
    
    @Test("a config file not of its forms stops a command that takes limits, and no other reads it")
    func refusesConfig() throws {
        // Given
        try WorldBundle(url: world).create()
        let environment = try configured("[limits]\nsearch = 1\n")
        let file = path(folder.url.appending(path: "config/akasha/config.toml"))
        let sut = (
            ask: Command(arguments: ["ask", path(world), "truth"], environment: environment),
            help: Command(arguments: ["help"], environment: environment)
        )
        
        // When
        let ask = sut.ask.run { Array(Self.dayFour.utf8) }
        let help = sut.help.run { [] }
        
        // Then
        #expect(ask == CommandResult(
            standardOutput: "",
            standardError: "akasha: config file \(file) line 2: unknown key search in [limits]\n",
            status: 2
        ))
        #expect(help.status == 0)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func batch(_ records: [String]) -> [UInt8] {
        let operations = records.map { #"{"op": "put", "record": \#($0)}"# }.joined(separator: ", ")
        
        return Array(#"{"rationale": "r", "ops": [\#(operations)]}"#.utf8)
    }
    
    /// The answer of `truth` to `dayFour` in the one branch, with `truth`, as a command writes it, with the limits
    /// `limits_reached` names, where it names any.
    private func answer(_ truth: String, reached: [String]) throws -> String {
        let items = #"[{"label": "day 4", "truth": "\#(truth)"}]"#
        let names = reached.map { #""\#($0)""# }.joined(separator: ", ")
        let written = reached.isEmpty ? "" : #", "limits_reached": [\#(names)]"#
        let answer = #"{"branches": [{"branch": "br", "items": \#(items)}]\#(written)}"#
        
        return JSONWriter(form: .indented).write(try parser.parse(Array(answer.utf8))) + "\n"
    }
    
    /// An environment whose config file, in a folder of the test's own, holds `text`.
    private func configured(_ text: String) throws -> [String: String] {
        let config = folder.url.appending(path: "config")
        try FileManager.default.createDirectory(at: config.appending(path: "akasha"), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: config.appending(path: "akasha/config.toml"))
        
        return ["XDG_CONFIG_HOME": path(config), "HOME": path(folder.url)]
    }
    
    private func path(_ url: URL) -> String {
        url.path(percentEncoded: false)
    }
    
    private func url(_ argument: String) -> URL {
        URL(filePath: argument, relativeTo: .currentDirectory()).absoluteURL
    }
}
