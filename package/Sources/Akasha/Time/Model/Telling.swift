//
//  Telling.swift
//  Akasha
//

/// A `learns` effect with `from`, by the event that holds it and its index there: `learner` is told what is known by
/// `teller`, who tells it at the event's start.
struct Telling {
    // MARK: - Property
    let event: String
    let effect: Int
    let learner: String
    let teller: String
    let knowledge: Knowledge
    
    // MARK: - Initializer
    init(event: String, effect: Int, learner: String, teller: String, knowledge: Knowledge) {
        self.event = event
        self.effect = effect
        self.learner = learner
        self.teller = teller
        self.knowledge = knowledge
    }
    
    // MARK: - Public
    // MARK: - Private
}
