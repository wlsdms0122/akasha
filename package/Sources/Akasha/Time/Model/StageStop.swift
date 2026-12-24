//
//  StageStop.swift
//  Akasha
//

/// A stop of a stage, by the event that holds it and the index of its effect there, as one event may stop several
/// stages of one entity. Stops are ordered by event and then by index.
struct StageStop: Hashable, Comparable {
    // MARK: - Property
    let event: String
    let effect: Int
    
    // MARK: - Initializer
    init(event: String, effect: Int) {
        self.event = event
        self.effect = effect
    }
    
    // MARK: - Lifecycle
    static func < (first: StageStop, second: StageStop) -> Bool {
        first.event == second.event ? first.effect < second.effect : first.event < second.event
    }
    
    // MARK: - Public
    // MARK: - Private
}
