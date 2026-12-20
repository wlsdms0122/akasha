//
//  LatticeKey.swift
//  Akasha
//

/// A lattice of starts that nodes are aligned to, of one step: the node its starts are counted from, and their phase
/// after it.
struct LatticeKey: Hashable {
    // MARK: - Property
    let origin: Int
    let phase: BigInteger
    
    // MARK: - Initializer
    init(origin: Int, phase: BigInteger) {
        self.origin = origin
        self.phase = phase
    }
    
    // MARK: - Public
    // MARK: - Private
}
