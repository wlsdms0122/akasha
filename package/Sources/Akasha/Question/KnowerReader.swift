//
//  KnowerReader.swift
//  Akasha
//

/// Reads who knows an event or a proposition in a branch. A way or a stop given in another branch counts where its
/// readings of each stage it may mean lie on the line of a stage of the entity in the branch; where that line is not
/// known, it does not count.
struct KnowerReader {
    // MARK: - Property
    private let world: WorldHistory
    private let containment: PlaceContainment
    private let wayReader = KnowingWayReader()
    
    // MARK: - Initializer
    init(world: WorldHistory) {
        self.world = world
        self.containment = PlaceContainment(canon: world.canon)
    }
    
    // MARK: - Public
    /// Each knower `{"entity", "ways", "stops"}`, ordered by entity: each entity with a way or a stop, or, with
    /// `moment`, each whose knowing there `truths(of:at:recorded:in:)` gives, with its `truth`.
    func knowers(of knowledge: Knowledge, at moment: Moment?, in branch: String?) -> [JSONValue] {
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
        
        let recorded = Set(ways.keys).union(stops.keys)
        let truths = moment.map { self.truths(of: knowledge, at: $0, recorded: recorded, in: branch) }
        let entities = (truths.map { Set($0.keys) } ?? recorded).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        
        return entities.map { entity in
            var listed = JSONEntryList()
            for way in ways[entity] ?? [] {
                listed.append(way.json, orderedBy: way.order)
            }
            let events = (stops[entity] ?? []).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            
            var members = [JSONMember(name: "entity", value: .string(entity))]
            if let truth = truths?[entity] {
                members.append(JSONMember(name: "truth", value: .string(truth.rawValue)))
            }
            members += [
                JSONMember(name: "ways", value: .array(listed.values)),
                JSONMember(name: "stops", value: .array(events.map { .string($0) }))
            ]
            
            return .object(JSONObject(distinct: members))
        }
    }
    
    // MARK: - Private
    /// By entity, whether it knows `knowledge` at `moment` in a stage that holds the instant: of the `recorded`, each
    /// where that is not `false`, and of the others, each where it is `true` or stays undecided.
    private func truths(
        of knowledge: Knowledge,
        at moment: Moment,
        recorded: Set<String>,
        in branch: String?
    ) -> [String: Truth] {
        let entities = world.canon.records.filter { $0.entity != nil }.map(\.id)
        func knowing(among knowers: [String]) -> Proposition {
            let others = Set(entities).subtracting(knowers).sorted()
            
            return .knows(entity: nil, stage: nil, knowledge: knowledge, at: moment, except: others)
        }
        
        var truths: [String: Truth] = [:]
        for entity in entities where recorded.contains(entity) {
            let truth = world.supervaluation.truth(of: knowing(among: [entity]), in: branch)
            truths[entity] = truth == .false ? nil : truth
        }
        
        // A history in which none of a group knows it has each of them not knowing it, so none surely does. Any other
        // group is asked by halves.
        var groups = [entities.filter { !recorded.contains($0) }]
        while let group = groups.popLast() {
            guard
                !group.isEmpty,
                world.supervaluation.outcome(ofFailing: [knowing(among: group)], in: branch) != .found
            else {
                continue
            }
            guard group.count > 1 else {
                let truth = world.supervaluation.truth(of: knowing(among: group), in: branch)
                truths[group[0]] = truth == .true || truth == .undecided ? truth : nil
                continue
            }
            
            let middle = group.count / 2
            groups += [Array(group[..<middle]), Array(group[middle...])]
        }
        
        return truths
    }
    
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
    /// that branch where its event holds there and a stage it may mean is there, and otherwise each branch its event
    /// holds in whose readings of the stages it may mean lie on the entity's lines.
    private func branches(giving way: KnowingWay, in history: History) -> [String?] {
        let map = history.map
        let held = map.branches(of: way.event)
        let isGivenThere = map.stages(meant: way.entity, stage: way.stage, at: way.event).contains { key in
            map.frame(of: key, in: map.branch) != nil
        }
        if held.contains(map.branch), isGivenThere {
            return [map.branch]
        }
        
        return held.filter { other in
            let meant = map.reading(in: other).stages(meant: way.entity, stage: way.stage, at: way.event)
            
            return isOnLine(meant, of: way.entity, in: other, history: history)
        }
    }
    
    /// Whether each of `stages`, read in `other`, lies on the line of a stage of the entity in the branch of `history`.
    private func isOnLine(_ stages: [StageKey], of entity: String, in other: String?, history: History) -> Bool {
        var onLine: Set<StageKey> = []
        for key in history.map.stages(meant: entity, stage: nil, at: nil) {
            guard let lines = history.map.lines(of: key), lines.count == 1 else { return false }
            
            onLine.formUnion(lines[0].stages[other] ?? [])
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
            return picks(selector, known, by: way, in: branch) ? way.isStop : nil
            
        default:
            return nil
        }
    }
    
    /// Whether the selector of the way picks `known` in every history of `branch`: the selector picks it there
    /// (`PickReader`), and it starts no later than the way's event ends, which a stop does not ask.
    private func picks(_ selector: EventSelector, _ known: String, by way: KnowingWay, in branch: String?) -> Bool {
        if !way.isStop {
            let distance = world.history.distance(from: .event(known, .start), to: .event(way.event, .end))
            guard let least = distance?.least, least.value >= 0 else { return false }
        }
        
        let reader = PickReader(selector: selector, world: world, containment: containment)
        
        return reader.truth(of: [known], in: branch) == .true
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
