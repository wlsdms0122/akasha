//
//  StageStop.swift
//  Akasha
//

/// A stop of a stage as one branch reads it, by the event that holds it and the index of its effect there, as one event
/// may stop several stages of one entity, and in each branch it holds in another. Stops are ordered by event, then by
/// index and then by branch.
struct StageStop: Hashable, Comparable {
    // MARK: - Property
    let event: String
    let effect: Int
    let branch: String?
    
    // MARK: - Initializer
    init(event: String, effect: Int, branch: String?) {
        self.event = event
        self.effect = effect
        self.branch = branch
    }
    
    // MARK: - Lifecycle
    static func < (first: StageStop, second: StageStop) -> Bool {
        (first.event, first.effect, first.branch ?? "") < (second.event, second.effect, second.branch ?? "")
    }
    
    // MARK: - Public
    // MARK: - Private
}
