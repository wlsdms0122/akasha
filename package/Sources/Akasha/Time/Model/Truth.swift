//
//  Truth.swift
//  Akasha
//

/// The truth of a proposition across the histories the records allow (AKASHA-2, Truth): its supervaluation, or
/// `undecided` where the search bounded to decide it stops first or finds no placement it can confirm.
enum Truth: String, Equatable {
    // MARK: - Property
    /// True in every history.
    case `true`
    /// False in every history.
    case `false`
    /// True in one history and false in another.
    case open
    /// Not decided: the search stops first, or no placement within the networks it settles meets every constraint.
    case undecided
    
    // MARK: - Initializer
    /// From the searches for a history where the proposition holds and for one where it fails. Only a search with none
    /// left proves anything of every history, and only placements found on both sides prove `open`. Where both sides
    /// are left with none, the records allow no history, and neither truth is found in one.
    init(holds: SearchOutcome, fails: SearchOutcome) {
        switch (holds, fails) {
        case (.empty, .empty):
            self = .undecided
            
        case (_, .empty):
            self = .true
            
        case (.empty, _):
            self = .false
            
        case (.found, .found):
            self = .open
            
        default:
            self = .undecided
        }
    }
    
    // MARK: - Public
    // MARK: - Private
}
