//
//  TripRoutes.swift
//  Akasha
//

/// The routes a trip may take in the histories where `atoms` hold (AKASHA-11, Routes): `taken` it may take, and
/// `undecided` it may or may not, by their indices in `TravelTime.routes`.
struct TripRoutes {
    // MARK: - Property
    let atoms: [TimeAtom]
    let taken: [Int]
    let undecided: [Int]
    
    // MARK: - Initializer
    init(atoms: [TimeAtom], taken: [Int], undecided: [Int]) {
        self.atoms = atoms
        self.taken = taken
        self.undecided = undecided
    }
    
    // MARK: - Public
    // MARK: - Private
}
