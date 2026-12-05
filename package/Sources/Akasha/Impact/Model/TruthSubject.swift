//
//  TruthSubject.swift
//  Akasha
//

/// What an entry of an impact's `truth` is of (AKASHA-2, Claims; Statements).
enum TruthSubject: Equatable, Sendable {
    // MARK: - Property
    /// By its name, `<event id>/<n>`.
    case claim(String)
    /// By its id.
    case statement(String)
    
    /// The claim's name or the statement's id, which `truth` is ordered by.
    var name: String {
        switch self {
        case let .claim(name), let .statement(name):
            return name
        }
    }
    
    var member: JSONMember {
        switch self {
        case let .claim(name):
            return JSONMember(name: "claim", value: .string(name))
            
        case let .statement(id):
            return JSONMember(name: "statement", value: .string(id))
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
