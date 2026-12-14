//
//  PositionRule.swift
//  Akasha
//

/// That `located` of a stage at `place` fails at each instant of `window` (`PositionBook.binding(_:in:by:meeting:)`):
/// at each position of the stage, the window misses its instant, `missed` holds, or the position fails there. Through
/// a mover, `chain` is the stays that lead from the stage read to the mover, which miss the instant too.
struct PositionRule {
    // MARK: - Property
    let place: String
    let window: StageWindow
    /// Where the rule binds no position.
    let missed: TimeConstraint
    /// The stays from the stage read to the mover whose positions the rule binds; empty for the stage's own.
    let chain: [Whereabout]
    
    // MARK: - Initializer
    init(place: String, window: StageWindow, missed: TimeConstraint, chain: [Whereabout]) {
        self.place = place
        self.window = window
        self.missed = missed
        self.chain = chain
    }
    
    // MARK: - Public
    // MARK: - Private
}
