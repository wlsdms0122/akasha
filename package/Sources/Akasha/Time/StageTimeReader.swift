//
//  StageTimeReader.swift
//  Akasha
//

// Reads the time constraints of stages and personal time (AKASHA-8, Stages and personal time, References to an
// entity, Personal time): each stop's stage holds its event, each participant entry's stage holds its presence, a
// later start continues its predecessor's personal time, and `exists`, `age` and `lived` read stages and personal
// time. A reference that may mean more than one stage is one alternative for each, as a negated window is.
struct StageTimeReader {
    // MARK: - Property
    private let map: StageMap
    private let table: PointTable
    private let reader: TimeFormReader
    
    // MARK: - Initializer
    init(map: StageMap, table: PointTable, reader: TimeFormReader) {
        self.map = map
        self.table = table
        self.reader = reader
    }
    
    // MARK: - Public
    func constraints(of event: Event, id: String) -> [TimeConstraint] {
        let start = table.node(.event(id, .start))
        let end = table.node(.event(id, .end))
        var constraints: [TimeConstraint] = []
        for effect in event.effects ?? [] {
            guard case let .exists(entity, change) = effect else { continue }
            
            switch change {
            case .firstStart:
                break
                
            case .stop:
                constraints.append(stopping(entity, at: id, start: start, end: end))
                
            case let .laterStart(from, lived):
                if let constraint = continuing(entity, at: id, from: from, lived: lived) {
                    constraints.append(constraint)
                }
            }
        }
        for (index, participant) in (event.participants ?? []).enumerated() {
            let from = participant.from == nil ? start : table.node(.entry(id, index: index, .start))
            let to = participant.to == nil ? end : table.node(.entry(id, index: index, .end))
            let stages = map.stages(meant: participant.entity, stage: participant.stage, at: id)
            let alternatives = stages.map { map.holding($0, from: from, to: to) }
            // A stage that reaches both ways without end holds every presence.
            guard !alternatives.isEmpty, !alternatives.contains(where: \.isEmpty) else { continue }
            
            constraints.append(TimeConstraint(alternatives: alternatives))
        }
        
        return constraints
    }
    
    // The constraint a time proposition of stages makes, or its negation; none where this stage cannot state it.
    func constraints(of proposition: Proposition, isNegated: Bool) -> [TimeConstraint] {
        guard let constraint = positive(proposition, isNegated: isNegated) else { return [] }
        guard isNegated else { return [constraint] }
        
        return constraint.negation().map { [$0] } ?? []
    }
    
    // MARK: - Private
    // The stop is that of one stage it may belong to, which holds its event, and the stage's origin is the stop's.
    private func stopping(_ entity: String, at event: String, start: Int, end: Int) -> TimeConstraint {
        let lag = map.lag(ofStopOf: entity, at: event)
        let alternatives = map.stopStages(of: entity, at: event).map { key in
            var atoms = map.holding(key, from: start, to: end)
            guard let frame = map.frames[key], let stop = frame.stop else { return atoms }
            
            atoms += equal(stop, end)
            if let lag {
                atoms += equal(lag, frame.origin)
            }
            
            return atoms
        }
        
        return TimeConstraint(alternatives: alternatives)
    }
    
    // Personal time at the later start is that at the stop it continues, grown by as long as `lived` lasts.
    private func continuing(_ entity: String, at event: String, from stop: String, lived: Span?) -> TimeConstraint? {
        guard
            map.tracksPersonalTime(of: entity),
            let frame = map.frames[StageKey(entity: entity, start: event)],
            let start = frame.start,
            let lag = map.lag(ofStopOf: entity, at: stop)
        else {
            return nil
        }
        
        do {
            let range = try lived.map { span throws(TimeOverflow) in try reader.lasting(span) }
            let link = DifferenceLink(
                from: frame.origin,
                to: start,
                baseFrom: lag,
                baseTo: table.node(.event(stop, .end)),
                range: range ?? DistanceRange(least: Bound(0), most: Bound(0))
            )
            
            return TimeConstraint([.link(link)])
        } catch {
            return TimeConstraint([.never])
        }
    }
    
    // A time `at` is read at a node of its own placed in the time, which holds where some instant of it does; its
    // negation, at every instant, is no set of alternatives and is not read.
    private func positive(_ proposition: Proposition, isNegated: Bool) -> TimeConstraint? {
        switch proposition {
        case let .exists(entity, stage, at):
            guard let point = point(of: at, isNegated: isNegated) else { return nil }
            
            let stages = map.stages(meant: entity, stage: stage, at: nil)
            
            return TimeConstraint(alternatives: stages.map { key in
                point.atoms + map.holding(key, from: point.node, to: point.node)
            })
            
        case let .age(entity, stage, value, at, calendar):
            guard
                map.tracksPersonalTime(of: entity),
                let point = point(of: at, isNegated: isNegated),
                let length = try? reader.ageLength(in: calendar)
            else {
                return nil
            }
            
            let stages = map.stages(meant: entity, stage: stage, at: nil)
            
            return TimeConstraint(alternatives: stages.map { key in
                let holding = map.holding(key, from: point.node, to: point.node)
                
                return point.atoms + holding + aging(key, at: point.node, value, length)
            })
            
        case let .lived(entity, stage, from, to, value):
            guard map.tracksPersonalTime(of: entity) else { return nil }
            
            return living(entity, stage: stage, from: reader.node(of: from), to: reader.node(of: to), value)
            
        default:
            return nil
        }
    }
    
    // Personal time at `node` lies from `value` granules of L up to, not including, one more.
    private func aging(_ key: StageKey, at node: Int, _ value: Int, _ length: Int) -> [TimeAtom] {
        guard let origin = map.frames[key]?.origin else { return [] }
        guard value >= 0 else { return [.never] }
        
        do {
            let least = try value.multiplied(by: length)
            let most = try least.adding(length)
            
            return [
                .difference(from: node, to: origin, most: Bound(try least.negated())),
                .difference(from: origin, to: node, most: Bound(most, isStrict: true))
            ]
        } catch {
            return [.never]
        }
    }
    
    // Personal time at `to` less that at `from`, each in a stage holding its point, lasts as long as the span: a
    // distance where both are read in one stage, and a link of the two stages' origins otherwise.
    private func living(_ entity: String, stage: String?, from: Int, to: Int, _ value: Span) -> TimeConstraint {
        let range: DistanceRange
        do {
            range = try reader.lasting(value)
        } catch {
            return TimeConstraint([.never])
        }
        
        let stages = map.stages(meant: entity, stage: stage, at: nil)
        var alternatives: [[TimeAtom]] = []
        for first in stages {
            for second in stages {
                guard let earlier = map.frames[first], let later = map.frames[second] else { continue }
                
                let holding = map.holding(first, from: from, to: from) + map.holding(second, from: to, to: to)
                let link = DifferenceLink(
                    from: later.origin,
                    to: to,
                    baseFrom: earlier.origin,
                    baseTo: from,
                    range: range
                )
                alternatives.append(holding + (first == second ? lasting(range, from: from, to: to) : [.link(link)]))
            }
        }
        
        return TimeConstraint(alternatives: alternatives)
    }
    
    private func lasting(_ range: DistanceRange, from: Int, to: Int) -> [TimeAtom] {
        var atoms: [TimeAtom] = []
        if let most = range.most {
            atoms.append(.difference(from: from, to: to, most: most))
        }
        if let least = range.least {
            guard let value = try? least.value.negated() else { return [.never] }
            
            atoms.append(.difference(from: to, to: from, most: Bound(value, isStrict: least.isStrict)))
        }
        
        return atoms
    }
    
    private func point(of moment: Moment, isNegated: Bool) -> StagePoint? {
        switch moment {
        case let .anchor(anchor):
            return StagePoint(node: reader.node(of: anchor), atoms: [])
            
        case let .time(time):
            guard !isNegated else { return nil }
            
            let node = table.makeNode()
            
            let atoms = reader.windows(of: time, for: node).flatMap { $0.membership(of: node) }
            
            return StagePoint(node: node, atoms: atoms)
        }
    }
    
    private func equal(_ first: Int, _ second: Int) -> [TimeAtom] {
        [.difference(from: first, to: second, most: Bound(0)), .difference(from: second, to: first, most: Bound(0))]
    }
}
