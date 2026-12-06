//
//  ConfigFault.swift
//  Akasha
//

/// Why the config file cannot be taken (AKASHA-10, Resource limits): it cannot be read, or a line of it is not of the
/// forms the file takes.
struct ConfigFault: Error, Equatable {
    // MARK: - Property
    /// The file's path.
    let path: String
    /// The number of the line at fault, counted from 1; `nil` where the file as a whole is.
    let line: Int?
    /// What is wrong, in a few words.
    let problem: String
    
    // MARK: - Initializer
    init(path: String, line: Int?, problem: String) {
        self.path = path
        self.line = line
        self.problem = problem
    }
    
    // MARK: - Public
    // MARK: - Private
}
