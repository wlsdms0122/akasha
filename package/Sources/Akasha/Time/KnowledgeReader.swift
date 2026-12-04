//
//  KnowledgeReader.swift
//  Akasha
//

// Reads knowing (AKASHA-4, Ways of knowing, Knowledge in one history) and believing (AKASHA-2, Claims): a `knows` or
// `believes`, and the bounds and assertions of an event's `learns` effects and `uses` entries. Knowing an event or a
// proposition is a fluent of the entity, read in its personal order as `FluentTimeReader` reads fluents: each source
// is a start, each stop a stop, and before the first change the history gives the instant at which the entity came
// to know through no recorded way, or none (`ChoiceTable`). Believing a proposition is the same fluent over the
// entity's `believes` effects of an equal claim, with no way, no bound on the instant and no truth of its own. In one
// choice of stage for the point, for each way and stop, and for the instant, with p the point's personal time:
//
// - it holds where some start given at or before p has no stop given from it to p, or where no change is given at or
//   before p and the instant lies at or before p, not before the start of any event the known names;
// - it fails where some stop given at or before p has no start given after it and at or before p, or where no change
//   and no `tells` or `uses` way is given at or before p and there is no instant or it lies after p.
//
// A `tells` or `uses` way with no change before it puts the instant at or before itself, so no such way lies at or
// before p where knowing fails before the first change. Knowing a proposition holds where the proposition is true and
// the entity knows an event it is a `did` of, or the proposition's own fluent holds. Without an entity, some entity
// but those of `except` holds it, read in a stage of it that holds the point.
//
// It is not read where it would have more than `TimeConstraint`'s limit of alternatives, where the entity has a lived
// stretch, whose personal time is not tracked, or where the known event or the event of a way or a stop holds only in
// some branches.
struct KnowledgeReader {
    // MARK: - Property
    private let entities: [String]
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
        
        self.entities = canon.records.filter { $0.entity != nil }.map(\.id)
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
    // only events that start no later than that end. Each `tells` or `uses` way of the event is held to the coming to
    // know it rests on (`resting`).
    func constraints(of event: Event, id: String) -> [TimeConstraint] {
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        var known: [String] = []
        var ways: [(entity: String, stage: String?, knowledge: Knowledge)] = []
        for effect in event.effects ?? [] {
            switch effect {
            case let .learns(_, _, .event(learned), from, false):
                known.append(learned)
                if let from {
                    ways.append((entity: from.entity, stage: from.stage, knowledge: .event(learned)))
                }
                
            case let .learns(_, _, .proposition(proposition), from, false):
                known += named(by: proposition)
                if let from {
                    ways.append((entity: from.entity, stage: from.stage, knowledge: .proposition(proposition)))
                }
                
            default:
                continue
            }
        }
        for use in event.uses ?? [] {
            ways.append((entity: use.entity, stage: use.stage, knowledge: use.knowledge))
        }
        
        let bounds = known.map { learned in
            TimeConstraint([.difference(from: end, to: table.node(.event(learned, .start)), most: Bound(0))])
        }
        
        return bounds + ways.compactMap { way in
            let readings = stageReader.readings(of: way.entity, stage: way.stage, at: start, event: id)
            
            return resting(of: way.knowledge, by: way.entity, readings: readings)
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
    
    // Where the entity knows what is known at `moment`, or, negated, where it does not; without an entity, where some
    // entity but those of `except` does, or none does. `truth` is where the known proposition holds, or where it fails
    // when negated, and `nil` for an event. None where it is not read.
    func constraints(
        of entity: String?,
        stage: String?,
        knowledge: Knowledge,
        at moment: Moment,
        except: [String],
        truth: TimeConstraint?,
        isNegated: Bool
    ) -> [TimeConstraint] {
        read(of: entity, stage: stage, at: moment, except: except, truth: truth, isNegated: isNegated) {
            knowing(knowledge, by: $0, readings: $1, isNegated: isNegated)
        }
    }
    
    // Where the entity believes the proposition at `moment` (AKASHA-2, Claims), or, negated, where it does not;
    // without an entity, where some entity but those of `except` does, or none does. None where it is not read.
    func constraints(
        of entity: String?,
        stage: String?,
        believing proposition: Proposition,
        at moment: Moment,
        except: [String],
        isNegated: Bool
    ) -> [TimeConstraint] {
        read(of: entity, stage: stage, at: moment, except: except, truth: nil, isNegated: isNegated) {
            fluent(
                points: points(believing: proposition, by: $0),
                instant: choices.instant(believing: proposition, by: $0),
                named: [],
                by: $0,
                readings: $1,
                isNegated: isNegated
            )
        }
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
    // The fluent `fluent` gives of an entity at the points it may read, read at `moment` for `entity`, or for some
    // entity but those of `except` where it is `nil`. `truth` is conjoined, or, negated, disjoined.
    private func read(
        of entity: String?,
        stage: String?,
        at moment: Moment,
        except: [String],
        truth: TimeConstraint?,
        isNegated: Bool,
        fluent: (String, [PersonalPoint]) -> TimeConstraint?
    ) -> [TimeConstraint] {
        guard let point = stageReader.point(of: moment, isNegated: isNegated) else { return [] }
        guard let entity else {
            return some(at: point, except: except, truth: truth, isNegated: isNegated, fluent: fluent)
        }
        guard map.tracksPersonalTime(of: entity) else { return [] }
        
        let readings = stageReader.readings(of: entity, stage: stage, at: point.node, event: nil)
        let read = fluent(entity, readings).flatMap { value in
            truth.map { isNegated ? $0.or(value) : $0.and(value) } ?? value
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
    
    // Some entity but those of `except` holds the fluent read in a stage of it that holds the point (AKASHA-2,
    // Propositions): one alternative for each stage of each entity. Negated, none does: one constraint for each
    // stage, that it does not hold the point, the fluent fails in it or `truth` holds. A stage not read leaves its
    // constraint out, which only widens the set.
    private func some(
        at point: StagePoint,
        except: [String],
        truth: TimeConstraint?,
        isNegated: Bool,
        fluent: (String, [PersonalPoint]) -> TimeConstraint?
    ) -> [TimeConstraint] {
        var held = TimeConstraint.never
        var failing: [TimeConstraint] = []
        for entity in entities where !except.contains(entity) {
            for key in map.stages(meant: entity, stage: nil, at: nil) {
                let holding = TimeConstraint(map.holding(key, from: point.node, to: point.node))
                let read = map.frames[key].flatMap { frame in
                    map.tracksPersonalTime(of: entity)
                        ? fluent(entity, [PersonalPoint(node: point.node, origin: frame.origin)])
                        : nil
                }
                if isNegated {
                    let outside = read.flatMap { read in holding.negation()?.or(read) }
                    let failed = outside.flatMap { outside in truth.map { $0.or(outside) } ?? outside }
                    if let failed, !failed.alternatives.contains(where: \.isEmpty) {
                        failing.append(failed)
                    }
                } else {
                    guard let read, let inside = holding.and(read), let joined = held.or(inside) else { return [] }
                    
                    held = joined
                }
            }
        }
        guard !isNegated else { return failing }
        guard
            let value = truth.map({ $0.and(held) }) ?? held,
            let placed = TimeConstraint(point.atoms).and(value),
            !placed.alternatives.contains(where: \.isEmpty)
        else {
            return []
        }
        
        return [placed]
    }
    
    // Where a `tells` or `uses` way at one of `readings` rests on a coming to know (AKASHA-4, Ways of knowing): a
    // start or stop of the entity knowing it is given at or before the way, or, before the first change, the instant
    // lies in a stage that holds it, at or before the way and not before the start of any event the known names.
    // `nil` where it is not read, and for a `did`, which may rest on knowing its event.
    private func resting(of knowledge: Knowledge, by entity: String, readings: [PersonalPoint]) -> TimeConstraint? {
        let named: [String]
        switch knowledge {
        case let .event(event):
            named = [event]
            
        case .proposition(.did):
            return nil
            
        case let .proposition(proposition):
            named = self.named(by: proposition)
        }
        guard
            !readings.isEmpty,
            map.tracksPersonalTime(of: entity),
            let points = points(of: knowledge, by: entity)
        else {
            return nil
        }
        
        let coming = choices.instant(of: knowledge, by: entity)
        let exists = choices.truth(of: coming.truth, isNegated: false)
        let bounds = TimeConstraint(named.map { event in
            .difference(from: coming.node, to: table.node(.event(event, .start)), most: Bound(0))
        })
        var result = TimeConstraint.never
        for way in readings {
            for change in points where change.kind != .way {
                for reading in change.readings {
                    guard
                        let earlier = change.given.and(compare(reading, way, isStrict: false)),
                        let joined = result.or(earlier)
                    else {
                        return nil
                    }
                    
                    result = joined
                }
            }
            for key in map.stages(meant: entity, stage: nil, at: nil) {
                guard let frame = map.frames[key] else { return nil }
                
                let holding = TimeConstraint(map.holding(key, from: coming.node, to: coming.node))
                let reached = compare(PersonalPoint(node: coming.node, origin: frame.origin), way, isStrict: false)
                guard
                    let initial = exists.and(holding)?.and(bounds)?.and(reached),
                    let joined = result.or(initial)
                else {
                    return nil
                }
                
                result = joined
            }
        }
        
        return result
    }
    
    // Where the entity knows at a point it may read at `readings`, or where it does not when negated; `nil` where it
    // is not read. Knowing that a `did` of an event holds where the entity knows the event, too.
    private func knowing(
        _ knowledge: Knowledge,
        by entity: String,
        readings: [PersonalPoint],
        isNegated: Bool
    ) -> TimeConstraint? {
        func reading(_ knowledge: Knowledge, named: [String]) -> TimeConstraint? {
            fluent(
                points: points(of: knowledge, by: entity),
                instant: choices.instant(of: knowledge, by: entity),
                named: named,
                by: entity,
                readings: readings,
                isNegated: isNegated
            )
        }
        switch knowledge {
        case let .event(event):
            return reading(knowledge, named: [event])
            
        case let .proposition(proposition):
            let own = reading(knowledge, named: named(by: proposition))
            guard case let .did(_, _, event, _) = proposition else { return own }
            
            let known = reading(.event(event), named: [event])
            if isNegated {
                return own.flatMap { own in known.map { own.and($0) ?? own } ?? own } ?? known
            }
            
            return own.flatMap { own in known.flatMap { own.or($0) } }
        }
    }
    
    // Where the entity's knowing or believing holds at a point it may read at `readings`, or where it fails when
    // negated; `nil` where it is not read. `points` are its changes and ways, `nil` where they are not read, `coming`
    // the nodes of its coming to know or believe before the first change, and `named` the events whose starts that
    // instant is not before.
    private func fluent(
        points: [KnowingPoint]?,
        instant coming: (node: Int, truth: Int),
        named: [String],
        by entity: String,
        readings: [PersonalPoint],
        isNegated: Bool
    ) -> TimeConstraint? {
        guard let points else { return nil }
        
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
    
    // Each start and stop of the entity believing the proposition (AKASHA-2, Claims): the end of each event with a
    // `believes` effect of the entity whose claim is equal to it, a stop where the effect has `ends`, in the stages
    // the effect's reference may mean; `nil` where such an event holds only in some branches.
    private func points(believing proposition: Proposition, by entity: String) -> [KnowingPoint]? {
        var points: [KnowingPoint] = []
        for (id, event) in events {
            for effect in event.effects ?? [] {
                guard
                    case let .believes(believer, stage, claim, ends) = effect,
                    believer == entity,
                    claim == proposition
                else {
                    continue
                }
                guard event.branches == nil else { return nil }
                
                let end = table.node(.event(id, .end))
                let readings = stageReader.readings(of: entity, stage: stage, at: end, event: id)
                points.append(KnowingPoint(kind: ends ? .stop : .start, readings: readings))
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
