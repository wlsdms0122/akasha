//
//  ChoiceLog.swift
//  Akasha
//

/// The choices a `ChoiceTable` makes nodes of while a proposition is read, for a string, fluent, position, knowing,
/// believing or taking part no record reads, and which choices a reading reads. A history makes each once, so one read
/// again is the one made. A class, as every copy of one table adds to one log; a search drops those it makes
/// (`scoped(_:)`).
final class ChoiceLog {
    // MARK: - Property
    /// The choices made and the branch each is read in, in the order made.
    private(set) var made: [(branch: String?, choice: Choice)] = []
    /// The choices read while noting, each with the branch it is read in, in the order first read; `nil` while not.
    private var noted: [(branch: String?, choice: Choice)]?
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// What `read` gives of the first choice made that it gives something of.
    func first<Value>(_ read: (String?, Choice) -> Value?) -> Value? {
        for entry in made {
            guard let value = read(entry.branch, entry.choice) else { continue }
            
            note(entry.choice, in: entry.branch)
            
            return value
        }
        
        return nil
    }
    
    func add(_ choice: Choice, in branch: String?) {
        made.append((branch: branch, choice: choice))
        note(choice, in: branch)
    }
    
    /// Notes the choice as read in `branch`, each once, while noting.
    func note(_ choice: Choice, in branch: String?) {
        guard noted?.contains(where: { $0.choice.nodes == choice.nodes }) == false else { return }
        
        noted?.append((branch: branch, choice: choice))
    }
    
    /// What `read` gives, and the choices read while it reads, each with its branch, in the order first read.
    func noting<Result>(_ read: () -> Result) -> (result: Result, read: [(branch: String?, choice: Choice)]) {
        let outer = noted
        noted = []
        let result = read()
        let inner = noted ?? []
        noted = outer
        inner.forEach { note($0.choice, in: $0.branch) }
        
        return (result: result, read: inner)
    }
    
    /// What `read` gives, the choices it makes made for it alone: the log keeps those made before.
    func scoped<Result>(_ read: () throws -> Result) rethrows -> Result {
        let outer = made
        defer { made = outer }
        
        return try read()
    }
    
    // MARK: - Private
}
