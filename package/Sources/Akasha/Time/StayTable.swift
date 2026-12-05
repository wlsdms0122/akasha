//
//  StayTable.swift
//  Akasha
//

/// The stays of the world's entities (AKASHA-4, Whereabouts in one history), read once from every event: one for each
/// participant entry with a place, the entry's own or else the event's, over the entry's presence, and one for each
/// `location` effect, at the event's end. `located` and the `travel` check read them.
///
/// A place stays where it was put until it is moved: each stage of a place has a lasting stay at its `within`, or at
/// itself where it has none, as it lies in no other place, from the stage's start, and each `location` effect for it
/// gives one from its event's end (`Whereabout`). Each lasts until the earliest start, at or after its own start, of
/// another event with a `location` effect for the stage, or else the stage's end. For a mover with such another event,
/// that end is a node of its own in each branch, and a truth node where the stage has no end, which the constraints
/// `WhereaboutsReader.cuts(at:)` gives place; the lasting stays of a place with no stay of its own are read as they are
/// needed and make no node.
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
    
    /// The nodes the lasting stays end at and the truth nodes of whether they do.
    var lastingNodes: [Int] {
        lasting.values.flatMap { $0.values.flatMap { $0.flatMap { [$0.to, $0.isCut].compactMap { $0 } } } }
    }
    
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
            let start = table.node(.event(id, .start))
            let end = table.node(.event(id, .end))
            for (index, participant) in (event.participants ?? []).enumerated() {
                guard let place = participant.place ?? event.place else { continue }
                
                stays[participant.entity, default: []].append(Stay(
                    entity: participant.entity,
                    stage: participant.stage,
                    event: id,
                    place: place,
                    from: participant.from == nil ? start : table.node(.entry(id, index: index, .start)),
                    to: participant.to == nil ? end : table.node(.entry(id, index: index, .end)),
                    means: nil,
                    isLocation: false,
                    isExplained: false
                ))
            }
            for effect in event.effects ?? [] {
                guard case let .location(entity, stage, place, way, means) = effect else { continue }
                
                stays[entity, default: []].append(Stay(
                    entity: entity,
                    stage: stage,
                    event: id,
                    place: place,
                    from: end,
                    to: end,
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
                            && reading.stages(meant: mover, stage: stay.stage, at: stay.event).contains(key)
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
                && map.stages(meant: stay.entity, stage: stay.stage, at: stay.event).contains(key)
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
