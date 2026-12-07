//
//  EventPicker.swift
//  Akasha
//

/// Reads which events an event selector may pick from the records alone: `entity` is decided there, and `place` where a
/// place reference's `within` chain reaches the place before any mover, or every chain misses it. What is left is
/// decided in each history (`EventPick`).
struct EventPicker {
    // MARK: - Property
    let selector: EventSelector
    
    private let containment: PlaceContainment
    
    // MARK: - Initializer
    init(selector: EventSelector, containment: PlaceContainment) {
        self.selector = selector
        self.containment = containment
    }
    
    // MARK: - Public
    /// What decides the pick of the event, the event being `id`, in a history; `nil` where it is picked in none.
    func pick(_ event: Event, id: String) -> EventPick? {
        if let entity = selector.entity, !event.names(entity) {
            return nil
        }
        
        var movers: [PlaceReference] = []
        if let place = selector.place {
            for reference in event.placeReferences(id: id) {
                switch containment.climb(from: reference.place, to: place) {
                case .reached:
                    return EventPick(event: id, during: selector.during, place: nil, movers: [])
                    
                case .missed:
                    continue
                    
                case .mover:
                    movers.append(reference)
                }
            }
            guard !movers.isEmpty else { return nil }
        }
        
        let place = movers.isEmpty ? nil : selector.place
        return EventPick(event: id, during: selector.during, place: place, movers: movers)
    }
    
    // MARK: - Private
}
