//
//  WindowContainmentReader.swift
//  Akasha
//

/// The places that contain a place over a window of instants, in the branch of a map. The climb up `within` decides
/// alone until it meets a mover. Past one it reads the mover's stays. A free mover is read only where one of its
/// lasting stays holds over the whole window in every history: elsewhere it may be between its lasting stays, anywhere.
/// Any other is where a stay puts it, and in no place while it does not exist.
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
    /// is not read. With `leaver` it reads the links alone, as `ContainmentReader.linking(without:)`: a place is where
    /// its stays put it, in none where its position alone would, and `leaver` and what is in it are in none.
    func containers(
        of place: String,
        from froms: [Int?],
        to tos: [Int?],
        without leaver: String? = nil
    ) -> (sure: Set<String>, maybe: Set<String>)? {
        containers(of: place, from: froms, to: tos, without: leaver, climbed: [])
    }
    
    /// The places other than `place` that contain it at every instant of every history, and those that may at some
    /// instant of some history (`PlaceContainment.possibleContainers(of:)`).
    func containers(of place: String) -> (sure: Set<String>, maybe: Set<String>) {
        let sure = fixedContainers(of: place)
        
        return (sure: sure, maybe: sure.union(containment.possibleContainers(of: place)))
    }
    
    // MARK: - Private
    /// The places other than `place` up its `within` chain to the first mover on it, that mover included: none of them
    /// is moved off the chain.
    private func fixedContainers(of place: String) -> Set<String> {
        guard case let .mover(mover) = containment.climb(from: place, to: nil) else {
            return Set(containment.containers(of: place))
        }
        guard mover != place else { return [] }
        
        return Set(containment.containers(of: place).prefix { $0 != mover }).union([mover])
    }
    
    private func containers(
        of place: String,
        from froms: [Int?],
        to tos: [Int?],
        without leaver: String?,
        climbed: Set<String>
    ) -> (sure: Set<String>, maybe: Set<String>)? {
        guard !climbed.contains(place) else { return nil }
        
        var sure = fixedContainers(of: place)
        guard case let .mover(mover) = containment.climb(from: place, to: nil) else { return (sure: sure, maybe: sure) }
        
        guard mover != leaver else { return (sure: sure, maybe: sure) }
        
        var maybe = sure
        let stages = map.stages(meant: mover, stage: nil, at: nil).map { key in
            history.stays.whereabouts(of: key, in: map).filter { meets($0, from: froms, to: tos) }
        }.filter { !$0.isEmpty }
        // Two stages that may both be there leave open which is meant.
        let stays = stages.flatMap { $0 }
        let held = stages.count == 1 ? stays.filter { $0.isLasting && covers($0, from: froms, to: tos) } : []
        guard !held.isEmpty || leaver != nil || !containment.free.contains(mover) else { return nil }
        
        for stay in stays where stay.place != mover {
            let climbing = climbed.union([place, mover])
            let above = containers(of: stay.place, from: froms, to: tos, without: leaver, climbed: climbing)
            guard let above else { return nil }
            
            maybe.insert(stay.place)
            maybe.formUnion(above.maybe)
            if held.contains(where: { $0.place == stay.place }) {
                sure.insert(stay.place)
                sure.formUnion(above.sure)
            }
        }
        
        return (sure: sure, maybe: maybe)
    }
    
    /// Whether the stay holds over the whole window in every history; it holds both its ends.
    private func covers(_ stay: Whereabout, from froms: [Int?], to tos: [Int?]) -> Bool {
        let isStarted = stay.from.map { start in
            froms.allSatisfy { $0.map { history.mustPrecede(start, $0) } ?? false }
        }
        let isUnended = stay.to.map { end in
            tos.allSatisfy { $0.map { history.mustPrecede($0, end) } ?? false }
        }
        
        return (isStarted ?? true) && (isUnended ?? true)
    }
    
    /// Whether the stay shares an instant with the window in some history.
    private func meets(_ stay: Whereabout, from froms: [Int?], to tos: [Int?]) -> Bool {
        let isBefore = stay.to.map { end in froms.allSatisfy { $0.map { isEarlier(end, than: $0) } ?? false } }
        let isAfter = stay.from.map { start in tos.allSatisfy { $0.map { isEarlier($0, than: start) } ?? false } }
        
        return !(isBefore ?? false) && !(isAfter ?? false)
    }
    
    /// Whether the node `node` lies before `other` in every history.
    private func isEarlier(_ node: Int, than other: Int) -> Bool {
        history.distance(fromNode: node, toNode: other)?.least.map { $0.value > 0 || $0.value == 0 && $0.isStrict }
            ?? false
    }
}
