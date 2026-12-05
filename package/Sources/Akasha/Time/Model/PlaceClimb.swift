//
//  PlaceClimb.swift
//  Akasha
//

/// What a climb up a place's `within` chain meets first (`PlaceContainment`): the place sought, the end of the chain,
/// or a mover, past which the chain says nothing.
enum PlaceClimb {
    // MARK: - Property
    case reached
    case missed
    case mover(String)
    
    /// Whether the place sought may contain the one climbed from: it is reached, or a mover is met first.
    var isMet: Bool {
        guard case .missed = self else { return true }
        
        return false
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
