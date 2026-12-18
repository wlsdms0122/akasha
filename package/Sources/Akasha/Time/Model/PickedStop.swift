//
//  PickedStop.swift
//  Akasha
//

/// The stop node of a stage's reading that a stop belongs to only where the history picks the stage for it: where
/// `picked` holds, the node lies at that stop; where `unpicked` holds, no stop belongs to the stage, which reaches on
/// without end, and the node stands past every instant.
struct PickedStop {
    // MARK: - Property
    let picked: TimeFormula
    let unpicked: TimeFormula
    
    // MARK: - Initializer
    init(picked: TimeFormula, unpicked: TimeFormula) {
        self.picked = picked
        self.unpicked = unpicked
    }
    
    // MARK: - Public
    // MARK: - Private
}
