//
//  PickReader.swift
//  Akasha
//

/// Reads whether an event selector picks events across the histories of a branch. Past a mover, `place` holds where
/// the reference's `located` there holds at some instant of its span, read with `during` as one proposition.
struct PickReader {
    // MARK: - Property
    private let world: WorldHistory
    private let picker: EventPicker
    
    // MARK: - Initializer
    init(selector: EventSelector, world: WorldHistory, containment: PlaceContainment) {
        self.world = world
        self.picker = EventPicker(selector: selector, containment: containment)
    }
    
    // MARK: - Public
    /// The truth across the histories of `branch` that the selector picks one of `events`, among those that hold
    /// there: `true` where one is picked in every history, and `false` where none is picked in any.
    func truth(of events: [String], in branch: String?) -> Truth {
        let picks = events.compactMap { id -> EventPick? in
            guard let event = world.canon.record(id)?.event, event.holds(in: branch) else { return nil }
            
            return picker.pick(event, id: id)
        }
        let truths = picks.map { truth(of: $0, in: branch) }
        guard !truths.contains(.true) else { return .true }
        
        let free = zip(picks, truths).filter { $0.1 != .false }
        guard free.count > 1 else { return free.first?.1 ?? .false }
        
        let alternatives = free.map { pick, _ in (alternatives: pick.located, required: pick.required) }
        
        return world.supervaluation.truth(ofAnyOf: alternatives, in: branch)
    }
    
    // MARK: - Private
    private func truth(of pick: EventPick, in branch: String?) -> Truth {
        guard pick.movers.isEmpty else {
            return world.supervaluation.truth(ofAny: pick.located, with: pick.required, in: branch)
        }
        
        return pick.required.first.map { world.supervaluation.truth(of: $0, in: branch) } ?? .true
    }
}
