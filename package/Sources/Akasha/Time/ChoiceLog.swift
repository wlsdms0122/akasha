//
//  ChoiceLog.swift
//  Akasha
//

/// The choices a `ChoiceTable` makes nodes of while a proposition is read, for a string, fluent, position, knowing,
/// believing or taking part no record reads. A class, as every copy of one table notes into one log.
final class ChoiceLog {
    // MARK: - Property
    /// The choices made while noting; `nil` while not, so that reading outside `noting(_:)` keeps none.
    private var made: [Choice]?
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    func note(_ choice: Choice) {
        made?.append(choice)
    }
    
    /// What `read` gives, and the choices made while it reads, in the order made.
    func noting<Result>(_ read: () -> Result) -> (result: Result, made: [Choice]) {
        let outer = made
        made = []
        let result = read()
        let noted = made ?? []
        made = outer.map { $0 + noted }
        
        return (result: result, made: noted)
    }
    
    // MARK: - Private
}
