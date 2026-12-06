//
//  CommandHelpTests.swift
//  AkashaTests
//

import Foundation
import Testing
@testable import Akasha

@Suite("Command Help Tests")
struct CommandHelpTests {
    // MARK: - Property
    private let commands = ["init", "apply", "ask", "export", "import", "help"]
    
    // MARK: - Initializer
    // MARK: - Test
    @Test("help and --help write the same text, exit 0, read no input and write nothing to standard error")
    func helpWritesText() {
        // Given
        let sut = (help: Command(arguments: ["help"]), dashed: Command(arguments: ["--help"]))
        
        // When
        let help = sut.help.run(input: unread)
        let dashed = sut.dashed.run(input: unread)
        
        // Then
        #expect(help.status == 0)
        #expect(help.standardError.isEmpty)
        #expect(help == dashed)
        #expect(help.standardOutput.hasSuffix("\n"))
    }
    
    @Test("help lists each command with its arguments, input and output in a line, the questions and the statuses")
    func helpListsCommands() {
        // Given
        let sut = Command(arguments: ["help"])
        
        // When
        let text = sut.run(input: unread).standardOutput
        
        // Then
        let lines = text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(lines.contains { $0.hasPrefix("init <world> ") && $0.hasSuffix("input: none; output: {} after "
            + "making an empty world") })
        #expect(lines.contains { $0.hasPrefix("apply <world> [--dry-run] ") && $0.contains("input: a batch; ") })
        #expect(lines.contains { $0.hasPrefix("ask <world> <question> [--with <batch file>] ") })
        #expect(lines.contains { $0.hasPrefix("export <world> <folder> ") })
        #expect(lines.contains { $0.hasPrefix("import <folder> <world> ") })
        #expect(lines.contains { $0.hasPrefix("help [<command>] ") })
        let questions = "Questions for ask: record, find, search, timeline, between, order, age, stages, who, where, "
            + "truth, changes, claims, open, fit."
        #expect(lines.contains(questions))
        #expect(lines.contains { $0.hasPrefix("0  ") })
        #expect(lines.contains { $0.hasPrefix("1  ") && $0.contains("refused") })
        #expect(lines.contains { $0.hasPrefix("2  ") && $0.contains("standard error") })
    }
    
    @Test("help lists each resource limit with its default and what it counts, the config file and the precedence")
    func helpListsLimits() {
        // Given
        let sut = Command(arguments: ["help"])
        
        // When
        let text = sut.run(input: unread).standardOutput
        
        // Then
        let lines = text.split(separator: "\n").map { $0.split(separator: " ").joined(separator: " ") }
        for limit in ResourceLimit.allCases {
            #expect(lines.contains("\(limit.name) \(limit.defaultValue) \(limit.summary)"))
        }
        #expect(lines.contains("visits 200000 branches one search for a history visits"))
        #expect(text.contains("$XDG_CONFIG_HOME/akasha/config.toml"))
        #expect(text.contains("$HOME/.config/akasha/config.toml"))
        #expect(text.contains("A limit is the value --limit gives it, or else the value the config file gives it, "
            + "or else its default."))
    }
    
    @Test("help names each question this implementation answers, from the one list ask reads")
    func helpNamesQuestions() {
        // Given
        let sut = Command(arguments: ["help"])
        
        // When
        let text = sut.run(input: unread).standardOutput
        
        // Then
        let line = text.split(separator: "\n").first { $0.hasPrefix("Questions for ask: ") }
        let names = line.map { $0.dropFirst("Questions for ask: ".count).dropLast().components(separatedBy: ", ") }
        #expect(names.map { Set($0) } == QuestionAsker.names)
        #expect(names?.count == QuestionAsker.names.count)
    }
    
    @Test("help of a command writes its usage, input and output, exits 0 and reads no input")
    func helpOfCommand() {
        for command in commands {
            // Given
            let sut = Command(arguments: ["help", command])
            
            // When
            let result = sut.run(input: unread)
            
            // Then
            let lines = result.standardOutput.split(separator: "\n", omittingEmptySubsequences: false)
            #expect(result.status == 0)
            #expect(result.standardError.isEmpty)
            #expect(lines.first?.hasPrefix("Usage: akasha \(command) ") == true)
            #expect(lines.contains { $0.hasPrefix("Input: ") })
            #expect(lines.contains { $0.hasPrefix("Output: ") })
        }
    }
    
    @Test("--help after a command's name is that command's help, whatever its other arguments, and reads no input")
    func dashedHelpOfCommand() {
        // Given
        let sut = [
            Command(arguments: ["apply", "--help"]),
            Command(arguments: ["apply", "world.akasha", "--help"]),
            Command(arguments: ["ask", "world.akasha", "truth", "--help"])
        ]
        
        // When
        let results = sut.map { $0.run(input: unread) }
        
        // Then
        #expect(results[0] == Command(arguments: ["help", "apply"]).run(input: unread))
        #expect(results[1] == results[0])
        #expect(results[2] == Command(arguments: ["help", "ask"]).run(input: unread))
    }
    
    @Test("help of ask writes each question with the form of its input, in the order of the questions table")
    func helpOfAsk() {
        // Given
        let sut = Command(arguments: ["help", "ask"])
        
        // When
        let text = sut.run(input: unread).standardOutput
        
        // Then
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let start = (lines.firstIndex { $0.hasPrefix("Questions, ") } ?? lines.endIndex) + 1
        let end = lines[start...].firstIndex(of: "") ?? lines.endIndex
        let names = lines[start..<end].filter { !$0.hasPrefix("   ") }.map { String($0.dropFirst(2)) }
        #expect(names == QuestionAsker.questions.map(\.name))
        for (name, type) in QuestionAsker.questions {
            let index = lines.firstIndex(of: "  \(name)")
            #expect(index.map { lines[$0 + 1] } == "    input: \(type.input)")
            #expect(index.map { lines[$0 + 2] } == "    answer: \(type.answer)")
        }
        #expect(lines.contains(#"    input: {"id": <id>}"#))
        #expect(lines.contains(#"    input: {"event": <event id>} or {"that": <proposition>}"#))
    }
    
    @Test("a command that cannot run writes one line on standard error that names the case it met")
    func failureLines() throws {
        // Given
        let folder = try TemporaryFolder()
        let file = folder.url.appending(path: "file")
        try Data().write(to: file)
        let path = file.path(percentEncoded: false)
        let sut = [
            (Command(arguments: []), "akasha: arguments not of a command's form: none; see akasha help\n"),
            (
                Command(arguments: ["apply", "a world", "--dry"]),
                "akasha: arguments not of a command's form: apply \"a world\" --dry; see akasha help\n"
            ),
            (Command(arguments: ["init", path]), "akasha: path exists: \(path)\n"),
            (Command(arguments: ["ask", path, "open"]), "akasha: not a folder: \(path)\n")
        ]
        
        for (command, line) in sut {
            // When
            let result = command.run { Array("{}".utf8) }
            
            // Then
            #expect(result == CommandResult(standardOutput: "", standardError: line, status: 2))
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Standard input, which help never reads.
    private func unread() -> [UInt8] {
        Issue.record("standard input is read")
        return []
    }
}
