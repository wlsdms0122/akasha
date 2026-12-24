//
//  FitAnswer.swift
//  Akasha
//

/// The instants after instant 0 of the reference calendar where a point can lie, and those not decided. The two are
/// disjoint, and every instant where the point can lie lies in one of them.
struct FitAnswer: Equatable {
    // MARK: - Property
    /// Each instant of these is one where the point can lie.
    let stretches: CellSet
    let undecided: CellSet
    
    /// The instants not shown to be ones where the point cannot lie.
    var possible: CellSet {
        stretches.union(undecided)
    }
    
    // MARK: - Initializer
    init(stretches: CellSet, undecided: CellSet = .empty) {
        self.stretches = stretches
        self.undecided = undecided
    }
    
    // MARK: - Public
    /// Where the point can lie under what each of the two answers is held to.
    func intersected(with other: FitAnswer) -> FitAnswer {
        let stretches = stretches.intersection(other.stretches)
        
        return FitAnswer(
            stretches: stretches,
            undecided: possible.intersection(other.possible).subtracting(stretches)
        )
    }
    
    // MARK: - Private
}
