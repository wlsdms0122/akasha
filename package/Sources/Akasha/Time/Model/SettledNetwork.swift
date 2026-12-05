//
//  SettledNetwork.swift
//  Akasha
//

// A network settled under a set of atoms: the bounds its differences and tightenings leave, and the atoms other than
// differences, which each round of tightening reads again, so that more atoms can be settled onto it.
struct SettledNetwork {
    // MARK: - Property
    var matrix: DistanceMatrix
    // The alignments, steps and links settled so far.
    var rounded: [TimeAtom]
    // The nodes aligned to each lattice of starts, by `[origin, step, phase]`.
    var lattices: [[Int]: [Int]]
    
    // MARK: - Initializer
    // The network under no atom.
    init(count: Int) {
        self.matrix = DistanceMatrix(count: count)
        self.rounded = []
        self.lattices = [:]
    }
    
    // MARK: - Public
    // MARK: - Private
}
