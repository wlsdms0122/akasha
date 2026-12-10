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
    /// The same instants, as a window in world time.
    let window: StageWindow
    
    // MARK: - Initializer
    init(place: String, from: Int, to: Int) {
        self.place = place
        self.interval = StayInterval(from: from, ending: StayEnding(node: to, atoms: []))
        self.window = StageWindow(
            definitions: [],
            lowers: [(node: from, isInclusive: true)],
            uppers: [(node: to, isInclusive: true)]
        )
    }
    
    // MARK: - Public
    // MARK: - Private
}
