//
//  StagePoint.swift
//  Akasha
//

/// The instant a proposition of stages is read at: an anchor's point, or a node of its own that `atoms` place in a
/// time.
struct StagePoint {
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
