//
//  StayTable.swift
//  Akasha
//

/// The stays of the world's entities, read once from every event, which `located` and the `travel` check read. A
/// mover's lasting stay that more than one bound may begin or end, another `location` effect of its stage, the stage or
/// one of the place it is at, does so at a node of its own in each branch, with a truth node where it may have no end,
/// placed by the constraints `WhereaboutsReader.bounds(at:)` gives; the lasting stays of a place that never moves are
/// read as they are needed and make no node.
struct StayTable {
    // MARK: - Property
    /// The entities with a stay, in ascending code point order.
    let entities: [String]
    /// By entity, in ascending code point order of their events' ids.
    private let stays: [String: [Stay]]
    /// By branch and stage, the lasting stays of each mover: those `within` gives first, then each `location` effect's
    /// in the order of `stays`, one for each stage of its place.
    private let lasting: [String?: [StageKey: [Whereabout]]]
    /// By event, the movers it moves, and those whose stay by `within` it may begin or end.
    private let bounded: [String: Set<String>]
    /// The places a stay may put a place in that is there not by the existing of the two alone.
    private let entered: Set<String>
    private let containment: PlaceContainment
    
    /// Every stay of every entity.
    var all: [Stay] {
        entities.flatMap { stays[$0] ?? [] }
    }
    
    // MARK: - Initializer
    init(canon: Canon, table: PointTable, map: StageMap, containment: PlaceContainment) {
        var stays: [String: [Stay]] = [:]
        for record in canon.records {
            guard let event = record.event else { continue }
            
            let id = record.id
            for (index, participant) in (event.participants ?? []).enumerated() {
                guard let place = participant.place ?? event.place else { continue }
                
                let reference = EventReference(participant, at: index, in: id, table: table)
                stays[participant.entity, default: []].append(Stay(
                    reference: reference,
                    place: place,
                    from: reference.from,
                    to: reference.to,
                    means: nil,
                    isLocation: false,
                    isExplained: false
                ))
            }
            for (index, effect) in (event.effects ?? []).enumerated() {
                guard case let .location(entity, stage, place, way, means) = effect else { continue }
                
                let reference = EventReference(entity: entity, stage: stage, effect: index, in: id, table: table)
                stays[entity, default: []].append(Stay(
                    reference: reference,
                    place: place,
                    from: reference.to,
                    to: reference.to,
                    means: means,
                    isLocation: true,
                    isExplained: way != nil
                ))
            }
        }
        
        var bounded: [String: Set<String>] = [:]
        for stay in stays.values.joined() where stay.isLocation && containment.movers.contains(stay.entity) {
            bounded[stay.event, default: []].insert(stay.entity)
        }
        var changing: [String: Set<String>] = [:]
        for record in canon.records {
            for case let .exists(entity, _) in record.event?.effects ?? [] {
                changing[entity, default: []].insert(record.id)
            }
        }
        for mover in containment.movers {
            guard let within = containment.parent(of: mover), let events = changing[within] else { continue }
            
            for event in events.union(changing[mover] ?? []) {
                bounded[event, default: []].insert(mover)
            }
        }
        let staying = containment.movers.subtracting(containment.loose).subtracting(containment.mortal)
        let entered = Set(staying.flatMap { mover in
            (stays[mover] ?? []).map(\.place) + [containment.parent(of: mover)].compactMap { $0 }
        })
        var lasting: [String?: [StageKey: [Whereabout]]] = [:]
        let movers = containment.movers.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        for branch in map.branches {
            let reading = map.reading(in: branch)
            for mover in movers {
                for key in reading.stages(meant: mover, stage: nil, at: nil) {
                    let moves = (stays[mover] ?? []).filter { stay in
                        stay.isLocation
                            && reading.branches(of: stay.event).contains(branch)
                            && reading.stages(meant: stay.reference).contains(key)
                    }
                    let frame = reading.frame(of: key, in: branch)
                    let within = containment.parent(of: mover) ?? mover
                    lasting[branch, default: [:]][key] = Self.lasting(
                        key,
                        at: within,
                        given: nil,
                        from: frame?.start,
                        to: frame?.stop,
                        moves,
                        reading,
                        table
                    ) + moves.flatMap { move in
                        Self.lasting(
                            key,
                            at: move.place,
                            given: move,
                            from: move.from,
                            to: frame?.stop,
                            moves,
                            reading,
                            table
                        )
                    }
                }
            }
        }
        
        self.entities = stays.keys.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        self.stays = stays
        self.lasting = lasting
        self.bounded = bounded
        self.entered = entered
        self.containment = containment
    }
    
    // MARK: - Public
    /// The stays of the entity whose event holds in the map's branch and whose entry or effect may mean the stage.
    func stays(of key: StageKey, in map: StageMap) -> [Stay] {
        (stays[key.entity] ?? []).filter { stay in
            map.branches(of: stay.event).contains(map.branch)
                && map.stages(meant: stay.reference).contains(key)
        }
    }
    
    /// The stays `located` and the `travel` check read of the stage in the map's branch: those events give, in the
    /// order of `stays(of:in:)`, but for a place's `location` effects, then its lasting stays. A place with no stay of
    /// its own, `within` one that always exists, has one lasting stay in each stage, from `within`.
    func whereabouts(of key: StageKey, in map: StageMap) -> [Whereabout] {
        let isMover = containment.movers.contains(key.entity)
        let given = stays(of: key, in: map).filter { !(isMover && $0.isLocation) }.map(Whereabout.init)
        if isMover {
            return given + (lasting[map.branch]?[key] ?? [])
        }
        guard containment.run(of: key.entity) != nil else { return given }
        
        let frame = map.frame(of: key, in: map.branch)
        
        return given + [Whereabout(
            lasting: key,
            at: containment.parent(of: key.entity) ?? key.entity,
            given: nil,
            start: frame?.start,
            from: frame?.start,
            to: frame?.stop,
            isCut: nil
        )]
    }
    
    /// Each pair of the stays `whereabouts(of:in:)` gives that `isPaired` takes, with the stage's other stays.
    func pairs(of key: StageKey, in map: StageMap, where isPaired: (Whereabout) -> Bool = { _ in true }) -> [StayPair] {
        let stays = whereabouts(of: key, in: map)
        let paired = stays.indices.filter { isPaired(stays[$0]) }
        
        return paired.enumerated().flatMap { position, first in
            paired[(position + 1)...].map { second in
                let others = stays.indices.filter { $0 != first && $0 != second }.map { stays[$0] }
                
                return StayPair(first: stays[first], second: stays[second], others: others)
            }
        }
    }
    
    /// The movers with a lasting stay the event may begin or end.
    func movers(boundedBy event: String) -> Set<String> {
        bounded[event] ?? []
    }
    
    /// Whether a place may be in `place` by a stay, which the records that end `place` may not be read beside.
    func isEntered(_ place: String) -> Bool {
        entered.contains(place)
    }
    
    // MARK: - Private
    /// The lasting stays of the stage `key`, from `start` until its end at `stop`, at `place` that `stay` gives, or
    /// `within` without one: one over each stage of the place, or one alone where a stage of it holds every instant, as
    /// one of a place at itself does. Where more than one bound may begin or end one, or another of `moves` may end it,
    /// it does so at a node of its own, with a truth node where none of its bounds surely ends it.
    private static func lasting(
        _ key: StageKey,
        at place: String,
        given stay: Stay?,
        from start: Int?,
        to stop: Int?,
        _ moves: [Stay],
        _ map: StageMap,
        _ table: PointTable
    ) -> [Whereabout] {
        let stages = map.stages(meant: place, stage: nil, at: nil).compactMap { map.frame(of: $0, in: map.branch) }
        let isAlways = place == key.entity || stages.contains { $0.start == nil && $0.stop == nil }
        let isMoved = moves.contains { $0.event != stay?.event }
        // The event that puts it there lies in the place's one stage, so the stay begins in it.
        let isBegunInside = stay != nil && stages.count == 1
        let containers = isAlways ? [StageFrame?.none] : stages.map { $0 }
        
        return containers.map { container in
            let begins = isBegunInside ? nil : container?.start
            let isBegunTwice = start != nil && begins != nil
            let from = isBegunTwice ? table.makeNode() : start ?? begins
            let stops = [stop, container?.stop].compactMap { $0 }
            let isEndedTwice = isMoved || stops.count > 1
            let to = isEndedTwice ? table.makeNode() : stops.first
            let mayLast = isEndedTwice && stops.allSatisfy { !map.lying($0).isAlways }
            
            return Whereabout(
                lasting: key,
                at: place,
                given: stay,
                start: start,
                over: container,
                from: from,
                to: to,
                isCut: mayLast ? table.makeNode() : nil,
                mayBeEmpty: container != nil && !isBegunInside && (start != nil || stop != nil || isMoved)
            )
        }
    }
}
