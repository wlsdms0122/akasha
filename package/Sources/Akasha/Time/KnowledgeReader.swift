//
//  KnowledgeReader.swift
//  Akasha
//

// Reads knowing (AKASHA-4, Ways of knowing, Knowledge in one history): a `knows` with an entity, and the bounds and
// assertions of an event's `learns` effects and `uses` entries. Knowing an event or a proposition is a fluent of the
// entity, read in its personal order as `FluentTimeReader` reads fluents: each source is a start, each stop a stop,
// and before the first change the history gives the instant at which the entity came to know through no recorded
// way, or none (`ChoiceTable`). In one choice of stage for the point, for each way and stop, and for the instant, with
// p the point's personal time:
//
// - it holds where some start given at or before p has no stop given from it to p, or where no change is given at or
//   before p and the instant lies at or before p, not before the start of any event the known names;
// - it fails where some stop given at or before p has no start given after it and at or before p, or where no change
//   and no `tells` or `uses` way is given at or before p and there is no instant or it lies after p.
//
// A `tells` or `uses` way with no change before it puts the instant at or before itself, so no such way lies at or
// before p where knowing fails before the first change. Knowing a proposition holds where the proposition is true and
// the entity knows an event it is a `did` of, or the proposition's own fluent holds.
//
// It is not read where it would have more than `TimeConstraint`'s limit of alternatives, where the entity has a lived
// stretch, whose personal time is not tracked, or where the known event or the event of a way or a stop holds only in
// some branches.
struct KnowledgeReader {
    // MARK: - Property
    private let events: [(id: String, event: Event)]
    private let records: [String: Event]
    private let stageReader: StageTimeReader
    private let map: StageMap
    private let choices: ChoiceTable
    private let table: PointTable
    private let reader: TimeFormReader
    
    // MARK: - Initializer
    init(
        canon: Canon,
        stageReader: StageTimeReader,
        map: StageMap,
        choices: ChoiceTable,
        table: PointTable,
        reader: TimeFormReader
    ) {
        var events: [(id: String, event: Event)] = []
        for record in canon.records {
            if let event = record.event {
                events.append((id: record.id, event: event))
            }
        }
        
        self.events = events
        self.records = Dictionary(events.map { ($0.id, $0.event) }) { first, _ in first }
        self.stageReader = stageReader
        self.map = map
        self.choices = choices
        self.table = table
        self.reader = reader
    }
    
    // MARK: - Public
    // Each source a `learns` effect of the event gives puts its point, the event's end, no earlier than the start of
    // the event it names, or of each event the proposition names (AKASHA-4, Ways of knowing). An event selector picks
    // only events that start no later than that end.
    func constraints(of event: Event, id: String) -> [TimeConstraint] {
        let end = table.node(.event(id, .end))
        var known: [String] = []
        for effect in event.effects ?? [] {
            switch effect {
            case let .learns(_, _, .event(learned), _, false):
                known.append(learned)
                
            case let .learns(_, _, .proposition(proposition), _, false):
                known += named(by: proposition)
                
            default:
                continue
            }
        }
        
        return known.map { learned in
            TimeConstraint([.difference(from: end, to: table.node(.event(learned, .start)), most: Bound(0))])
        }
    }
    
    // The propositions the event asserts as a statement does (AKASHA-2, Facts): that of each `learns` effect without
    // `ends`, and of each `uses` entry.
    func asserted(by event: Event) -> [Proposition] {
        var asserted: [Proposition] = []
        for effect in event.effects ?? [] {
            if case let .learns(_, _, .proposition(proposition), _, false) = effect {
                asserted.append(proposition)
            }
        }
        for use in event.uses ?? [] {
            if case let .proposition(proposition) = use.knowledge {
                asserted.append(proposition)
            }
        }
        
        return asserted
    }
    
    // Where the entity knows what is known at `moment`, or, negated, where it does not. `truth` is where the known
    // proposition holds, or where it fails when negated, and `nil` for an event. None where it is not read.
    func constraints(
        of entity: String,
        stage: String?,
        knowledge: Knowledge,
        at moment: Moment,
        truth: TimeConstraint?,
        isNegated: Bool
    ) -> [TimeConstraint] {
        guard
            map.tracksPersonalTime(of: entity),
            let point = stageReader.point(of: moment, isNegated: isNegated)
        else {
            return []
        }
        
        let readings = stageReader.readings(of: entity, stage: stage, at: point.node, event: nil)
        var knowing: TimeConstraint?
        switch knowledge {
        case let .event(event):
            knowing = fluent(of: knowledge, named: [event], by: entity, readings: readings, isNegated: isNegated)
            
        case let .proposition(proposition):
            let own = fluent(
                of: knowledge,
                named: named(by: proposition),
                by: entity,
                readings: readings,
                isNegated: isNegated
            )
            knowing = own
            if case let .did(_, _, event, _) = proposition {
                let known = fluent(
                    of: .event(event),
                    named: [event],
                    by: entity,
                    readings: readings,
                    isNegated: isNegated
                )
                if isNegated {
                    knowing = own.flatMap { own in known.map { own.and($0) ?? own } ?? own } ?? known
                } else {
                    knowing = own.flatMap { own in known.flatMap { own.or($0) } }
                }
            }
        }
        let read: TimeConstraint?
        if let truth {
            read = isNegated ? knowing.flatMap { truth.or($0) } : knowing.flatMap { truth.and($0) } ?? truth
        } else {
            read = knowing
        }
        guard var result = read, !result.alternatives.contains(where: \.isEmpty) else { return [] }
        
        if let stage {
            let holding = TimeConstraint(map.holding(
                StageKey(entity: entity, start: stage),
                from: point.node,
                to: point.node
            ))
            guard let held = isNegated ? holding.negation()?.or(result) : holding.and(result) else { return [] }
            
            result = held
        }
        
        return TimeConstraint(point.atoms).and(result).map { [$0] } ?? []
    }
    
    // The events a proposition names (AKASHA-4, Ways of knowing): those whose ids it holds, itself or in a proposition
    // inside it, as the `event` of a `did`, `knows` or `says`, a `stage`, the `a` or `b` of a `precedes`, or an
    // anchor, alone or inside a time.
    func named(by proposition: Proposition) -> [String] {
        var named: [String] = []
        func noteEvent(_ event: String?) {
            if let event, !named.contains(event) {
                named.append(event)
            }
        }
        func noteTime(_ time: Time) {
            for form in time.forms {
                switch form {
                case let .offset(_, anchor, _, _, _), let .within(_, anchor, _):
                    noteEvent(anchor.event)
                    
                default:
                    break
                }
            }
        }
        func noteMoment(_ moment: Moment) {
            switch moment {
            case let .anchor(anchor):
                noteEvent(anchor.event)
                
            case let .time(time):
                noteTime(time)
            }
        }
        func visit(_ proposition: Proposition) {
            switch proposition {
            case let .did(_, stage, event, _):
                noteEvent(event)
                noteEvent(stage)
                
            case let .says(_, stage, that, event):
                noteEvent(event)
                noteEvent(stage)
                visit(that)
                
            case let .knows(_, stage, knowledge, at, _):
                noteEvent(stage)
                noteMoment(at)
                switch knowledge {
                case let .event(event):
                    noteEvent(event)
                    
                case let .proposition(inner):
                    visit(inner)
                }
                
            case let .believes(_, stage, that, at, _):
                noteEvent(stage)
                noteMoment(at)
                visit(that)
                
            case let .located(_, stage, _, at), let .exists(_, stage, at), let .age(_, stage, _, at, _),
                let .fluent(_, stage, at):
                noteEvent(stage)
                noteMoment(at)
                
            case let .lived(_, stage, from, to, _):
                noteEvent(stage)
                noteEvent(from.event)
                noteEvent(to.event)
                
            case let .elapsed(from, to, _):
                noteEvent(from.event)
                noteEvent(to.event)
                
            case let .precedes(earlier, later):
                noteEvent(earlier)
                noteEvent(later)
                
            case let .when(point, time):
                noteEvent(point.event)
                noteTime(time)
                
            case let .not(inner), let .holdsIn(_, inner):
                visit(inner)
                
            case .text:
                break
            }
        }
        visit(proposition)
        
        return named
    }
    
    // MARK: - Private
    // Where the entity's knowing holds at a point it may read at `readings`, or where it fails when negated; `nil`
    // where it is not read. `named` are the events whose starts the instant before the first change is not before.
    private func fluent(
        of knowledge: Knowledge,
        named: [String],
        by entity: String,
        readings: [PersonalPoint],
        isNegated: Bool
    ) -> TimeConstraint? {
        guard let points = points(of: knowledge, by: entity) else { return nil }
        
        let coming = choices.instant(of: knowledge, by: entity)
        let instants = map.stages(meant: entity, stage: nil, at: nil).compactMap { key in
            map.frames[key].map { frame in
                (
                    reading: PersonalPoint(node: coming.node, origin: frame.origin),
                    holding: TimeConstraint(map.holding(key, from: coming.node, to: coming.node))
                )
            }
        }
        let bounds = TimeConstraint(named.map { event in
            .difference(from: coming.node, to: table.node(.event(event, .start)), most: Bound(0))
        })
        let exists = choices.truth(of: coming.truth, isNegated: isNegated)
        var combinations: [[Int]] = [[]]
        for count in [readings.count] + points.map(\.readings.count) + [instants.count] {
            guard count > 0 else { return nil }
            
            combinations = combinations.flatMap { prefix in (0..<count).map { prefix + [$0] } }
            guard combinations.count <= 64 else { return nil }
        }
        
        var result = TimeConstraint.never
        for combination in combinations {
            let instant = instants[combination[points.count + 1]]
            let chosen = zip(points, combination.dropFirst()).map { (point: $0, reading: $0.readings[$1]) }
            let point = readings[combination[0]]
            let initial: TimeConstraint?
            if isNegated {
                initial = instant.holding.and(compare(point, instant.reading, isStrict: true)).flatMap { exists.or($0) }
            } else {
                let reached = compare(instant.reading, point, isStrict: false)
                initial = exists.and(instant.holding)?.and(bounds)?.and(reached)
            }
            guard
                let unchanged = unchanged(at: point, points: chosen, isNegated: isNegated),
                let changed = changed(at: point, points: chosen, isNegated: isNegated),
                let initial,
                let first = unchanged.and(initial),
                let value = changed.or(first),
                let joined = result.or(value)
            else {
                return nil
            }
            
            result = joined
        }
        
        return result
    }
    
    // Holding, a start given at or before `point` and no stop given from it to `point`; failing, a stop given at or
    // before `point` and no start given after it and at or before `point`. A start and a stop at one personal time
    // leave it stopped.
    private func changed(
        at point: PersonalPoint,
        points: [(point: KnowingPoint, reading: PersonalPoint)],
        isNegated: Bool
    ) -> TimeConstraint? {
        let (lastKind, breakKind) = isNegated ? (KnowingKind.stop, KnowingKind.start) : (KnowingKind.start, .stop)
        var result = TimeConstraint.never
        for last in points where last.point.kind == lastKind {
            guard var unbroken = last.point.given.and(compare(last.reading, point, isStrict: false)) else { return nil }
            
            for other in points where other.point.kind == breakKind {
                guard
                    let outside = other.point.absent
                        .or(compare(other.reading, last.reading, isStrict: !isNegated))?
                        .or(compare(point, other.reading, isStrict: true)),
                    let narrowed = unbroken.and(outside)
                else {
                    return nil
                }
                
                unbroken = narrowed
            }
            guard let joined = result.or(unbroken) else { return nil }
            
            result = joined
        }
        
        return result
    }
    
    // No change given at or before `point`, and, when failing, no `tells` or `uses` way either.
    private func unchanged(
        at point: PersonalPoint,
        points: [(point: KnowingPoint, reading: PersonalPoint)],
        isNegated: Bool
    ) -> TimeConstraint? {
        var result = TimeConstraint.always
        for other in points where isNegated || other.point.kind != .way {
            guard
                let later = other.point.absent.or(compare(point, other.reading, isStrict: true)),
                let narrowed = result.and(later)
            else {
                return nil
            }
            
            result = narrowed
        }
        
        return result
    }
    
    private func compare(_ first: PersonalPoint, _ second: PersonalPoint, isStrict: Bool) -> TimeConstraint {
        TimeConstraint([first.atMost(second, isStrict: isStrict)])
    }
    
    // Each way and stop of the entity knowing it; `nil` where the known event, or the event of one, holds only in
    // some branches.
    private func points(of knowledge: Knowledge, by entity: String) -> [KnowingPoint]? {
        var points: [KnowingPoint] = []
        if case let .event(known) = knowledge {
            guard let event = records[known], event.branches == nil else { return nil }
            
            let start = table.node(.event(known, .start))
            let end = table.node(.event(known, .end))
            for (index, participant) in (event.participants ?? []).enumerated()
            where participant.entity == entity && participant.knows {
                let node = participant.from == nil ? start : table.node(.entry(known, index: index, .start))
                let readings = stageReader.readings(of: entity, stage: participant.stage, at: node, event: known)
                points.append(KnowingPoint(kind: .start, readings: readings))
            }
            if event.isPublic {
                for key in map.stages(meant: entity, stage: nil, at: nil) {
                    guard let frame = map.frames[key] else { continue }
                    
                    let holding = TimeConstraint(map.holding(key, from: end, to: end))
                    points.append(KnowingPoint(
                        kind: .start,
                        readings: [PersonalPoint(node: end, origin: frame.origin)],
                        given: holding,
                        absent: holding.negation() ?? .always
                    ))
                }
            }
        }
        for (id, event) in events {
            let start = table.node(.event(id, .start))
            let end = table.node(.event(id, .end))
            for effect in event.effects ?? [] {
                guard
                    case let .learns(learner, stage, learning, from, ends) = effect,
                    let picked = picking(learning, of: knowledge, at: id, ends: ends)
                else {
                    continue
                }
                guard event.branches == nil else { return nil }
                
                if learner == entity {
                    points.append(KnowingPoint(
                        kind: ends ? .stop : .start,
                        readings: stageReader.readings(of: entity, stage: stage, at: end, event: id),
                        given: picked.given,
                        absent: picked.absent
                    ))
                }
                if let from, from.entity == entity {
                    points.append(KnowingPoint(
                        kind: .way,
                        readings: stageReader.readings(of: entity, stage: from.stage, at: start, event: id),
                        given: picked.given,
                        absent: picked.absent
                    ))
                }
            }
            for use in event.uses ?? [] where use.entity == entity && use.knowledge == knowledge {
                guard event.branches == nil else { return nil }
                
                let readings = stageReader.readings(of: entity, stage: use.stage, at: start, event: id)
                points.append(KnowingPoint(kind: .way, readings: readings))
            }
        }
        
        return points
    }
    
    // Where a `learns` effect at `id` is of what is known, and where it is not; `nil` where it never is. A `learns`
    // with `ends` that a `did` of the known event is a stop of knowing the event too.
    private func picking(
        _ learning: Learning,
        of knowledge: Knowledge,
        at id: String,
        ends: Bool
    ) -> (given: TimeConstraint, absent: TimeConstraint)? {
        switch (learning, knowledge) {
        case let (.event(learned), .event(known)):
            return learned == known ? (.always, .never) : nil
            
        case let (.proposition(learned), .proposition(known)):
            return learned == known ? (.always, .never) : nil
            
        case let (.proposition(.did(_, _, learned, _)), .event(known)):
            return ends && learned == known ? (.always, .never) : nil
            
        case let (.selected(selector), .event(known)):
            return selection(selector, picks: known, at: id)
            
        default:
            return nil
        }
    }
    
    // Where the selector of a `learns` effect at `id` picks the event, and where it does not (AKASHA-4, Ways of
    // knowing): among the events that start no later than the effect's event ends, `during` picks each whose start
    // the time allows, and `involves` each the entity is a participant of or involved in.
    private func selection(
        _ selector: EventSelector,
        picks known: String,
        at id: String
    ) -> (given: TimeConstraint, absent: TimeConstraint)? {
        guard let event = records[known] else { return nil }
        
        let start = table.node(.event(known, .start))
        let end = table.node(.event(id, .end))
        let early = TimeAtom.difference(from: end, to: start, most: Bound(0))
        let late = [TimeAtom.difference(from: start, to: end, most: Bound(0, isStrict: true))]
        switch selector {
        case let .involves(entity):
            let isInvolved = (event.participants ?? []).contains { $0.entity == entity }
                || (event.involves ?? []).contains { $0.entity == entity }
            
            return isInvolved ? (TimeConstraint([early]), TimeConstraint(late)) : nil
            
        case let .during(time):
            let windows = reader.windows(of: time, for: start)
            let given = TimeConstraint(windows.flatMap { $0.membership(of: start) } + [early])
            var outside = [late]
            for window in windows {
                guard let complement = window.complement(of: start) else { return (given, .always) }
                
                outside += complement
            }
            
            return (given, TimeConstraint(alternatives: outside))
        }
    }
}
