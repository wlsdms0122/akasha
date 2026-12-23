//
//  PositionRule.swift
//  Akasha
//

/// That a proposition over a window fails at each instant a position of a stage is read
/// (`PositionBook.binding(_:in:by:)`).
struct PositionRule {
    // MARK: - Property
    /// Where the rule binds nothing at the instant of a node, the point of the anchor where it is one, or the
    /// proposition fails there with the stage at the position, with the definitions of the nodes that reads.
    let meeting: (_ node: Int, _ anchor: TimePoint?, _ position: Int) -> DefinitionalForm
    
    // MARK: - Initializer
    init(meeting: @escaping (_ node: Int, _ anchor: TimePoint?, _ position: Int) -> DefinitionalForm) {
        self.meeting = meeting
    }
    
    // MARK: - Public
    // MARK: - Private
}
