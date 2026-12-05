//
//  KnowerReader.swift
//  Akasha
//

/// Reads who knows an event or a proposition in a branch (AKASHA-6, Questions: `who`; AKASHA-9, Knowing across
/// branches). A way or a stop given in another branch counts where its readings of each stage it may mean lie on the
/// line of a stage of the entity in the branch; where that line is not known, it does not count.
struct KnowerReader {
    // MARK: - Property
    private let world: WorldHistory
    private let wayReader = KnowingWayReader()
    
    // MARK: - Initializer
    init(world: WorldHistory) {
        self.world = world
    }
    
    // MARK: - Public
    /// Each knower `{"entity", "ways", "stops"}`, ordered by entity, its ways as `KnowerWay` orders them.
    func knowers(of knowledge: Knowledge, in branch: String?) -> [JSONValue] {
        let history = world.history.reading(in: branch)
        var known: [(knowledge: Knowledge, of: String?)] = [(knowledge: knowledge, of: nil)]
        if case let .proposition(proposition) = knowledge, case let .did(_, _, event, _) = proposition,
            world.supervaluation.truth(of: proposition, in: branch) != .false {
            known.append((knowledge: .event(event), of: event))
        }
        
        var ways: [String: [KnowerWay]] = [:]
        var stops: [String: Set<String>] = [:]
        for record in world.canon.records where record.event != nil {
            for way in wayReader.ways(of: record) {
                for counted in branches(giving: way, in: history) {
                    for target in known {
                        guard let isStop = isStop(way, of: target.knowledge, in: counted) else { continue }
                        
                        if isStop {
                            stops[way.entity, default: []].insert(way.event)
                        } else {
                            let found = KnowerWay(
                                name: way.name,
                                event: way.event,
                                of: target.of,
                                branch: world.canon.branches.isEmpty ? nil : counted,
                                lapse: lapse(of: way, knowing: target.knowledge, in: counted)
                            )
                            ways[way.entity, default: []].append(found)
                        }
                    }
                }
            }
        }
        for target in known {
            guard case let .event(event) = target.knowledge else { continue }
            
            for (entity, way) in publicWays(of: event, of: target.of, in: history) {
                ways[entity, default: []].append(way)
            }
        }
        
        let entities = Set(ways.keys).union(stops.keys).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        
        return entities.map { entity in
            var listed: [KnowerWay] = []
            for way in (ways[entity] ?? []).sorted(by: { $0.precedes($1) }) where !listed.contains(way) {
                listed.append(way)
            }
            let events = (stops[entity] ?? []).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            
            return .object(JSONObject(distinct: [
                JSONMember(name: "entity", value: .string(entity)),
                JSONMember(name: "ways", value: .array(listed.map(\.json))),
                JSONMember(name: "stops", value: .array(events.map { .string($0) }))
            ]))
        }
    }
    
    // MARK: - Private
    /// `lasts` and the lapse for knowing `knowledge` of a `learns` way whose effect holds `lasts`, read in the branch
    /// whose records give it; none for another way.
    private func lapse(of way: KnowingWay, knowing knowledge: Knowledge, in branch: String?) -> [JSONMember] {
        guard
            let index = way.effect,
            let effects = world.canon.record(way.event)?.event?.effects,
            effects.indices.contains(index)
        else {
            return []
        }
        
        return LapseReader(world: world, branch: branch).members(
            of: effects[index],
            at: way.event,
            index: index,
            knowing: knowledge
        )
    }
    
    /// The branches whose records give the way and in which it counts for its entity read in the branch of `history`:
    /// that branch where its event holds there, and otherwise each branch its event holds in whose readings of the
    /// stages it may mean lie on the entity's lines.
    private func branches(giving way: KnowingWay, in history: History) -> [String?] {
        let held = history.map.branches(of: way.event)
        if held.contains(history.map.branch) {
            return [history.map.branch]
        }
        
        return held.filter { other in
            let meant = history.map.reading(in: other).stages(meant: way.entity, stage: way.stage, at: way.event)
            
            return isOnLine(meant, of: way.entity, in: other, history: history)
        }
    }
    
    /// Whether each of `stages`, read in `other`, lies on the line of a stage of the entity in the branch of `history`.
    private func isOnLine(_ stages: [StageKey], of entity: String, in other: String?, history: History) -> Bool {
        var onLine: Set<StageKey> = []
        for key in history.map.stages(meant: entity, stage: nil, at: nil) {
            guard let line = history.map.line(of: key) else { return false }
            
            onLine.formUnion(line[other] ?? [])
        }
        
        return !stages.isEmpty && stages.allSatisfy { onLine.contains($0) }
    }
    
    /// Whether the way is a stop of knowing `knowledge` given in `branch`, `false` where it is a way, and `nil` where
    /// it is neither in every history. A stop that a `did` of an event is a stop of knowing the event.
    private func isStop(_ way: KnowingWay, of knowledge: Knowledge, in branch: String?) -> Bool? {
        switch (way.learning, knowledge) {
        case let (.event(learned), .event(known)):
            return learned == known ? way.isStop : nil
            
        case let (.proposition(learned), .proposition(known)):
            return learned == known ? way.isStop : nil
            
        case let (.proposition(.did(_, _, learned, _)), .event(known)):
            return way.isStop && learned == known ? true : nil
            
        case let (.selected(selector), .event(known)):
            return picks(selector, known, at: way.event, in: branch) ? way.isStop : nil
            
        default:
            return nil
        }
    }
    
    /// Whether the selector of a `learns` effect of the event `learning` picks `known` in every history of `branch`:
    /// the event holds there and starts no later than `learning` ends, and the entity `involves` names is a participant
    /// of it or involved in it, or the time of `during` allows its start (AKASHA-4, Ways of knowing).
    private func picks(_ selector: EventSelector, _ known: String, at learning: String, in branch: String?) -> Bool {
        guard let event = world.canon.record(known)?.event, event.holds(in: branch) else { return false }
        
        let distance = world.history.distance(from: .event(known, .start), to: .event(learning, .end))
        guard let least = distance?.least, least.value >= 0 else { return false }
        
        switch selector {
        case let .involves(entity):
            return (event.participants ?? []).contains { $0.entity == entity }
                || (event.involves ?? []).contains { $0.entity == entity }
            
        case let .during(time):
            let start = Anchor(event: known, point: .start)
            
            return world.supervaluation.truth(of: .when(point: start, time: time), in: branch) == .true
        }
    }
    
    /// The `public` way of each entity knowing a `public` event: in each branch the event holds in where the entity is
    /// read in the branch of `history`, where it exists at the event's end in every history there.
    private func publicWays(of event: String, of target: String?, in history: History) -> [(String, KnowerWay)] {
        guard world.canon.record(event)?.event?.isPublic == true else { return [] }
        
        var ways: [(String, KnowerWay)] = []
        for other in history.map.branches(of: event) {
            for record in world.canon.records where record.entity != nil {
                let entity = record.id
                if other != history.map.branch {
                    let stages = history.map.reading(in: other).stages(meant: entity, stage: nil, at: nil)
                    guard isOnLine(stages, of: entity, in: other, history: history) else { continue }
                }
                let end = Moment.anchor(Anchor(event: event, point: .end))
                let exists = Proposition.exists(entity: entity, stage: nil, at: end)
                guard world.supervaluation.truth(of: exists, in: other) == .true else { continue }
                
                let branch = world.canon.branches.isEmpty ? nil : other
                ways.append((entity, KnowerWay(name: .public, event: event, of: target, branch: branch)))
            }
        }
        
        return ways
    }
}
