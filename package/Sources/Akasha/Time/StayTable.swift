//
//  StayTable.swift
//  Akasha
//

/// The stays of the world's entities, read once from every event, which `located` and the `travel` check read. A
/// mover's lasting stay that another `location` effect of its stage may end ends at a node of its own in each branch,
/// with a truth node where the stage has no end, placed by the constraints `WhereaboutsReader.cuts(at:)` gives; the
/// lasting stays of a place with no stay of its own are read as they are needed and make no node.
struct StayTable {
    // MARK: - Property
    /// The entities with a stay, in ascending code point order.
    let entities: [String]
    /// By entity, in ascending code point order of their events' ids.
    private let stays: [String: [Stay]]
    /// By branch and stage, the lasting stays of each mover: the one `within` gives first, then each `location`
    /// effect's in the order of `stays`.
    private let lasting: [String?: [StageKey: [Whereabout]]]
    /// By event, the movers a `location` effect of it moves.
    private let moved: [String: Set<String>]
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
        
        var moved: [String: Set<String>] = [:]
        for stay in stays.values.joined() where stay.isLocation && containment.movers.contains(stay.entity) {
            moved[stay.event, default: []].insert(stay.entity)
        }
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
                    var held = [Self.lasting(key, at: within, given: nil, from: frame?.start, moves, frame, table)]
                    for move in moves {
                        let place = move.place
                        held.append(Self.lasting(key, at: place, given: move, from: move.from, moves, frame, table))
                    }
                    lasting[branch, default: [:]][key] = held
                }
            }
        }
        
        self.entities = stays.keys.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        self.stays = stays
        self.lasting = lasting
        self.moved = moved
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
    /// its own has one lasting stay in each stage, from `within`.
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
    
    /// The movers a `location` effect of the event moves.
    func moved(by event: String) -> Set<String> {
        moved[event] ?? []
    }
    
    // MARK: - Private
    /// The lasting stay of the stage at `place` that `stay` gives, or `within` without one: where another of `moves`
    /// may end it, it ends at a node of its own, with a truth node where the stage has no end; otherwise at the end of
    /// the stage.
    private static func lasting(
        _ key: StageKey,
        at place: String,
        given stay: Stay?,
        from: Int?,
        _ moves: [Stay],
        _ frame: StageFrame?,
        _ table: PointTable
    ) -> Whereabout {
        guard moves.contains(where: { $0.event != stay?.event }) else {
            return Whereabout(lasting: key, at: place, given: stay, from: from, to: frame?.stop, isCut: nil)
        }
        
        let to = table.makeNode()
        let isCut = frame?.stop == nil ? table.makeNode() : nil
        
        return Whereabout(lasting: key, at: place, given: stay, from: from, to: to, isCut: isCut)
    }
}
