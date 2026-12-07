//
//  TimelineQuestion.swift
//  Akasha
//

/// `timeline`: every event of the branch that each given field picks, with its range, `true` where it is picked in
/// every history, `open` where in some and not others, or `undecided`, listed as `open`, in the order of their starts.
/// `place` picks a reference whose `within` chain reaches it before any mover in every history; past a mover, where the
/// reference's `located` there holds at some instant of its span, read with `during` as one proposition.
struct TimelineQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{"entity"?: <id>, "place"?: <place id>, "during"?: <time>}, at least one"#
    static let answer = #"{"events": [{"id": <id>, "range": <range>, "truth": "true" | "open"}]}"#
    static let answerFields = [
        "events: every event each given field picks, in the order of their starts",
        "  id: the event",
        "  range: the event's range",
        #"  truth: "true" where it is picked in every history, "open" where in some"#
    ]
    
    private let world: WorldHistory
    private let containment: PlaceContainment
    private let entity: String?
    private let place: String?
    private let during: Time?
    
    // MARK: - Initializer
    /// At least one of `entity`, `place` and `during`, else `"form"` at the input.
    init?(_ input: QuestionInput) {
        let entityField = input.field("entity")
        let placeField = input.field("place")
        let duringField = input.field("during")
        let entity = input.reader.id(entityField, of: .entity)
        let place = input.reader.id(placeField, of: .place)
        let during = Time(duringField, reader: input.reader)
        guard entityField != nil || placeField != nil || duringField != nil else {
            input.report(.form, at: JSONPointer())
            return nil
        }
        guard
            entityField == nil || entity != nil,
            placeField == nil || place != nil,
            duringField == nil || during != nil
        else {
            return nil
        }
        
        self.world = input.world
        self.containment = PlaceContainment(canon: input.world.canon)
        self.entity = entity
        self.place = place
        self.during = during
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        branches.map { branch in
            var entries: [String: JSONValue] = [:]
            for record in world.canon.records {
                guard let event = record.event, event.holds(in: branch) else { continue }
                
                if let entity, !names(entity, event) {
                    continue
                }
                let start = Anchor(event: record.id, point: .start)
                let required = during.map { [Proposition.when(point: start, time: $0)] } ?? []
                let picked = place.map { picking(event, id: record.id, in: $0, with: required, branch: branch) }
                    ?? truth(of: required, in: branch)
                guard picked != .false else { continue }
                
                entries[record.id] = entry(of: record.id, truth: picked)
            }
            let events = ordered(Array(entries.keys)).compactMap { entries[$0] }
            
            return [JSONMember(name: "events", value: .array(events))]
        }
    }
    
    // MARK: - Private
    /// The events in a topological order of the order of their starts (`History.startsBefore`), the least id in
    /// ascending code point order first where more than one may come next.
    private func ordered(_ events: [String]) -> [String] {
        let sorted = events.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        var successors = Array(repeating: [Int](), count: sorted.count)
        var waiting = Array(repeating: 0, count: sorted.count)
        for (index, first) in sorted.enumerated() {
            for (other, second) in sorted.enumerated() where index != other {
                guard world.history.startsBefore(first, second) else { continue }
                
                successors[index].append(other)
                waiting[other] += 1
            }
        }
        
        var isListed = Array(repeating: false, count: sorted.count)
        var listed: [String] = []
        while listed.count < sorted.count {
            // Where every event left waits on another, the least id left comes next, so each event is listed once.
            let free = sorted.indices.first { !isListed[$0] && waiting[$0] == 0 }
            guard let next = free ?? sorted.indices.first(where: { !isListed[$0] }) else { break }
            
            isListed[next] = true
            listed.append(sorted[next])
            for successor in successors[next] {
                waiting[successor] -= 1
            }
        }
        
        return listed
    }
    
    private func names(_ entity: String, _ event: Event) -> Bool {
        if (event.participants ?? []).contains(where: { $0.entity == entity }) {
            return true
        }
        if (event.involves ?? []).contains(where: { $0.entity == entity }) {
            return true
        }
        
        return (event.effects ?? []).contains { named(by: $0).contains(entity) }
    }
    
    /// The entities an effect names as the value of one of its own fields or an element of one, not inside its `that`.
    private func named(by effect: Effect) -> [String] {
        switch effect {
        case let .exists(entity, _):
            return [entity]
            
        case let .attribute(entity, _, _, _, _):
            return [entity]
            
        case let .relation(entity, _, _, counterpart, _, _, _):
            return [entity, counterpart]
            
        case let .location(entity, _, place, _, _):
            return [entity, place]
            
        case let .learns(entity, _, _, from, _, _, _):
            return [entity] + (from.map { [$0.entity] } ?? [])
            
        case let .says(entity, _, to, _):
            return [entity] + (to ?? []).map(\.entity)
            
        case let .believes(entity, _, _, _, _):
            return [entity]
        }
    }
    
    /// The truth of the event's being picked by `place` and by `required`, `during`'s proposition where it is given.
    private func picking(
        _ event: Event,
        id: String,
        in place: String,
        with required: [Proposition],
        branch: String?
    ) -> Truth {
        var located: [Proposition] = []
        for reference in references(of: event, id: id) {
            switch containment.climb(from: reference.place, to: place) {
            case .reached:
                return truth(of: required, in: branch)
                
            case .missed:
                continue
                
            case .mover:
                located.append(.located(entity: reference.place, stage: nil, place: place, at: reference.span))
            }
        }
        guard !located.isEmpty else { return .false }
        
        return world.supervaluation.truth(ofAny: located, with: required, in: branch)
    }
    
    /// The truth of `during`'s proposition, `true` without one.
    private func truth(of required: [Proposition], in branch: String?) -> Truth {
        required.first.map { world.supervaluation.truth(of: $0, in: branch) } ?? .true
    }
    
    /// Its place references, each with the instants it holds: its `place` over the event, the `place` of each entry of
    /// its `participants` over the entry's presence, and the `place` of each `location` effect at the event's end.
    private func references(of event: Event, id: String) -> [(place: String, span: Moment)] {
        let start = TimePoint.event(id, .start)
        let end = TimePoint.event(id, .end)
        var references = event.place.map { [(place: $0, span: Moment.span(start, end))] } ?? []
        for (index, participant) in (event.participants ?? []).enumerated() {
            guard let place = participant.place else { continue }
            
            let from = participant.from == nil ? start : .entry(id, index: index, .start)
            let to = participant.to == nil ? end : .entry(id, index: index, .end)
            references.append((place: place, span: .span(from, to)))
        }
        for effect in event.effects ?? [] {
            if case let .location(_, _, place, _, _) = effect {
                references.append((place: place, span: .span(end, end)))
            }
        }
        
        return references
    }
    
    /// The event's range: `earliest` its start's, `latest` its end's.
    private func entry(of event: String, truth: Truth) -> JSONValue {
        let start = world.history.timeRange(of: .event(event, .start))
        let end = world.history.timeRange(of: .event(event, .end))
        let range = TimeRange(earliest: start.earliest, latest: end.latest)
        
        return .object(JSONObject(distinct: [
            JSONMember(name: "id", value: .string(event)),
            JSONMember(name: "range", value: range.json),
            JSONMember(name: "truth", value: .string(truth.rawValue))
        ]))
    }
}
