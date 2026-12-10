//
//  PlaceSpan.swift
//  Akasha
//

/// A place an event names as a reference, and the instants at which each place that contains it exists: those of
/// the event, or of a participant entry's presence.
struct PlaceSpan {
    // MARK: - Property
    let place: String
    let interval: StayInterval
    
    // MARK: - Initializer
    init(place: String, from: Int, to: Int) {
        self.place = place
        self.interval = StayInterval(from: from, ending: StayEnding(node: to, atoms: []))
    }
    
    // MARK: - Public
    // MARK: - Private
}
