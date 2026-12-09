//
//  WindowContainmentReader.swift
//  Akasha
//

/// The places that contain a place over a window of instants, in the branch of a map. The climb up `within` decides
/// alone until it meets a mover. Past one it reads the mover's stays, and only where one of its lasting stays holds
/// over the whole window in every history: elsewhere the mover may be between its lasting stays, anywhere.
struct WindowContainmentReader {
    // MARK: - Property
    private let history: History
    private let map: StageMap
    private let containment: PlaceContainment
    
    // MARK: - Initializer
    init(history: History, map: StageMap) {
        self.history = history
        self.map = map
        self.containment = history.travel.containment
    }
    
    // MARK: - Public
    /// The places other than `place` that contain it from the earliest of `froms` to the latest of `tos`, `nil` among
    /// them for no bound: `sure`, those that do in every history, and `maybe`, those that do in some; `nil` where it
    /// is not read.
    func containers(
        of place: String,
        from froms: [Int?],
        to tos: [Int?]
    ) -> (sure: Set<String>, maybe: Set<String>)? {
        containers(of: place, from: froms, to: tos, climbed: [])
    }
    
    // MARK: - Private
    private func containers(
        of place: String,
        from froms: [Int?],
        to tos: [Int?],
        climbed: Set<String>
    ) -> (sure: Set<String>, maybe: Set<String>)? {
        guard !climbed.contains(place) else { return nil }
        guard case let .mover(mover) = containment.climb(from: place, to: nil) else {
            let all = Set(containment.containers(of: place))
            
            return (sure: all, maybe: all)
        }
        
        var sure = Set<String>()
        if mover != place {
            sure.formUnion(containment.containers(of: place).prefix { $0 != mover })
            sure.insert(mover)
        }
        var maybe = sure
        let keys = map.stages(meant: mover, stage: nil, at: nil)
        guard keys.count == 1 else { return nil }
        
        let stays = history.stays.whereabouts(of: keys[0], in: map)
        guard let held = stays.firstIndex(where: { $0.isLasting && covers($0, from: froms, to: tos) }) else {
            return nil
        }
        
        for (index, stay) in stays.enumerated() where stay.place != mover && meets(stay, from: froms, to: tos) {
            let climbing = climbed.union([place, mover])
            guard let above = containers(of: stay.place, from: froms, to: tos, climbed: climbing) else { return nil }
            
            maybe.insert(stay.place)
            maybe.formUnion(above.maybe)
            if index == held {
                sure.insert(stay.place)
                sure.formUnion(above.sure)
            }
        }
        
        return (sure: sure, maybe: maybe)
    }
    
    /// Whether the stay holds over the whole window in every history.
    private func covers(_ stay: Whereabout, from froms: [Int?], to tos: [Int?]) -> Bool {
        let isStarted = stay.from.map { start in froms.allSatisfy { $0.map { isNoLater(start, than: $0) } ?? false } }
        let isUnended = stay.to.map { end in tos.allSatisfy { $0.map { isEarlier($0, than: end) } ?? false } }
        
        return (isStarted ?? true) && (isUnended ?? true)
    }
    
    /// Whether the stay shares an instant with the window in some history.
    private func meets(_ stay: Whereabout, from froms: [Int?], to tos: [Int?]) -> Bool {
        let isBefore = stay.to.map { end in froms.allSatisfy { $0.map { isEarlier(end, than: $0) } ?? false } }
        let isAfter = stay.from.map { start in tos.allSatisfy { $0.map { isEarlier($0, than: start) } ?? false } }
        
        return !(isBefore ?? false) && !(isAfter ?? false)
    }
    
    /// Whether the node `node` lies no later than `other` in every history.
    private func isNoLater(_ node: Int, than other: Int) -> Bool {
        history.distance(fromNode: node, toNode: other)?.least.map { $0.value >= 0 } ?? false
    }
    
    /// Whether the node `node` lies before `other` in every history.
    private func isEarlier(_ node: Int, than other: Int) -> Bool {
        history.distance(fromNode: node, toNode: other)?.least.map { $0.value > 0 || $0.value == 0 && $0.isStrict }
            ?? false
    }
}
