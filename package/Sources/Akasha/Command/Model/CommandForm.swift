//
//  CommandForm.swift
//  Akasha
//

import Foundation

/// A command line of one of the forms of AKASHA-10, Commands, its paths read against the current folder.
enum CommandForm: Equatable {
    // MARK: - Property
    /// `akasha init <world>`.
    case initialize(world: URL)
    /// `akasha apply <world>`, with `--dry-run` a dry run; `search` is the search limit (AKASHA-10, Search limit).
    case apply(world: URL, isDryRun: Bool, search: Int)
    case export(world: URL, folder: URL)
    case `import`(folder: URL, world: URL, search: Int)
    /// `akasha ask <world> <question>`, with `--with <batch file>` the file's batch.
    case ask(world: URL, question: String, batch: URL?, search: Int)
    /// `akasha help` or `akasha --help`, or with a command's name, `akasha help <command>` or
    /// `akasha <command> ... --help`.
    case help(command: String?)
    
    /// The search limit (AKASHA-10, Search limit), the default for a command that takes none.
    var search: Int {
        switch self {
        case let .apply(_, _, search), let .import(_, _, search), let .ask(_, _, _, search):
            return search
            
        case .initialize, .export, .help:
            return WorkBudget.defaultSearch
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
            
        case "init" where operands.count == 1:
            self = .initialize(world: Self.path(operands[0]))
            
        case "apply" where !operands.isEmpty:
            guard
                let options = Self.options(operands.dropFirst(), flags: ["--dry-run"], values: ["--search"]),
                let search = Self.search(options["--search"])
            else {
                return nil
            }
            
            self = .apply(world: Self.path(operands[0]), isDryRun: options["--dry-run"] != nil, search: search)
            
        case "export" where operands.count == 2:
            self = .export(world: Self.path(operands[0]), folder: Self.path(operands[1]))
            
        case "import" where operands.count >= 2:
            guard
                let options = Self.options(operands.dropFirst(2), flags: [], values: ["--search"]),
                let search = Self.search(options["--search"])
            else {
                return nil
            }
            
            self = .import(folder: Self.path(operands[0]), world: Self.path(operands[1]), search: search)
            
        case "ask" where operands.count >= 2 && QuestionAsker.names.contains(operands[1]):
            guard
                let options = Self.options(operands.dropFirst(2), flags: [], values: ["--with", "--search"]),
                let search = Self.search(options["--search"])
            else {
                return nil
            }
            
            self = .ask(
                world: Self.path(operands[0]),
                question: operands[1],
                batch: options["--with"].map(Self.path),
                search: search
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
    
    /// The options after a command's other arguments, in any order and each at most once, by name: each of `flags`
    /// alone, with an empty value, and each of `values` with the argument after it. `nil` where an argument is of
    /// neither, an option is given twice, or one of `values` is last.
    private static func options(
        _ arguments: ArraySlice<String>,
        flags: Set<String>,
        values: Set<String>
    ) -> [String: String]? {
        var options: [String: String] = [:]
        var rest = arguments[...]
        while let name = rest.popFirst() {
            guard options[name] == nil else { return nil }
            
            if flags.contains(name) {
                options[name] = ""
            } else if values.contains(name), let value = rest.popFirst() {
                options[name] = value
            } else {
                return nil
            }
        }
        
        return options
    }
    
    /// The search limit `--search` gives (AKASHA-10, Search limit): a positive integer in decimal digits without
    /// leading zeros, at most 2^53 - 1 as a JSON integer is (AKASHA-1, JSON values); the implementation's own where
    /// the option is absent, and `nil` where its value is of no such form.
    private static func search(_ argument: String?) -> Int? {
        guard let argument else { return WorkBudget.defaultSearch }
        guard
            let first = argument.utf8.first,
            first != UInt8(ascii: "0"),
            argument.utf8.allSatisfy({ (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }),
            let value = Int(argument),
            value <= 9_007_199_254_740_991
        else {
            return nil
        }
        
        return value
    }
}
