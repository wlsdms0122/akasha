//
//  EventPick.swift
//  Akasha
//

/// What decides, in a history, whether an event selector picks an event its records leave it free to pick
/// (`EventPicker`): its start lying in `during`, where given, and, where `place` is given and no place reference of the
/// event surely lies in it, one of `movers`, the references past a mover, lying in it.
struct EventPick {
    // MARK: - Property
    let event: String
    let during: Time?
    let place: String?
    let movers: [PlaceReference]
    
    /// The proposition that the event's start lies in `during`, where given.
    var required: [Proposition] {
        guard let during else { return [] }
        
        return [.when(point: Anchor(event: event, point: .start), time: during)]
    }
    
    /// The proposition of each of `movers` that it lies in `place` at an instant it holds.
    var located: [Proposition] {
        guard let place else { return [] }
        
        return movers.map { .located(entity: $0.place, stage: nil, place: place, at: $0.span) }
    }
    
    // MARK: - Initializer
    init(event: String, during: Time?, place: String?, movers: [PlaceReference]) {
        self.event = event
        self.during = during
        self.place = place
        self.movers = movers
    }
    
    // MARK: - Public
    // MARK: - Private
}
