//
//  RangeChange.swift
//  Akasha
//

/// How a point's range differs between the world before a batch and the world after (AKASHA-1, Acceptance).
enum RangeChange: String, Equatable, Sendable {
    // MARK: - Property
    /// The new range lies inside the old.
    case narrowed
    /// The old range lies inside the new.
    case widened
    /// Neither, or the old range cannot be read on the calendar after.
    case shifted
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
