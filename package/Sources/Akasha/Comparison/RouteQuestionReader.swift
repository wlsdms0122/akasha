//
//  RouteQuestionReader.swift
//  Akasha
//

/// Reads the `route` open questions of a branch: each entity and two places with the pairs of stays of one stage there
/// whose time between is less, in every history, than the shortest recorded route time of the trip, read as the
/// `travel` check reads stays and stages. A pair is left out where that time is not decided, where an explained move
/// of the stage may lie between them, and where, past a mover, either place may contain the other when the trip leaves
/// or arrives; of pairs with different times the least is written.
struct RouteQuestionReader {
    // MARK: - Property
    private let world: WorldHistory
    private let containment: PlaceContainment
    private let places: [String]
    
    // MARK: - Initializer
    init(world: WorldHistory) {
        let containment = PlaceContainment(canon: world.canon)
        let routes = world.history.travel.routes
        
        self.world = world
        self.containment = containment
        self.places = Array(Set(routes.flatMap(\.places))).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }
    
    // MARK: - Public
    func questions(in branch: String?) -> [OpenQuestionEntry] {
        let history = world.history.reading(in: branch)
        var found: [[String]: (trips: [(stays: [String], gap: Bound)], known: Bound)] = [:]
        for entity in history.stays.entities {
            for key in history.map.stages(meant: entity, stage: nil, at: nil) {
                let stays = history.stays.stays(of: key, in: history.map)
                let fixed = stays.indices.filter { stages(of: stays[$0], in: history) == [key] }
                let moves = stays.filter(\.isExplained).map(Whereabout.init)
                for (position, firstIndex) in fixed.enumerated() {
                    for secondIndex in fixed[(position + 1)...] {
                        let (first, second) = (stays[firstIndex], stays[secondIndex])
                        let others = stays.indices.filter { $0 != firstIndex && $0 != secondIndex }.map { stays[$0] }
                        guard let (gap, known) = question(
                            (first: first, second: second),
                            others: others,
                            moves: moves,
                            in: history,
                            branch: branch
                        )
                        else {
                            continue
                        }
                        
                        let places = sorted([first.place, second.place])
                        let trip = (stays: sorted([first.event, second.event]), gap: gap)
                        var entry = found[[entity] + places] ?? (trips: [], known: known)
                        if !entry.trips.contains(where: { $0.stays == trip.stays }) {
                            entry.trips.append(trip)
                        }
                        entry.known = isBelow(known, entry.known) ? known : entry.known
                        found[[entity] + places] = entry
                    }
                }
            }
        }
        
        return found.map { key, entry in
            OpenQuestionEntry(
                kind: .route,
                key: key,
                json: json(of: key, trips: entry.trips, known: entry.known),
                events: entry.trips.flatMap(\.stays)
            )
        }
    }
    
    // MARK: - Private
    private func json(of key: [String], trips: [(stays: [String], gap: Bound)], known: Bound) -> JSONValue {
        let ordered = trips.sorted { first, second in
            for (one, other) in zip(first.stays, second.stays) where one != other {
                return one.utf8.lexicographicallyPrecedes(other.utf8)
            }
            
            return false
        }
        let written = ordered.map { trip in
            JSONValue.object(JSONObject(distinct: [
                JSONMember(name: "stays", value: .array(trip.stays.map { .string($0) })),
                JSONMember(name: "gap", value: .object(JSONObject(distinct: [
                    JSONMember(name: "value", value: JSONValue(trip.gap.value)),
                    JSONMember(name: "strict", value: .bool(trip.gap.isStrict))
                ])))
            ]))
        }
        
        return .object(JSONObject(distinct: [
            JSONMember(name: "kind", value: .string(OpenQuestionKind.route.rawValue)),
            JSONMember(name: "entity", value: .string(key[0])),
            JSONMember(name: "places", value: .array(key.dropFirst().map { .string($0) })),
            JSONMember(name: "trips", value: .array(written)),
            JSONMember(name: "known", value: JSONValue(known.value))
        ]))
    }
    
    /// The most time between the pair and its shortest recorded route time, where the time is less than it in every
    /// history and none of `moves`, the explained moves of the stage, may lie between the two.
    private func question(
        _ pair: (first: Stay, second: Stay),
        others: [Stay],
        moves: [Whereabout],
        in history: History,
        branch: String?
    ) -> (Bound, Bound)? {
        let (first, second) = pair
        let between = (first: Whereabout(first), second: Whereabout(second))
        guard
            !history.travel.isNested(first.place, second.place),
            !moves.contains(where: { $0.mayLie(between: between, in: history) }),
            let gap = gap(pair, in: history)
        else {
            return nil
        }
        
        var times: [Bound?] = []
        for means in means(pair, others: others, in: history) {
            for isPeriodicTaken in [false, true] {
                times.append(shortestRouteTime(
                    between: first.place,
                    and: second.place,
                    means: means,
                    periodic: isPeriodicTaken,
                    travel: history.travel
                ))
            }
        }
        guard let known = times.first ?? nil, times.allSatisfy({ $0 == known }) else { return nil }
        
        let reach = history.travel.reach(of: known)
        guard !reach.isTighter(than: gap), isApart(pair, in: history, branch: branch) else { return nil }
        
        return (gap, known)
    }
    
    /// The least total `travel` over chains of the routes for `means` that hold in the branch `travel` reads in, from
    /// a place containing `place` but not `other` to a place containing `other` but not `place`, taking the routes
    /// with `period` where `periodic` holds.
    private func shortestRouteTime(
        between place: String,
        and other: String,
        means: String?,
        periodic: Bool,
        travel: TravelTime
    ) -> Bound? {
        let edges = travel.routes.indices.compactMap { index -> (ends: [String], least: Bound)? in
            let route = travel.routes[index]
            guard
                route.holds(in: travel.branch),
                route.means == means,
                periodic || route.period == nil,
                let least = travel.least(ofRoute: index)
            else {
                return nil
            }
            
            return (ends: route.places, least: least)
        }
        var reached: [String: Bound] = [:]
        let starts = places.filter { containment.contains($0, place) && !containment.contains($0, other) }
        for start in starts {
            reached[start] = Bound(0)
        }
        for _ in 0...edges.count {
            var isChanged = false
            for edge in edges {
                for (from, to) in [(edge.ends[0], edge.ends[1]), (edge.ends[1], edge.ends[0])] {
                    guard let start = reached[from], let total = try? start.adding(edge.least) else { continue }
                    guard reached[to].map({ isBelow(total, $0) }) ?? true else { continue }
                    
                    reached[to] = total
                    isChanged = true
                }
            }
            guard isChanged else { break }
        }
        let ends = places.filter { containment.contains($0, other) && !containment.contains($0, place) }
        
        return ends.compactMap { reached[$0] }.min { isBelow($0, $1) }
    }
    
    /// The stages the stay's reference may mean in the branch read that may hold it.
    private func stages(of stay: Stay, in history: History) -> [StageKey] {
        history.map.stages(meant: stay.entity, stage: stay.stage, at: stay.event).filter { key in
            history.mayHold(key, from: stay.from, to: stay.to)
        }
    }
    
    /// The most time between the two stays over the histories: the greatest of 0 and the distance from the end of
    /// either to the start of the other; `nil` where it is unbounded.
    private func gap(_ pair: (first: Stay, second: Stay), in history: History) -> Bound? {
        guard
            let after = history.distance(fromNode: pair.first.to, toNode: pair.second.from)?.most,
            let before = history.distance(fromNode: pair.second.to, toNode: pair.first.from)?.most
        else {
            return nil
        }
        
        return [after, before].reduce(Bound(0)) { most, bound in most.isTighter(than: bound) ? bound : most }
    }
    
    /// Whether neither place of the pair contains the other, in every history, at each instant the trip between them
    /// may leave or arrive; read only where a mover lies on the `within` chain of either.
    private func isApart(_ pair: (first: Stay, second: Stay), in history: History, branch: String?) -> Bool {
        let (first, second) = pair
        guard !containment.isStatic(first.place) || !containment.isStatic(second.place) else { return true }
        
        var nodes = [first.to, second.from, second.to, first.from]
        if mustPrecede(first.to, second.from, in: history) {
            nodes = [first.to, second.from]
        } else if mustPrecede(second.to, first.from, in: history) {
            nodes = [second.to, first.from]
        }
        for node in nodes {
            guard let point = history.point(of: node) else { return false }
            
            for (place, other) in [(first.place, second.place), (second.place, first.place)] {
                let located = Proposition.located(entity: other, stage: nil, place: place, at: .span(point, point))
                guard world.supervaluation.truth(of: located, in: branch) == .false else { return false }
            }
        }
        
        return true
    }
    
    private func mustPrecede(_ from: Int, _ to: Int, in history: History) -> Bool {
        history.distance(fromNode: from, toNode: to)?.least.map { $0.value >= 0 } ?? false
    }
    
    /// The means the trip between the two may have: where one stay ends by the other's start in every history, the
    /// later's `means` where no other stay may lie between and none where the later has none; otherwise none or the
    /// `means` of either.
    private func means(_ pair: (first: Stay, second: Stay), others: [Stay], in history: History) -> [String?] {
        func mayPrecede(_ from: Int, _ to: Int) -> Bool {
            history.distance(fromNode: from, toNode: to)?.most.map(\.isSatisfiable) ?? true
        }
        func mustPrecede(_ from: Int, _ to: Int) -> Bool {
            history.distance(fromNode: from, toNode: to)?.least.map { $0.value >= 0 } ?? false
        }
        
        var order: (earlier: Stay, later: Stay)?
        if mustPrecede(pair.first.to, pair.second.from) {
            order = (earlier: pair.first, later: pair.second)
        } else if mustPrecede(pair.second.to, pair.first.from) {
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
    
    private func sorted(_ ids: [String]) -> [String] {
        ids.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }
    
    /// Whether a trip may last less under `least` than under `other`.
    private func isBelow(_ least: Bound, _ other: Bound) -> Bool {
        least.value < other.value || least.value == other.value && !least.isStrict && other.isStrict
    }
}
