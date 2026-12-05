//
//  CommandResult.swift
//  Akasha
//

/// What a command writes to standard output and the status it exits with (AKASHA-7, Commands).
public struct CommandResult: Equatable, Sendable {
    // MARK: - Property
    /// A command that cannot run: its arguments are not of a command's form, a path it must make exists or one it
    /// must read is not a folder, or a file cannot be opened or made.
    static let failure = CommandResult(standardOutput: "", status: 2)
    
    /// One JSON value in the indented form followed by a line break; nothing where the status is 2.
    public let standardOutput: String
    /// 0 where the command answers, 1 where it refuses, 2 where it cannot run.
    public let status: Int32
    
    // MARK: - Initializer
    init(standardOutput: String, status: Int32) {
        self.standardOutput = standardOutput
        self.status = status
    }
    
    // MARK: - Public
    // MARK: - Private
}
