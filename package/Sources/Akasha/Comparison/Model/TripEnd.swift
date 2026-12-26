//
//  TripEnd.swift
//  Akasha
//

/// What the routes of a trip meet at one of its ends, a stay: the places that contain the stay's place, itself among
/// them, and those that lie in it; `sure` in every history, `maybe` in some.
struct TripEnd {
    // MARK: - Property
    let containing: (sure: Set<String>, maybe: Set<String>)
    let inside: (sure: Set<String>, maybe: Set<String>)
    
    // MARK: - Initializer
    init(
        containing: (sure: Set<String>, maybe: Set<String>),
        inside: (sure: Set<String>, maybe: Set<String>)
    ) {
        self.containing = containing
        self.inside = inside
    }
    
    // MARK: - Public
    /// The places that contain this end and not `other`: those that may where `isUndecidedTaken`, and those that surely
    /// do elsewhere.
    func joins(apartFrom other: TripEnd, isUndecidedTaken: Bool) -> Set<String> {
        isUndecidedTaken
            ? containing.maybe.subtracting(other.containing.sure)
            : containing.sure.subtracting(other.containing.maybe)
    }
    
    // MARK: - Private
}
