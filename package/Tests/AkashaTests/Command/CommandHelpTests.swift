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
    private let commands = ["init", "apply", "ask", "export", "import", "help", "--version"]
    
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
        #expect(lines.contains { $0.hasPrefix("--version ") && $0.contains("input: none; ") })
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
            #expect(lines.first?.hasPrefix("Usage: akasha \(command)") == true)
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
    
    @Test("help of ask writes each question with its input, its answer and its answer's fields, in the table's order")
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
            let fields = type.answerFields.map { "      \($0)" }
            #expect(index.map { Array(lines[($0 + 3)...].prefix(fields.count)) } == fields, "\(name)")
        }
        #expect(lines.contains(#"    input: {"id": <id>}"#))
        let who = #"    input: {"event": <event id>, "at"?: <anchor or time>} or {"that": <proposition>, "at"?: "#
            + "<anchor or time>}"
        #expect(lines.contains(who))
    }
    
    @Test("help of ask writes page once, with the list it cuts of each question that takes it and of no other")
    func helpOfAskPage() {
        // Given
        let sut = Command(arguments: ["help", "ask"])
        
        // When
        let text = sut.run(input: unread).standardOutput
        
        // Then
        let lines = text.split(separator: "\n").filter { $0.hasPrefix("<page> is ") }
        #expect(lines.count == 1)
        for (name, type) in QuestionAsker.questions {
            let named = lines.first?.contains(" of \(name)") ?? false
            #expect(named == (type.list != nil), "\(name)")
            if let list = type.list {
                #expect(lines.first?.contains("\(list) of \(name)") == true, "\(name)")
            }
        }
    }
    
    @Test("help of apply lists each record type the reader knows with its fields, and the forms of their values")
    func helpOfApply() {
        // Given
        let sut = Command(arguments: ["help", "apply"])
        
        // When
        let text = sut.run(input: unread).standardOutput
        
        // Then
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        for type in RecordType.allCases {
            let index = lines.firstIndex(of: "  \(type.rawValue)")
            #expect(index != nil, "\(type.rawValue)")
            let fields = RecordHelp.fields(of: type)
            #expect(index.map { Array(lines[($0 + 1)...].prefix(fields.count)) } == fields.map { "    \($0)" })
        }
        for form in ["<id>", "<time>", "<anchor>", "<date>", "<span>", "<proposition>", "<fluent pattern>", "<mark>"] {
            #expect(lines.contains { $0.hasPrefix("  \(form) is ") }, "\(form)")
        }
    }
    
    @Test("help of ask gives the forms of the values answers hold, each truth once, and the shared top-level fields")
    func helpOfAskForms() {
        // Given
        let sut = Command(arguments: ["help", "ask"])
        
        // When
        let text = sut.run(input: unread).standardOutput
        
        // Then
        let lines = text.split(separator: "\n").map(String.init)
        for form in ["<range>", "<length>", "<bound>", "<ages>", "<truth>", "<lapse>"] {
            #expect(lines.contains { $0.hasPrefix("  \(form) is ") }, "\(form)")
        }
        #expect(lines.filter { $0.contains(#""not-in-canon":"#) }.count == 1)
        #expect(lines.contains { $0.hasPrefix("  limits_reached: ") })
        #expect(lines.contains { $0.hasPrefix("  branches: ") })
    }
    
    @Test("help of apply writes each part of the impact and the reasons of each phase, with what each field holds")
    func helpOfApplyOutputs() {
        // Given
        let sut = Command(arguments: ["help", "apply"])
        
        // When
        let text = sut.run(input: unread).standardOutput
        
        // Then
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        for part in Impact.parts {
            let index = lines.firstIndex(of: "  \(part.name): [\(part.form)], \(part.lists)")
            let fields = part.fields.map { "    \($0)" }
            #expect(index.map { Array(lines[($0 + 1)...].prefix(fields.count)) } == fields, "\(part.name)")
        }
        let reasons: [(String, any PhaseReason.Type)] = [
            ("shape", ShapeReason.self),
            ("reference", ReferenceReason.self),
            ("time", TimeReason.self),
            ("checks", CheckReason.self)
        ]
        for (phase, type) in reasons {
            let index = lines.firstIndex(of: "  \(phase): \(type.form)")
            let fields = type.fields.map { "    \($0)" }
            #expect(index.map { Array(lines[($0 + 1)...].prefix(fields.count)) } == fields, "\(phase)")
        }
        for problem in ShapeProblem.allCases {
            #expect(lines.contains(#"      "\#(problem.rawValue)": \#(problem.meaning)"#), "\(problem)")
        }
        #expect(lines.contains { $0.hasPrefix("    \(TravelCheck.name): ") })
        #expect(lines.contains { $0.hasPrefix("  limits_reached: ") })
    }
    
    @Test("help of ask points to help of apply for the forms its inputs use")
    func helpOfAskPointsToForms() {
        // Given
        let sut = Command(arguments: ["help", "ask"])
        
        // When
        let text = sut.run(input: unread).standardOutput
        
        // Then
        #expect(text.contains("are those akasha help apply gives."))
    }
    
    @Test("each example batch of help of apply is accepted, applied in order to a fresh world")
    func helpOfApplyExamples() throws {
        // Given
        let folder = try TemporaryFolder()
        let world = folder.url.appending(path: "examples.akasha").path(percentEncoded: false)
        _ = Command(arguments: ["init", world]).run { [] }
        let sut = Command(arguments: ["apply", world])
        
        // When
        let text = Command(arguments: ["help", "apply"]).run(input: unread).standardOutput
        let batches = examples(in: text)
        let results = batches.map { batch in sut.run { Array(batch.utf8) } }
        
        // Then
        #expect(batches.count == 2)
        for (batch, result) in zip(batches, results) {
            #expect(result.status == 0, "\(batch)\n\(result.standardOutput)")
        }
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
    /// The example batches of `text`, each the lines from one that starts `{"rationale"` to the line `]}`.
    private func examples(in text: String) -> [String] {
        var batches: [String] = []
        var batch: [Substring]?
        for line in text.split(separator: "\n") {
            if line.hasPrefix(#"{"rationale""#) {
                batch = []
            }
            batch?.append(line)
            if line == "]}", let lines = batch {
                batches.append(lines.joined(separator: "\n"))
                batch = nil
            }
        }
        
        return batches
    }
    
    /// Standard input, which help never reads.
    private func unread() -> [UInt8] {
        Issue.record("standard input is read")
        return []
    }
}
