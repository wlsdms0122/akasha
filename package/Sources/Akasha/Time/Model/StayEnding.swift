//
//  StayEnding.swift
//  Akasha
//

/// The last instant of a stay (`Whereabout`): its node, and the atoms under which the stay ends there, empty for one
/// that surely does.
struct StayEnding {
    // MARK: - Property
    let node: Int
    let atoms: [TimeAtom]
    
    // MARK: - Initializer
    init(node: Int, atoms: [TimeAtom]) {
        self.node = node
        self.atoms = atoms
    }
    
    // MARK: - Public
    // MARK: - Private
}
