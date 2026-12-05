//
//  CommandResult.swift
//  Akasha
//

/// What a command writes to standard output and to standard error, and the status it exits with (AKASHA-10,
/// Commands).
public struct CommandResult: Equatable, Sendable {
    // MARK: - Property
    /// One JSON value in the indented form followed by a line break, or the text of `help`; nothing where the status
    /// is 2.
    public let standardOutput: String
    /// One line saying why the command cannot run where the status is 2; nothing otherwise.
    public let standardError: String
    /// 0 where the command answers, 1 where it refuses, 2 where it cannot run.
    public let status: Int32
    
    // MARK: - Initializer
    init(standardOutput: String, standardError: String = "", status: Int32) {
        self.standardOutput = standardOutput
        self.standardError = standardError
        self.status = status
    }
    
    /// A command that cannot run, for `failure`: nothing on standard output and its line on standard error.
    init(_ failure: CommandFailure) {
        self.init(standardOutput: "", standardError: failure.line, status: 2)
    }
    
    // MARK: - Public
    // MARK: - Private
}
