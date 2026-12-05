//
//  TravelCheck.swift
//  Akasha
//

/// The `travel` check (AKASHA-4, Checks), run in each branch over the records that hold there and the stages read there
/// (AKASHA-9, Checking). A pair of stays of one stage fails when their places are not nested, no explained move of the
/// stage lies between them, and the time between them is less than the travel time of the trip between them, or, with
/// no travel time, is 0. A pair is reported where it fails in every history. The bounds `History` gives hold in every
/// history but may be looser than the histories, so each condition is read the way that refuses no world with a
/// history in which the pair is fine:
///
/// - the stays are those `located` reads (`StayTable.whereabouts(of:in:)`), a place's lasting stays among them, and
///   containment is read from `within`, and a pair of which a place may move with a mover is not compared, as
///   nesting and the routes serving the trip may differ between histories;
/// - a stay is of a stage where it may mean no other: every other stage its reference may mean cannot hold it, at the
///   end of its event for a lasting stay; the one a `within` gives is of its stage;
/// - an explained move of the stage lies between the two where it may in some history, and the pair is then not
///   compared;
/// - the time between the two is read as its most, the greatest of 0 and the distance from the end of either to the
///   start of the other, where the one has an end and the other a start;
/// - the travel time is that of the routes holding in the branch, the weakest over those with `period` the trip may
///   or may not take and the means it may have: the later stay's where the order is fixed and no other stay may lie
///   between, none or either stay's otherwise.
struct TravelCheck {
    // MARK: - Property
    /// Routes with `period` serving one pair past which its travel time is not read.
    private static let periodicLimit = 6
    
    private let history: History
    
    // MARK: - Initializer
    init(history: History) {
        self.history = history
    }
    
    // MARK: - Public
    func reasons() -> [CheckReason] {
        let map = history.map
        let isBranched = map.branches != [nil]
        var reasons: [CheckReason] = []
        for branch in map.branches {
            let branchMap = map.reading(in: branch)
            for entity in history.stays.entities {
                for key in branchMap.stages(meant: entity, stage: nil, at: nil) {
                    reasons += self.reasons(of: key, in: branchMap, branch: isBranched ? branch : nil)
                }
            }
        }
        
        return reasons
    }
    
    // MARK: - Private
    private func reasons(of key: StageKey, in map: StageMap, branch: String?) -> [CheckReason] {
        let stays = history.stays.whereabouts(of: key, in: map)
        let fixed = stays.indices.filter { index in stages(of: stays[index], in: map) == [key] }
        var reasons: [CheckReason] = []
        for (position, first) in fixed.enumerated() {
            for second in fixed[(position + 1)...] {
                let pair = (first: stays[first], second: stays[second])
                let others = stays.indices.filter { $0 != first && $0 != second }.map { stays[$0] }
                let moves = stays.filter(\.isExplained)
                if let reason = reason(pair, others: others, moves: moves, branch: branch) {
                    reasons.append(reason)
                }
            }
        }
        
        return reasons
    }
    
    /// The reason the pair fails with in every history; `nil` where it may not.
    private func reason(
        _ pair: (first: Whereabout, second: Whereabout),
        others: [Whereabout],
        moves: [Whereabout],
        branch: String?
    ) -> CheckReason? {
        let travel = history.travel.reading(in: branch)
        let (first, second) = pair
        guard
            travel.isSettled(first.place, second.place),
            !travel.isNested(first.place, second.place),
            !moves.contains(where: { mayLie(between: pair, $0) }),
            let gap = gap(pair)
        else {
            return nil
        }
        
        let serving = travel.serving(first.place, second.place)
        let periodic = serving.filter { travel.routes[$0].period != nil }
        guard periodic.count <= Self.periodicLimit else { return nil }
        
        let routes = TripRoutes(
            atoms: [],
            taken: serving.filter { travel.routes[$0].period == nil },
            undecided: periodic
        )
        var weakest: (reach: Bound, time: Bound?, route: String?)?
        do {
            for choice in travel.choices(of: routes, means: means(pair, others: others)) {
                let time = try travel.time(
                    between: first.place,
                    and: second.place,
                    taking: choice.taken,
                    means: choice.means
                )
                let reach = travel.reach(of: time)
                guard weakest.map({ reach.isTighter(than: $0.reach) }) ?? true else { continue }
                
                let route = try travel.route(
                    between: first.place,
                    and: second.place,
                    taking: choice.taken,
                    means: choice.means
                )
                weakest = (reach: reach, time: time, route: route)
            }
        } catch {
            return nil
        }
        guard let weakest, !weakest.reach.isTighter(than: gap) else { return nil }
        
        let sources = [first.source, second.source].sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        let bound = [
            JSONMember(name: "value", value: JSONValue(gap.value)),
            JSONMember(name: "strict", value: .bool(gap.isStrict))
        ]
        
        return CheckReason(check: "travel", branch: branch, fields: [
            JSONMember(name: "entity", value: .string(first.entity)),
            JSONMember(name: "stays", value: .array(sources.map { .string($0) })),
            JSONMember(name: "gap", value: .object(JSONObject(distinct: bound))),
            JSONMember(name: "needed", value: JSONValue(weakest.time?.value ?? 0)),
            JSONMember(name: "route", value: JSONValue(weakest.route))
        ])
    }
    
    /// The stages the stay's reference may mean in the map's branch: those it may mean that may hold it in some
    /// history. A lasting stay is read at the end of the event that gives it, and the one a `within` gives is of its
    /// stage alone.
    private func stages(of stay: Whereabout, in map: StageMap) -> [StageKey] {
        guard let event = stay.event else { return stay.key.map { [$0] } ?? [] }
        
        let end = history.node(of: .event(event, .end))
        let from = stay.isLasting ? end : stay.from
        let to = stay.isLasting ? end : stay.to
        
        return map.stages(meant: stay.entity, stage: stay.stage, at: event).filter { key in
            guard let frame = map.frame(of: key, in: map.branch) else { return false }
            
            let isStarted = frame.start.map { mayPrecede($0, from) } ?? true
            let isUnstopped = frame.stop.map { mayPrecede(to, $0) } ?? true
            
            return isStarted && isUnstopped
        }
    }
    
    /// The most time between the two stays over the histories, as a length's `most`; `nil` where it is unbounded. A
    /// stay with no end is never before the other, and one with no start never after it.
    private func gap(_ pair: (first: Whereabout, second: Whereabout)) -> Bound? {
        var most = Bound(0)
        for (earlier, later) in [(pair.first, pair.second), (pair.second, pair.first)] {
            guard let to = earlier.to, let from = later.from else { continue }
            guard let bound = history.distance(fromNode: to, toNode: from)?.most else { return nil }
            
            if most.isTighter(than: bound) {
                most = bound
            }
        }
        
        return most
    }
    
    /// Whether the explained move may lie between the two in some history: one stay may be before it and the other
    /// after it. A stay is before it as a participant of its event or where it may end by the event's start, and
    /// after it where it may start from the event's end, as the stay it gives does.
    private func mayLie(between pair: (first: Whereabout, second: Whereabout), _ move: Whereabout) -> Bool {
        guard
            let event = move.event,
            let start = history.node(of: .event(event, .start)),
            let end = history.node(of: .event(event, .end))
        else {
            return true
        }
        
        func isBefore(_ stay: Whereabout) -> Bool {
            stay.event == move.event && !stay.isLocation || mayPrecede(stay.to, start)
        }
        func isAfter(_ stay: Whereabout) -> Bool {
            mayPrecede(end, stay.from)
        }
        
        return isBefore(pair.first) && isAfter(pair.second) || isBefore(pair.second) && isAfter(pair.first)
    }
    
    /// The means the trip between the two may have (AKASHA-4, Routes): where one stay ends by the other's start in
    /// every history, the later's `means` where no other stay may lie between and none where the later has none;
    /// otherwise none or the `means` of either.
    private func means(_ pair: (first: Whereabout, second: Whereabout), others: [Whereabout]) -> [String?] {
        var order: (earlier: Whereabout, later: Whereabout)?
        if isEnded(pair.first) && mustPrecede(pair.first.to, pair.second.from) {
            order = (earlier: pair.first, later: pair.second)
        } else if isEnded(pair.second) && mustPrecede(pair.second.to, pair.first.from) {
            order = (earlier: pair.second, later: pair.first)
        }
        guard let order else {
            var means: [String?] = [nil]
            for byMeans in [pair.first.means, pair.second.means] where byMeans != nil && !means.contains(byMeans) {
                means.append(byMeans)
            }
            
            return means
        }
        guard let means = order.later.means else { return [nil] }
        
        let isAlone = others.allSatisfy { other in
            !mayPrecede(order.earlier.to, other.from) || !mayPrecede(other.to, order.later.from)
        }
        
        return isAlone ? [means] : [nil, means]
    }
    
    /// Whether the stay ends in every history: a lasting stay with a truth node of whether it ends where that node is
    /// true in every history.
    private func isEnded(_ stay: Whereabout) -> Bool {
        guard let isCut = stay.isCut else { return stay.to != nil }
        guard let least = history.distance(fromNode: 0, toNode: isCut)?.least else { return false }
        
        return least.value > 0 || least.value == 0 && least.isStrict
    }
    
    /// Whether `to` may lie no earlier than `from` in some history; never where `from` is the end of a stay that lasts
    /// past every instant or `to` the start of one that begins before every instant.
    private func mayPrecede(_ from: Int?, _ to: Int?) -> Bool {
        guard let from, let to else { return false }
        
        return history.distance(fromNode: from, toNode: to)?.most.map(\.isSatisfiable) ?? true
    }
    
    /// Whether `to` lies no earlier than `from` in every history.
    private func mustPrecede(_ from: Int?, _ to: Int?) -> Bool {
        guard let from, let to else { return false }
        
        return history.distance(fromNode: from, toNode: to)?.least.map { $0.value >= 0 } ?? false
    }
}
