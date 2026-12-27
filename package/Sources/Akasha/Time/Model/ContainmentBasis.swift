//
//  ContainmentBasis.swift
//  Akasha
//

/// What says that a place contains another at an instant.
enum ContainmentBasis: Hashable {
    // MARK: - Property
    /// `located`: the links lead there, and no stay rules it out.
    case located
    /// The links alone, those by stays and those by positions, whatever `located` gives.
    case put
    /// The links by stays alone, without those of the place `leaver`: what they lead on only by way of it is in none.
    case stayed(leaver: String)
    
    /// What names the basis among the names of truth nodes.
    var name: String {
        switch self {
        case .located:
            return "located"
            
        case .put:
            return "put"
            
        case let .stayed(leaver):
            return "stayed \(leaver)"
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
