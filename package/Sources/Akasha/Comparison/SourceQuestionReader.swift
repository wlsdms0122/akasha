//
//  SourceQuestionReader.swift
//  Akasha
//

/// Reads the `source` open questions of a branch (AKASHA-4, Open questions; AKASHA-6, Open questions): each entity and
/// event or proposition the entity tells or acts on, with the events of the tellings and actings for which no source
/// of its knowing has its point, in every history, at or before the telling or acting with no stop of its knowing
/// from that point to the telling or acting. For a proposition that is a `did` of an event, a source of knowing that
/// event with no stop of knowing it between counts as well.
///
/// The ways and stops are those of the records that hold in the branch. Points are compared in world time, which is
/// the entity's personal order where every way and stop read counts in one stage of the entity, read in the branch,
/// whose personal time is tracked; elsewhere no source is taken to come before. A source comes before where the least
/// distance from its point to the telling or acting is at least 0. A stop lies between in some history unless it
/// surely lies before the source or after the telling or acting, or no history of the records places it from the one
/// to the other. A `learns` effect whose `of` is an event selector gives neither a way nor a stop here.
struct SourceQuestionReader {
    // MARK: - Property
    private let world: WorldHistory
    private let reader = KnowingWayReader()
    private let writer = JSONWriter(form: .compact)
    
    // MARK: - Initializer
    init(world: WorldHistory) {
        self.world = world
    }
    
    // MARK: - Public
    func questions(in branch: String?) -> [OpenQuestionEntry] {
        let history = world.history.reading(in: branch)
        let ways = world.canon.records.filter { $0.event?.holds(in: branch) == true }.flatMap { reader.ways(of: $0) }
        var groups: [(entity: String, learning: Learning, written: JSONValue?, by: [KnowingWay])] = []
        for way in ways where way.name == .tells || way.name == .uses {
            guard isRead(way.learning) else { continue }
            
            if let index = groups.firstIndex(where: { $0.entity == way.entity && $0.learning == way.learning }) {
                groups[index].by.append(way)
            } else {
                groups.append((entity: way.entity, learning: way.learning, written: way.written, by: [way]))
            }
        }
        
        return groups.compactMap { group in
            let needing = Set(group.by.filter { telling in
                !isSourced(telling, among: ways, in: history, branch: branch)
            }.map(\.event))
            guard !needing.isEmpty else { return nil }
            
            let by = needing.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }.map { JSONValue.string($0) }
            let topic: JSONMember
            let key: String
            if case let .event(event) = group.learning {
                topic = JSONMember(name: "event", value: .string(event))
                key = event
            } else {
                let written = group.written ?? .null
                topic = JSONMember(name: "that", value: written)
                key = writer.write(written)
            }
            let json = JSONValue.object(JSONObject(distinct: [
                JSONMember(name: "kind", value: .string(OpenQuestionKind.source.rawValue)),
                JSONMember(name: "entity", value: .string(group.entity)),
                topic,
                JSONMember(name: "by", value: .array(by))
            ]))
            
            return OpenQuestionEntry(kind: .source, key: [group.entity, key], json: json)
        }
    }
    
    // MARK: - Private
    private func isRead(_ learning: Learning) -> Bool {
        guard case .selected = learning else { return true }
        
        return false
    }
    
    /// Whether a source of the entity's knowing what the telling or acting is of surely comes before it with no stop
    /// between, or, for a `did` of an event, a source of knowing the event does.
    private func isSourced(
        _ telling: KnowingWay,
        among ways: [KnowingWay],
        in history: History,
        branch: String?
    ) -> Bool {
        var learnings = [telling.learning]
        if case let .proposition(.did(_, _, event, _)) = telling.learning {
            learnings.append(.event(event))
        }
        
        return learnings.contains { learning in
            let sources = self.sources(of: telling.entity, knowing: learning, among: ways, in: history, branch: branch)
            let stops = self.stops(of: telling.entity, knowing: learning, among: ways)
            let read = [telling] + stops
            guard isInOneStage(read, sources: sources, of: telling.entity, in: history) else { return false }
            guard let point = history.node(of: .event(telling.event, .start)) else { return false }
            
            let stopNodes = stops.compactMap { history.node(of: .event($0.event, .end)) }
            
            return sources.contains { source in
                isBefore(source.node, point, in: history)
                    && stopNodes.allSatisfy { !mayLie($0, from: source.node, to: point, in: history) }
            }
        }
    }
    
    /// The sources of the entity's knowing the event or proposition: the start of the presence of each of its entries
    /// in the event's `participants` without `"knows": false`, the end of each event with a `learns` effect of it
    /// without `ends`, and, for a `public` event that holds in the branch, the event's end where the entity exists
    /// there in every history. Each is a node with the stage its reference names.
    private func sources(
        of entity: String,
        knowing learning: Learning,
        among ways: [KnowingWay],
        in history: History,
        branch: String?
    ) -> [(node: Int, stage: String?, event: String)] {
        var sources: [(node: Int, stage: String?, event: String)] = []
        for way in ways where way.entity == entity && way.learning == learning && way.name == .learns && !way.isStop {
            if let node = history.node(of: .event(way.event, .end)) {
                sources.append((node: node, stage: way.stage, event: way.event))
            }
        }
        guard case let .event(event) = learning, let record = world.canon.record(event)?.event else { return sources }
        
        for (index, participant) in (record.participants ?? []).enumerated() {
            guard participant.entity == entity, participant.knows else { continue }
            
            let point: TimePoint = participant.from == nil ? .event(event, .start) : .entry(event, index: index, .start)
            if let node = history.node(of: point) {
                sources.append((node: node, stage: participant.stage, event: event))
            }
        }
        if record.isPublic, record.holds(in: branch), let node = history.node(of: .event(event, .end)) {
            let end = Moment.anchor(Anchor(event: event, point: .end))
            let exists = Proposition.exists(entity: entity, stage: nil, at: end)
            if world.supervaluation.truth(of: exists, in: branch) == .true {
                sources.append((node: node, stage: nil, event: event))
            }
        }
        
        return sources
    }
    
    /// The stops of the entity's knowing the event or proposition: the `learns` effects of it with `ends`, and, for an
    /// event, those with `ends` that a `did` of it.
    private func stops(of entity: String, knowing learning: Learning, among ways: [KnowingWay]) -> [KnowingWay] {
        ways.filter { way in
            guard way.entity == entity, way.name == .learns, way.isStop else { return false }
            guard way.learning != learning else { return true }
            guard
                case let .event(event) = learning,
                case let .proposition(.did(_, _, stopped, _)) = way.learning
            else {
                return false
            }
            
            return stopped == event
        }
    }
    
    /// Whether world time is the entity's personal order for these points: its personal time is tracked, and every
    /// way, stop and source read counts in one stage of it in the branch read.
    private func isInOneStage(
        _ ways: [KnowingWay],
        sources: [(node: Int, stage: String?, event: String)],
        of entity: String,
        in history: History
    ) -> Bool {
        let map = history.map
        guard map.tracksPersonalTime(of: entity) else { return false }
        
        let all = map.stages(meant: entity, stage: nil, at: nil)
        guard all.count != 1 else { return true }
        
        let meant = ways.map { map.stages(meant: entity, stage: $0.stage, at: $0.event) }
            + sources.map { map.stages(meant: entity, stage: $0.stage, at: $0.event) }
        guard let first = meant.first, first.count == 1 else { return false }
        
        return meant.allSatisfy { $0 == first }
    }
    
    /// Whether `node` lies at or before `other` in every history.
    private func isBefore(_ node: Int, _ other: Int, in history: History) -> Bool {
        guard let least = history.distance(fromNode: node, toNode: other)?.least else { return false }
        
        return least.value >= 0
    }
    
    /// Whether `node` lies strictly before `other` in every history.
    private func isStrictlyBefore(_ node: Int, _ other: Int, in history: History) -> Bool {
        guard let least = history.distance(fromNode: node, toNode: other)?.least else { return false }
        
        return least.value > 0 || least.value == 0 && least.isStrict
    }
    
    /// Whether the stop may lie at or after `start` and at or before `end` in some history.
    private func mayLie(_ stop: Int, from start: Int, to end: Int, in history: History) -> Bool {
        guard !isStrictlyBefore(stop, start, in: history), !isStrictlyBefore(end, stop, in: history) else {
            return false
        }
        
        let between = TimeConstraint([
            .difference(from: stop, to: start, most: Bound(0)),
            .difference(from: end, to: stop, most: Bound(0))
        ])
        
        return world.supervaluation.hasHistory(adding: [between])
    }
}
