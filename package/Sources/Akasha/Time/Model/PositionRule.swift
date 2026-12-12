//
//  PositionRule.swift
//  Akasha
//

/// That `located` of a stage at `place` fails at each instant of `window` (`PositionBook.binding(_:in:by:meeting:)`):
/// at each position of the stage, the window misses its instant, `missed` holds, or the position fails there. Through
/// a mover, `chain` is the stays that lead from the stage read to the mover, which miss the instant too; where
/// `whileAbsent`, a stage of `place` holding the instant frees the position as well.
struct PositionRule {
    // MARK: - Property
    let place: String
    let window: StageWindow
    /// Where the rule binds no position.
    let missed: TimeConstraint
    /// The stays from the stage read to the mover whose positions the rule binds; empty for the stage's own.
    let chain: [Whereabout]
    /// Whether the rule binds a position only where its stage holds the instant and no stage of `place` does: an
    /// event's span asks of each place that contains the place it names only that it exists.
    let whileAbsent: Bool
    
    // MARK: - Initializer
    init(place: String, window: StageWindow, missed: TimeConstraint, chain: [Whereabout], whileAbsent: Bool) {
        self.place = place
        self.window = window
        self.missed = missed
        self.chain = chain
        self.whileAbsent = whileAbsent
    }
    
    // MARK: - Public
    // MARK: - Private
}
