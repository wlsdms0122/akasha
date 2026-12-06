//
//  ConfigReaderTests.swift
//  AkashaTests
//

import Foundation
import Testing
@testable import Akasha

@Suite("Config Reader Tests")
struct ConfigReaderTests {
    // MARK: - Property
    private let sut = ConfigReader(path: "/home/config.toml")
    private let form = "not a blank line, a comment, [table] or key = <integer>"
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("blank lines, comments, the limits table and integers with underscores are read")
    func readsSubset() throws {
        // Given
        let text = """
            # Limits for long questions.
            
            [ limits ]  # the only table
            visits = 2_000_000
            \tsolutions=128\r
            granule_steps = 1   # small
            """
        
        // When
        let limits = try sut.limits(in: text)
        
        // Then
        #expect(limits == [.visits: 2_000_000, .solutions: 128, .granuleSteps: 1])
    }
    
    @Test("an empty file and a table without keys set no limit")
    func readsNothing() throws {
        // Given
        let texts = ["", "\n\n", "[limits]\n"]
        
        // When
        let limits = try texts.map { try sut.limits(in: $0) }
        
        // Then
        #expect(limits == [[:], [:], [:]])
    }
    
    @Test("each line not of the subset is refused with its number and why", arguments: [
        ("[limits]\nvisits = 0", 2, "visits is not a positive integer of at most 9007199254740991"),
        ("[limits]\nvisits = 007", 2, "visits is not a positive integer of at most 9007199254740991"),
        ("[limits]\nvisits = +5", 2, "visits is not a positive integer of at most 9007199254740991"),
        ("[limits]\nvisits = 1__000", 2, "visits is not a positive integer of at most 9007199254740991"),
        ("[limits]\nvisits = _1", 2, "visits is not a positive integer of at most 9007199254740991"),
        ("[limits]\nvisits = 1_", 2, "visits is not a positive integer of at most 9007199254740991"),
        ("[limits]\nvisits = 0x10", 2, "visits is not a positive integer of at most 9007199254740991"),
        ("[limits]\nvisits = 1e3", 2, "visits is not a positive integer of at most 9007199254740991"),
        ("[limits]\nvisits = \"5\"", 2, "visits is not a positive integer of at most 9007199254740991"),
        ("[limits]\nvisits = 9007199254740992", 2, "visits is not a positive integer of at most 9007199254740991"),
        ("[limits]\nvisits = 1\nvisits = 2", 3, "key visits given twice"),
        ("[limits]\nsearch = 1", 2, "unknown key search in [limits]"),
        ("visits = 1", 1, "unknown key visits outside [limits]"),
        ("[limit]", 1, "unknown table [limit]"),
        ("[limits]\n[limits]", 2, "table [limits] given twice"),
        ("[[limits]]", 1, "not a blank line, a comment, [table] or key = <integer>"),
        ("[limits]\nvisits", 2, "not a blank line, a comment, [table] or key = <integer>"),
        ("[limits]\nvisits =", 2, "not a blank line, a comment, [table] or key = <integer>"),
        ("[limits]\n\"visits\" = 1", 2, "not a blank line, a comment, [table] or key = <integer>"),
        ("[limits]\nlimits.visits = 1", 2, "not a blank line, a comment, [table] or key = <integer>")
    ])
    func refusesLine(text: String, line: Int, problem: String) {
        // Given
        let expected = ConfigFault(path: "/home/config.toml", line: line, problem: problem)
        
        // When
        let fault = refusal { () throws(ConfigFault) in try sut.limits(in: text) }
        
        // Then
        #expect(fault == expected)
    }
    
    @Test("the file is in akasha under an absolute XDG_CONFIG_HOME, and else under .config in HOME")
    func placesFile() {
        // Given
        let sut = [
            ["XDG_CONFIG_HOME": "/x/config", "HOME": "/home/mara"],
            ["XDG_CONFIG_HOME": "relative", "HOME": "/home/mara/"],
            ["XDG_CONFIG_HOME": ""],
            [:]
        ]
        
        // When
        let paths = sut.map { ConfigReader(environment: $0)?.path }
        
        // Then
        #expect(paths == [
            "/x/config/akasha/config.toml",
            "/home/mara/.config/akasha/config.toml",
            nil,
            nil
        ])
    }
    
    @Test("no file sets no limit, and a file that cannot be read is refused without a line")
    func readsFile() throws {
        // Given
        let folder = try TemporaryFolder()
        let sut = (
            missing: ConfigReader(path: folder.url.appending(path: "config.toml").path(percentEncoded: false)),
            folder: ConfigReader(path: folder.url.path(percentEncoded: false))
        )
        
        // When
        let limits = try sut.missing.limits()
        let fault = refusal { () throws(ConfigFault) in try sut.folder.limits() }
        
        // Then
        #expect(limits.isEmpty)
        #expect(fault == ConfigFault(path: sut.folder.path, line: nil, problem: "cannot be read as UTF-8 text"))
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The fault `read` throws; `nil` where it throws none.
    private func refusal(_ read: () throws(ConfigFault) -> [ResourceLimit: Int]) -> ConfigFault? {
        do throws(ConfigFault) {
            _ = try read()
            
            return nil
        } catch {
            return error
        }
    }
}
