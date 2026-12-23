//
//  ChoiceLog.swift
//  Akasha
//

/// The choices a `ChoiceTable` makes nodes of while a proposition is read, for a string, fluent, position, knowing,
/// believing or taking part no record reads. A history makes each once, so one read again is the one made. A class, as
/// every copy of one table adds to one log; a search drops those it makes (`scoped(_:)`).
final class ChoiceLog {
    // MARK: - Property
    /// The choices made and the branch each is read in, in the order made.
    private var made: [(branch: String?, choice: Choice)] = []
    /// The choices read while noting, in the order first read; `nil` while not.
    private var noted: [Choice]?
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    /// What `read` gives of the first choice made that it gives something of.
    func first<Value>(_ read: (String?, Choice) -> Value?) -> Value? {
        for entry in made {
            guard let value = read(entry.branch, entry.choice) else { continue }
            
            note(entry.choice)
            
            return value
        }
        
        return nil
    }
    
    func add(_ choice: Choice, in branch: String?) {
        made.append((branch: branch, choice: choice))
        note(choice)
    }
    
    /// What `read` gives, and the choices read while it reads, in the order first read.
    func noting<Result>(_ read: () -> Result) -> (result: Result, made: [Choice]) {
        let outer = noted
        noted = []
        let result = read()
        let inner = noted ?? []
        noted = outer
        inner.forEach(note)
        
        return (result: result, made: inner)
    }
    
    /// What `read` gives, the choices it makes made for it alone: the log keeps those made before.
    func scoped<Result>(_ read: () throws -> Result) rethrows -> Result {
        let outer = made
        defer { made = outer }
        
        return try read()
    }
    
    // MARK: - Private
    private func note(_ choice: Choice) {
        guard noted?.contains(where: { $0.nodes == choice.nodes }) == false else { return }
        
        noted?.append(choice)
    }
}
