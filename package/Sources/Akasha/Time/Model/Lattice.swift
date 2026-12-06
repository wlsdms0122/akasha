//
//  Lattice.swift
//  Akasha
//

/// Instants `phase` plus a multiple of `step`: the starts of a unit whose granules all have one length, so two of them
/// lie a multiple of `step` apart.
struct Lattice: Equatable {
    // MARK: - Property
    let step: Int
    let phase: Int
    
    // MARK: - Initializer
    init(step: Int, phase: Int) {
        self.step = step
        self.phase = phase - phase.flooredDivision(by: step) * step
    }
    
    // MARK: - Public
    /// The greatest of its instants not past `bound`.
    func rounded(_ bound: Bound) throws(TimeOverflow) -> Bound {
        let steps = try bound.value.subtracting(phase).flooredDivision(by: step)
        var value = try steps.multiplied(by: step).adding(phase)
        if bound.isStrict, value == bound.value {
            value = try value.subtracting(step)
        }
        
        return Bound(value)
    }
    
    // MARK: - Private
}
