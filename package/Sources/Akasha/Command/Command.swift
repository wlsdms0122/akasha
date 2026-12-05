//
//  Command.swift
//  Akasha
//

import Foundation

/// A command of the command line `akasha` (AKASHA-7, Commands), run from its arguments and standard input.
public struct Command {
    // MARK: - Property
    private let arguments: [String]
    private let empty = JSONValue.object(JSONObject(distinct: []))
    
    // MARK: - Initializer
    /// `arguments` are the command line's after the program's name.
    public init(arguments: [String]) {
        self.arguments = arguments
    }
    
    // MARK: - Public
    /// Runs the command; `input` reads standard input, which only `apply` and `ask` read.
    public func run(input: () throws -> [UInt8]) -> CommandResult {
        guard let form = CommandForm(arguments) else { return .failure }
        
        do {
            return CommandResult(standardOutput: text(try answer(form, input: input)), status: 0)
        } catch let refusal as Refusal {
            return CommandResult(standardOutput: text(refusal.json), status: 1)
        } catch let refusal as StageRefusal<ShapeReason> {
            return CommandResult(standardOutput: text(Refusal.shape(refusal).json), status: 1)
        } catch let refusal as QuestionRefusal {
            return CommandResult(standardOutput: text(refusal.json), status: 1)
        } catch {
            return .failure
        }
    }
    
    // MARK: - Private
    private func answer(_ form: CommandForm, input: () throws -> [UInt8]) throws -> JSONValue {
        switch form {
        case let .initialize(world):
            try WorldBundle(url: world).create()
            return empty
            
        case let .apply(world, isDryRun):
            let batch = try input()
            let applier = BatchApplier(bundle: WorldBundle(url: world), validator: CanonValidator())
            return try (isDryRun ? applier.dryRun(batch) : applier.apply(batch)).json
            
        case let .export(world, folder):
            // A folder that exists is not made, which is checked before the world is read.
            guard !exists(folder) else { throw WorldError.exists }
            
            try ExportWriter(url: folder).write(try WorldBundle(url: world).read())
            return empty
            
        case let .import(folder, world):
            guard !exists(world) else { throw WorldError.exists }
            
            let export = try ExportReader(url: folder).read()
            try BatchApplier(bundle: WorldBundle(url: world), validator: CanonValidator()).importing(export)
            return empty
            
        case let .ask(world, question, batch):
            // The batch file is read first, so a file that cannot be opened stops the command before the world is.
            let text = try batch.map { try [UInt8](Data(contentsOf: $0)) }
            let applier = BatchApplier(bundle: WorldBundle(url: world), validator: CanonValidator())
            let history = try text.map { try applier.asked($0) } ?? applier.stored()
            
            return try QuestionAsker(world: history).answer(question, input: try input())
        }
    }
    
    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }
    
    private func text(_ value: JSONValue) -> String {
        JSONWriter(form: .indented).write(value) + "\n"
    }
}
