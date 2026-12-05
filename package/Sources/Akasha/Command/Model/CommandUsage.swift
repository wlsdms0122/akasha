//
//  CommandUsage.swift
//  Akasha
//

/// How one command is used, as `help` writes it (AKASHA-10, Commands).
struct CommandUsage: Equatable {
    // MARK: - Property
    /// The command's name, its first argument.
    let name: String
    /// Its arguments after the name, optional ones in brackets.
    let arguments: String
    /// What it reads on standard input.
    let input: String
    /// What it writes to standard output.
    let output: String
    /// Lines that say more of it, each one sentence or a short list entry.
    let details: [String]
    
    // MARK: - Initializer
    init(name: String, arguments: String, input: String, output: String, details: [String]) {
        self.name = name
        self.arguments = arguments
        self.input = input
        self.output = output
        self.details = details
    }
    
    // MARK: - Public
    // MARK: - Private
}
