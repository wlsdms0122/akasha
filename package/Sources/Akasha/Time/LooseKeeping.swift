//
//  LooseKeeping.swift
//  Akasha
//

/// A reading that the position of an entity does not lie in a place at an instant, for the loose places the time of a
/// trip may keep out of that place though they lie in it (`DeferredReadings`).
struct LooseKeeping {
    // MARK: - Property
    /// The place the position does not lie in.
    let place: String
    /// The one whose position it is.
    let entity: String
    /// The instant read.
    let node: Int
    /// The branch it is read in; `nil` in a world without branches.
    let branch: String?
    /// The loose places that may be kept out.
    let loose: Set<String>
    /// Reads where one of them may be kept out of the place at an instant, by how long a trip there may take alone.
    let mayKeep: (String, Int) -> TimeConstraint
    /// Reads where one of them is kept out of the place at an instant, with the definitions given for the nodes it
    /// reads.
    let read: (String, Int, TruthDefinitions) -> TimeConstraint
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
