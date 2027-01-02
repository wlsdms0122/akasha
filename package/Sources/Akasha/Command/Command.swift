//
//  Command.swift
//  Akasha
//

import Foundation

/// A command of the command line `akasha`, run from its arguments and standard input.
public struct Command {
    // MARK: - Property
    private let arguments: [String]
    private let environment: [String: String]
    private let empty = JSONValue.object(JSONObject(distinct: []))
    private let version = JSONValue.object(JSONObject(distinct: [
        JSONMember(name: "version", value: .string(Version.release.text)),
        JSONMember(name: "specification", value: .string(Version.implementation.text))
    ]))
    
    // MARK: - Initializer
    /// `arguments` are the command line's after the program's name; `environment` places the config file, and without
    /// `XDG_CONFIG_HOME` or `HOME` none is read.
    public init(arguments: [String], environment: [String: String] = [:]) {
        self.arguments = arguments
        self.environment = environment
    }
    
    // MARK: - Public
    /// Runs the command; `input` reads standard input, which only `apply` and `ask` read.
    public func run(input: () throws -> [UInt8]) -> CommandResult {
        guard let form = CommandForm(arguments) else { return CommandResult(.arguments(arguments)) }
        
        let limits: ResourceLimits
        do throws(ConfigFault) {
            limits = try self.limits(of: form)
        } catch {
            return CommandResult(.config(error))
        }
        
        return ResourceLimits.$current.withValue(limits) {
            do {
                return CommandResult(standardOutput: try output(form, input: input), status: 0)
            } catch let refusal as Refusal {
                return CommandResult(standardOutput: text(refusal.json), status: 1)
            } catch let refusal as PhaseRefusal<ShapeReason> {
                return CommandResult(standardOutput: text(Refusal.shape(refusal).json), status: 1)
            } catch let refusal as PhaseRefusal<TimeReason> {
                return CommandResult(standardOutput: text(Refusal.time(refusal).json), status: 1)
            } catch let refusal as QuestionRefusal {
                return CommandResult(standardOutput: text(refusal.json), status: 1)
            } catch {
                return CommandResult(failure(error, of: form))
            }
        }
    }
    
    // MARK: - Private
    /// What the command writes to standard output where it answers.
    private func output(_ form: CommandForm, input: () throws -> [UInt8]) throws -> String {
        switch form {
        case let .help(command):
            return CommandHelp().text(of: command)
            
        case .version:
            return text(version)
            
        case let .initialize(world):
            try WorldBundle(url: world).create()
            return text(empty)
            
        case let .apply(world, isDryRun, _):
            let batch = try input()
            let applier = batchApplier(of: world)
            return text(try (isDryRun ? applier.dryRun(batch) : applier.apply(batch)).json)
            
        case let .export(world, folder):
            // A folder that exists is not made, which is checked before the world is read.
            guard !exists(folder) else { throw WorldError.exists }
            
            try ExportWriter(url: folder).write(try WorldBundle(url: world).read())
            return text(empty)
            
        case let .import(folder, world, _):
            guard !exists(world) else { throw WorldError.exists }
            
            let export = try ExportReader(url: folder).read()
            try batchApplier(of: world).importing(export)
            return text(empty)
            
        case let .ask(world, question, batch, _):
            // The batch file is read first, so a file that cannot be opened stops the command before the world is.
            let change = try batch.map { try [UInt8](Data(contentsOf: $0)) }
            let applier = batchApplier(of: world)
            // The work of holding the copy a batch leaves to the phases bears on an answer only where the answer reads
            // its histories; the histories of a stored world are found only where the question reads them.
            let limits = ResourceLimits.current
            let reading = limits.renewed
            let history: WorldHistory
            do {
                history = try ResourceLimits.$current.withValue(reading) {
                    try change.map { try applier.asked($0) } ?? applier.stored()
                }
            } catch {
                limits.record(reading.reached)
                throw error
            }
            let asked = try QuestionAsker(world: history).asked(question, input: try input())
            if asked.readsHistories {
                limits.record(reading.reached)
            }
            
            return text(asked.answer)
        }
    }
    
    /// The resource limits of the command of `form`, each at the value the command line gives it, or else the config
    /// file, or else at its default. A command that takes no limits reads no config file.
    private func limits(of form: CommandForm) throws(ConfigFault) -> ResourceLimits {
        guard let set = form.limits else { return ResourceLimits() }
        
        let configured = try ConfigReader(environment: environment)?.limits() ?? [:]
        
        return ResourceLimits(configured.merging(set) { _, given in given })
    }
    
    private func batchApplier(of world: URL) -> BatchApplier<CanonValidator> {
        BatchApplier(bundle: WorldBundle(url: world), validator: CanonValidator())
    }
    
    /// Why the command of `form` cannot run, from the error that stopped it.
    private func failure(_ error: any Error, of form: CommandForm) -> CommandFailure {
        switch (error as? WorldError, form) {
        case let (.exists?, .initialize(url)), let (.exists?, .import(_, url, _)), let (.exists?, .export(_, url)):
            return .exists(url)
            
        case let (.notFolder?, .apply(url, _, _)), let (.notFolder?, .ask(url, _, _, _)),
            let (.notFolder?, .export(url, _)), let (.notFolder?, .import(url, _, _)):
            return .notFolder(url)
            
        case (.notFileName?, _):
            return .file("a record's id cannot name a file of the export")
            
        case let (.database(message)?, _):
            return .file("the world's database: \(message)")
            
        default:
            return .file(error.localizedDescription)
        }
    }
    
    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }
    
    /// The value as the command writes it: an object made where some of the command's work stopped at a resource limit
    /// holds `limits_reached` too, the names of the limits it stopped at.
    private func text(_ value: JSONValue) -> String {
        var written = value
        let reached = ResourceLimits.current.reached
        if !reached.isEmpty, case let .object(object) = value {
            let names = JSONValue.array(reached.map { .string($0.name) })
            let member = JSONMember(name: "limits_reached", value: names)
            written = .object(JSONObject(distinct: object.members + [member]))
        }
        
        return JSONWriter(form: .indented).write(written) + "\n"
    }
}
