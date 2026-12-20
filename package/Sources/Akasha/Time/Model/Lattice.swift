//
//  Lattice.swift
//  Akasha
//

/// Instants `phase` plus a multiple of `step`: the starts of a unit whose granules all have one length, so two of them
/// lie a multiple of `step` apart.
struct Lattice: Equatable {
    // MARK: - Property
    let step: BigInteger
    let phase: BigInteger
    
    // MARK: - Initializer
    init(step: BigInteger, phase: BigInteger) {
        self.step = step
        self.phase = phase - phase.flooredDivision(by: step) * step
    }
    
    // MARK: - Public
    /// The greatest of its instants not past `bound`.
    func rounded(_ bound: Bound) -> Bound {
        var value = (bound.value - phase).flooredDivision(by: step) * step + phase
        if bound.isStrict, value == bound.value {
            value -= step
        }
        
        return Bound(value)
    }
    
    // MARK: - Private
}
