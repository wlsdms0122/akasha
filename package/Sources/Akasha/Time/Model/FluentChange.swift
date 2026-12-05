//
//  FluentChange.swift
//  Akasha
//

/// A start or a stop of a fluent (AKASHA-5, Fluents), at one of `readings`, each the end of its event read in a stage
/// its effect's reference may mean; `nil` where it comes before every point, as an entity's `attributes` and
/// `relations` do.
struct FluentChange {
    // MARK: - Property
    let isStart: Bool
    let readings: [PersonalPoint?]
    
    // MARK: - Initializer
    init(isStart: Bool, readings: [PersonalPoint?]) {
        self.isStart = isStart
        self.readings = readings
    }
    
    // MARK: - Public
    // MARK: - Private
}
