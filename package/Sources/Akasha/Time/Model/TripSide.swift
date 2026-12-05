//
//  TripSide.swift
//  Akasha
//

/// One side of a stay on which a trip to an instant may lie (`WhereaboutsReader`): from the stay's end to the instant,
/// or from the instant to the stay's start, with the means the trip may have and the atoms under which the side is
/// there, as a lasting stay ends only where it is cut.
struct TripSide {
    // MARK: - Property
    let leave: Int
    let arrive: Int
    let means: [String?]
    let atoms: [TimeAtom]
    
    // MARK: - Initializer
    init(leave: Int, arrive: Int, means: [String?], atoms: [TimeAtom]) {
        self.leave = leave
        self.arrive = arrive
        self.means = means
        self.atoms = atoms
    }
    
    // MARK: - Public
    // MARK: - Private
}
