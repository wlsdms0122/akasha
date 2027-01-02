//
//  CommandForm.swift
//  Akasha
//

import Foundation

/// A command line of one of the commands' forms, its paths read against the current folder.
enum CommandForm: Equatable {
    // MARK: - Property
    /// `akasha init <world>`.
    case initialize(world: URL)
    /// `akasha apply <world>`, with `--dry-run` a dry run; `limits` are the resource limits each `--limit` sets.
    case apply(world: URL, isDryRun: Bool, limits: [ResourceLimit: Int])
    case export(world: URL, folder: URL)
    case `import`(folder: URL, world: URL, limits: [ResourceLimit: Int])
    /// `akasha ask <world> <question>`, with `--with <batch file>` the file's batch.
    case ask(world: URL, question: String, batch: URL?, limits: [ResourceLimit: Int])
    /// `akasha help` or `akasha --help`, or with a command's name, `akasha help <command>` or
    /// `akasha <command> ... --help`.
    case help(command: String?)
    /// `akasha --version`.
    case version
    
    /// The resource limits the command line sets; `nil` for a command that takes none.
    var limits: [ResourceLimit: Int]? {
        switch self {
        case let .apply(_, _, limits), let .import(_, _, limits), let .ask(_, _, _, limits):
            return limits
            
        case .initialize, .export, .help, .version:
            return nil
        }
    }
    
    // MARK: - Initializer
    /// The form of `arguments`, the command line's after the program's name; `nil` where they are of none.
    init?(_ arguments: [String]) {
        guard let name = arguments.first, !arguments.contains(where: \.isEmpty) else { return nil }
        
        if CommandHelp.names.contains(name) && arguments.dropFirst().contains("--help") {
            self = .help(command: name)
            return
        }
        
        let operands = Array(arguments.dropFirst())
        switch name {
        case "help" where operands.isEmpty, "--help" where operands.isEmpty:
            self = .help(command: nil)
            
        case "help" where operands.count == 1 && CommandHelp.names.contains(operands[0]):
            self = .help(command: operands[0])
            
        case "--version" where operands.isEmpty:
            self = .version
            
        case "init" where operands.count == 1:
            self = .initialize(world: Self.path(operands[0]))
            
        case "apply" where !operands.isEmpty:
            guard
                let options = Self.options(operands.dropFirst(), flags: ["--dry-run"], values: []),
                let limits = Self.limits(options["--limit"])
            else {
                return nil
            }
            
            self = .apply(world: Self.path(operands[0]), isDryRun: options["--dry-run"] != nil, limits: limits)
            
        case "export" where operands.count == 2:
            self = .export(world: Self.path(operands[0]), folder: Self.path(operands[1]))
            
        case "import" where operands.count >= 2:
            guard
                let options = Self.options(operands.dropFirst(2), flags: [], values: []),
                let limits = Self.limits(options["--limit"])
            else {
                return nil
            }
            
            self = .import(folder: Self.path(operands[0]), world: Self.path(operands[1]), limits: limits)
            
        case "ask" where operands.count >= 2 && QuestionAsker.names.contains(operands[1]):
            guard
                let options = Self.options(operands.dropFirst(2), flags: [], values: ["--with"]),
                let limits = Self.limits(options["--limit"])
            else {
                return nil
            }
            
            self = .ask(
                world: Self.path(operands[0]),
                question: operands[1],
                batch: options["--with"]?.first.map(Self.path),
                limits: limits
            )
            
        default:
            return nil
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func path(_ argument: String) -> URL {
        URL(filePath: argument, relativeTo: .currentDirectory()).absoluteURL
    }
    
    /// The options after a command's other arguments, in any order, by name: each of `flags` alone, with no value,
    /// each of `values` with the argument after it, both at most once, and `--limit` with the argument after it any
    /// number of times. `nil` where an argument is of none of these, an option is given twice that may not be, or one
    /// with a value is last.
    private static func options(
        _ arguments: ArraySlice<String>,
        flags: Set<String>,
        values: Set<String>
    ) -> [String: [String]]? {
        var options: [String: [String]] = [:]
        var rest = arguments[...]
        while let name = rest.popFirst() {
            if flags.contains(name), options[name] == nil {
                options[name] = []
            } else if values.contains(name) && options[name] == nil || name == "--limit", let value = rest.popFirst() {
                options[name, default: []].append(value)
            } else {
                return nil
            }
        }
        
        return options
    }
    
    /// The resource limits the values of `--limit` set, each `<name>=<value>` with the name of a limit, at most once,
    /// and a positive integer of at most 2^53 - 1 in decimal digits without a leading zero; `nil` where one is of no
    /// such form.
    private static func limits(_ arguments: [String]?) -> [ResourceLimit: Int]? {
        var limits: [ResourceLimit: Int] = [:]
        for argument in arguments ?? [] {
            let sides = argument.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard
                sides.count == 2,
                let limit = ResourceLimit(rawValue: String(sides[0])),
                limits[limit] == nil,
                let value = ResourceLimit.value(of: sides[1])
            else {
                return nil
            }
            
            limits[limit] = value
        }
        
        return limits
    }
}
