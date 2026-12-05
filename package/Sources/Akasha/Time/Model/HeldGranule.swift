//
//  HeldGranule.swift
//  Akasha
//

/// The nodes of a granule's start and end and the atoms that place them.
struct HeldGranule {
    // MARK: - Property
    let start: Int
    let end: Int
    let atoms: [TimeAtom]
    
    // MARK: - Initializer
    init(start: Int, end: Int, atoms: [TimeAtom]) {
        self.start = start
        self.end = end
        self.atoms = atoms
    }
    
    // MARK: - Public
    // MARK: - Private
}
