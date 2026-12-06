//
//  LastChange.swift
//  Akasha
//

/// A change of a fluent, or none, and the cases in which it is the fluent's last change at or before the instant a
/// proposition reads it at (AKASHA-1, Refusals): one set of constraints for each choice of stages, all of which hold
/// in such a placement.
struct LastChange {
    // MARK: - Property
    /// `nil` where no change lies at or before the instant, so the fluent's value before its first change holds.
    let change: RecordValue?
    let cases: [[TimeConstraint]]
    
    // MARK: - Initializer
    init(change: RecordValue?, cases: [[TimeConstraint]]) {
        self.change = change
        self.cases = cases
    }
    
    // MARK: - Public
    // MARK: - Private
}
