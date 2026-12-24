//
//  CommandFailure.swift
//  Akasha
//

import Foundation

/// Why a command cannot run and exits 2, as the one line it writes to standard error.
enum CommandFailure: Equatable {
    // MARK: - Property
    /// The command-line arguments are not of a command's form.
    case arguments([String])
    /// A world or a folder the command must make already exists.
    case exists(URL)
    /// A world or a folder the command must read is not a folder.
    case notFolder(URL)
    /// A file the command must read cannot be opened, or a file or folder it must make cannot be made.
    case file(String)
    /// The config file cannot be read, or a line of it is not of its forms.
    case config(ConfigFault)
    
    /// The line written to standard error, with its line break.
    var line: String {
        switch self {
        case let .arguments(arguments):
            let written = arguments.isEmpty ? "none" : arguments.map(quoted).joined(separator: " ")
            return "akasha: arguments not of a command's form: \(written); see akasha help\n"
            
        case let .exists(url):
            return "akasha: path exists: \(path(url))\n"
            
        case let .notFolder(url):
            return "akasha: not a folder: \(path(url))\n"
            
        case let .file(description):
            return "akasha: file cannot be opened or made: \(oneLine(description))\n"
            
        case let .config(fault):
            let line = fault.line.map { " line \($0)" } ?? ""
            return "akasha: config file \(escaped(fault.path))\(line): \(fault.problem)\n"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
    private func path(_ url: URL) -> String {
        escaped(url.path(percentEncoded: false))
    }
    
    /// `text` with each line break written as its escape, such as `\n`.
    private func escaped(_ text: String) -> String {
        text.map { character in
            character.isNewline
                ? character.unicodeScalars.map { $0.escaped(asASCII: true) }.joined()
                : String(character)
        }.joined()
    }
    
    /// An argument as typed where it is a plain word, and in double quotes otherwise.
    private func quoted(_ argument: String) -> String {
        let plain = !argument.isEmpty && argument.allSatisfy { !$0.isWhitespace && $0 != "\"" }
        
        return plain ? argument : "\"\(escaped(argument))\""
    }
    
    /// `text` with each line break and the white space around it written as one space.
    private func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
    }
}
