//
//  CommandForm.swift
//  Akasha
//

import Foundation

/// A command line of one of the forms of AKASHA-7, Commands, its paths read against the current folder.
enum CommandForm: Equatable {
    // MARK: - Property
    /// `akasha init <world>`.
    case initialize(world: URL)
    case apply(world: URL, isDryRun: Bool)
    case export(world: URL, folder: URL)
    case `import`(folder: URL, world: URL)
    /// `akasha ask <world> <question>`, with `--with <batch file>` the file's batch.
    case ask(world: URL, question: String, batch: URL?)
    
    // MARK: - Initializer
    /// The form of `arguments`, the command line's after the program's name; `nil` where they are of none.
    init?(_ arguments: [String]) {
        guard let name = arguments.first, !arguments.contains(where: \.isEmpty) else { return nil }
        
        let paths = arguments.dropFirst().map { URL(filePath: $0, relativeTo: .currentDirectory()).absoluteURL }
        switch (name, paths.count) {
        case ("init", 1):
            self = .initialize(world: paths[0])
            
        case ("apply", 1):
            self = .apply(world: paths[0], isDryRun: false)
            
        case ("apply", 2) where arguments[2] == "--dry-run":
            self = .apply(world: paths[0], isDryRun: true)
            
        case ("export", 2):
            self = .export(world: paths[0], folder: paths[1])
            
        case ("import", 2):
            self = .import(folder: paths[0], world: paths[1])
            
        case ("ask", 2) where QuestionAsker.names.contains(arguments[2]):
            self = .ask(world: paths[0], question: arguments[2], batch: nil)
            
        case ("ask", 4) where QuestionAsker.names.contains(arguments[2]) && arguments[3] == "--with":
            self = .ask(world: paths[0], question: arguments[2], batch: paths[3])
            
        default:
            return nil
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
