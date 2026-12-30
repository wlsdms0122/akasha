//
//  History.swift
//  Akasha
//

/// The histories the records allow, as the bounds they leave between points: a solved network for each choice of the
/// alternatives the records leave, or those found and one holding in them all where they are too many to visit
/// (`Solutions`), over which a range is taken whole. Later stages read where a point lies and how far one
/// lies after another, and the checks phase reads the stages, stays and routes the time phase read, on its nodes.
struct History {
    // MARK: - Property
    /// The stages of the world's entities and their readings in each branch; ages and personal time are read in the
    /// map's branch, the world's first unless `reading(in:)` gives another.
    let map: StageMap
    let stays: StayTable
    let travel: TravelTime
    /// The reference calendar, in which ranges are written; a world without one has no bounded range.
    let reference: CalendarGrid?
    
    private let solutions: Solutions
    private let nodes: [TimePoint: Int]
    /// The world's nodes, which makes the nodes a reading adds to the histories.
    private let table: PointTable
    /// How the reference calendar counts ages; `nil` where they are not counted (see `TimeFormReader.ageCount`).
    private let ageCount: AgeCount?
    /// Whether the world holds a reference calendar, without which no age is counted.
    private let hasReferenceCalendar: Bool
    /// By personal origin, the granule whose start ages are counted from, where the reference calendar has `age`. It is
    /// placed in the histories where an age is read, as each of them has one that holds the origin.
    private let ageBases: [Int: HeldGranule]
    
    /// Every point of the records, in no order.
    var points: [TimePoint] {
        Array(nodes.keys)
    }
    
    // MARK: - Initializer
    init(
        solutions: Solutions,
        nodes: [TimePoint: Int],
        table: PointTable,
        reference: CalendarGrid?,
        map: StageMap,
        stays: StayTable,
        travel: TravelTime,
        ageCount: AgeCount?,
        hasReferenceCalendar: Bool,
        ageBases: [Int: HeldGranule]
    ) {
        self.map = map
        self.stays = stays
        self.travel = travel
        self.solutions = solutions
        self.nodes = nodes
        self.table = table
        self.reference = reference
        self.ageCount = ageCount
        self.hasReferenceCalendar = hasReferenceCalendar
        self.ageBases = ageBases
    }
    
    // MARK: - Public
    /// The same histories, with the stages and routes read in `branch`.
    func reading(in branch: String?) -> History {
        History(
            solutions: solutions,
            nodes: nodes,
            table: table,
            reference: reference,
            map: map.reading(in: branch),
            stays: stays,
            travel: travel.reading(in: branch),
            ageCount: ageCount,
            hasReferenceCalendar: hasReferenceCalendar,
            ageBases: ageBases
        )
    }
    
    /// The histories `solutions` hold, of the same records and read the same way: a subset of these, where each is
    /// solved with constraints added to the records'.
    func holding(_ solutions: Solutions) -> History {
        History(
            solutions: solutions,
            nodes: nodes,
            table: table,
            reference: reference,
            map: map,
            stays: stays,
            travel: travel,
            ageCount: ageCount,
            hasReferenceCalendar: hasReferenceCalendar,
            ageBases: ageBases
        )
    }
    
    /// These histories where each of the differences holds; `nil` where in none.
    func holding(_ atoms: [TimeAtom]) -> History? {
        guard !atoms.isEmpty else { return self }
        
        let restricted = solutions.holding(SolutionRestriction([atoms]))
        
        return restricted.isEmpty ? nil : holding(restricted)
    }
    
    /// How far `to` lies after `from`, in granules of the reference calendar's last unit; `nil` where either is not a
    /// point of the records.
    func distance(from: TimePoint, to: TimePoint) -> DistanceRange? {
        guard let start = nodes[from], let end = nodes[to] else { return nil }
        
        return distance(fromNode: start, toNode: end)
    }
    
    /// Whether the event `first` ends no later than the event `second` starts in every history: no distance from the
    /// one point to the other is below 0.
    func precedes(_ first: String, _ second: String) -> Bool {
        guard let least = distance(from: .event(first, .end), to: .event(second, .start))?.least else { return false }
        
        return least.value >= 0
    }
    
    /// Whether the event `first` starts no later than the event `second` in every history and earlier in some: no
    /// distance from the one start to the other is below 0, and some is above 0.
    func startsBefore(_ first: String, _ second: String) -> Bool {
        guard
            let distance = distance(from: .event(first, .start), to: .event(second, .start)),
            let least = distance.least
        else {
            return false
        }
        
        return least.value >= 0 && (distance.most.map { $0.value > 0 } ?? true)
    }
    
    /// Where the point lies, as its distance after instant 0 of the reference calendar.
    func range(of point: TimePoint) -> DistanceRange? {
        guard let node = nodes[point] else { return nil }
        
        return distance(fromNode: 0, toNode: node)
    }
    
    /// Its range: `earliest` the granule of the last unit holding the greatest instant no history places it before,
    /// `latest` the one holding the least instant none places it after, or the one ending there where none places it
    /// at that instant.
    func timeRange(of point: TimePoint) -> TimeRange {
        timeRange(ofNode: nodes[point])
    }
    
    /// Where the stage's start lies; `nil` where the stage reaches back without end.
    func startRange(of stage: StageKey) -> TimeRange? {
        map.frames[stage]?.start.map { timeRange(ofNode: $0) }
    }
    
    /// Where the stage's stop lies; `nil` where no stop can belong to it and it reaches on without end.
    func stopRange(of stage: StageKey) -> TimeRange? {
        map.frames[stage]?.stop.map { timeRange(ofNode: $0) }
    }
    
    /// The stage's personal time at the point, in granules of the reference calendar's last unit, joined over the
    /// personal origins it may read there (`personalTimes(of:atNode:)`); unbounded where a limit stops the reading.
    /// Whether the stage holds the point is the caller's.
    func personalTime(of stage: StageKey, at point: TimePoint) -> DistanceRange? {
        guard let node = nodes[point] else { return nil }
        guard let times = personalTimes(of: stage, atNode: node) else { return DistanceRange(least: nil, most: nil) }
        guard let first = times.first?.time else { return nil }
        
        return times.dropFirst().reduce(first) { $0.joined(with: $1.time) }
    }
    
    /// The stage's ages at the point, counted as the reference calendar counts them, read as `personalTime(of:at:)` is
    /// and joined. In a world without a reference calendar, unbounded on both sides.
    func ages(of stage: StageKey, at point: TimePoint) -> AgeRange? {
        guard let origin = map.frames[stage]?.origin, let node = nodes[point] else { return nil }
        guard let times = personalTimes(of: stage, atNode: node) else { return AgeRange(least: nil, most: nil) }
        
        var joined: AgeRange?
        for (personalTime, personalOrigin, history) in times {
            guard hasReferenceCalendar else {
                joined = AgeRange(uncountedAt: personalTime).map { joined?.joined(with: $0) ?? $0 } ?? joined
                continue
            }
            guard let ageCount else { return nil }
            
            let granule = ageBases[origin]
            guard ageCount.granularity == nil || granule != nil else { return nil }
            
            let base = granule?.start ?? origin
            let read = history.read(at: [origin, personalOrigin, node])
            let history = granule.map { read.placing($0) } ?? read
            // The entity has an age only in the histories in which its personal time is not below 0.
            let counted: DistanceRange?
            if personalOrigin == origin || base == origin {
                let start = base == origin ? personalOrigin : base
                counted = history.countedTime(personalTime, at: node, from: start, origin: personalOrigin, ageCount)
            } else {
                counted = history.holding([.difference(from: node, to: personalOrigin, most: Bound(0))])?
                    .distance(after: base, reaching: node, from: personalOrigin, origin: origin)
            }
            guard let counted else { continue }
            
            let ages = AgeRange(personalTime: personalTime, counted: counted, count: ageCount)
            joined = ages.map { joined?.joined(with: $0) ?? $0 } ?? joined
        }
        
        return joined
    }
    
    /// Whether the node `end` may lie no earlier than the node `start` in some history, as far as the bounds between
    /// the two tell: a history that places both so may still be one the records leave none of.
    func mayFollow(fromNode start: Int, toNode end: Int) -> Bool {
        guard let most = distance(fromNode: start, toNode: end)?.most else { return true }
        
        return most.value > 0 || most.value == 0 && !most.isStrict
    }
    
    /// The reference of the entry at `index` of the event's `participants`.
    func reference(of participant: Participant, at index: Int, in event: String) -> EventReference {
        EventReference(participant, at: index, in: event, table: table)
    }
    
    /// The reference to the entity of the event's effect at `index`.
    func reference(to entity: String, stage: String?, effect index: Int, in event: String) -> EventReference {
        EventReference(entity: entity, stage: stage, effect: index, in: event, table: table)
    }
    
    /// The stages the reference may mean in some history, each with the histories in which it means it
    /// (`StageTimeReader.meaning(_:by:isHeld:isNegated:)`): those of its pick, in which the stage holds it where the
    /// reference or its event names none.
    func meanings(of reference: EventReference, isHeld: Bool = true) -> [(key: StageKey, held: History)] {
        let stages = map.stages(meant: reference)
        let isGiven = reference.stage != nil || map.fixesStage(of: reference.entity, at: reference.event)
        guard stages.count > 1 || !isHeld && !isGiven else { return stages.map { (key: $0, held: self) } }
        
        let pick = map.pick(by: reference)
        
        return stages.compactMap { key in
            let held = isGiven ? [] : map.holding(key, over: reference)
            
            return holding(pick.picking(key) + held).map { (key: key, held: $0) }
        }
    }
    
    /// The stages, read in the map's branch, that a reference to the entity at the instant `node` may mean in some
    /// history, the one `stage` names or else any that holds the instant, each with the histories in which it means it:
    /// where a record reads the entity's stage at an instant, those whose pick there names it (`StageMap.pick`).
    func meanings(of entity: String, stage: String?, at node: Int) -> [(key: StageKey, held: History)] {
        let stages = map.stages(meant: entity, stage: stage, at: nil)
        guard stage == nil, stages.count > 1, map.isPicked(entity) else {
            return stages.compactMap { key in holding(key, at: node).map { (key: key, held: $0) } }
        }
        
        return map.scoped {
            let (pick, agreement) = map.pick(of: entity, stage: nil, at: node)
            
            return stages.compactMap { key in
                let meant = TimeConstraint(pick.picking(key) + map.holding(key, from: node, to: node))
                let held = solutions.adding([agreement, meant].map(map.reading))
                
                return held.isEmpty ? nil : (key: key, held: holding(held))
            }
        }
    }
    
    /// Each pair of the stage's stays, read in the map's branch, that mean it alone, with the stage's other stays; the
    /// stay a place's `within` gives is of its stage.
    func pairs(of key: StageKey) -> [StayPair] {
        stays.pairs(of: key, in: map) { stay in
            stay.reference.map { meanings(of: $0).map(\.key) == [key] } ?? true
        }
    }
    
    /// The histories in which the stage, read in the map's branch, holds the instant at `node`; `nil` where none does.
    func holding(_ key: StageKey, at node: Int) -> History? {
        guard map.frames[key] != nil else { return nil }
        
        return holding(map.holding(key, from: node, to: node))
    }
    
    /// Whether a stop the event holds belongs to the stage in some history.
    func mayStop(_ key: StageKey, at event: String) -> Bool {
        guard let start = nodes[.event(event, .start)], let end = nodes[.event(event, .end)] else { return false }
        
        let held = map.branches(of: event).flatMap { map.holding(key, in: $0, from: start, to: end) }
        
        return map.stops(of: key.entity, at: event).contains { stop in
            map.stages(endedBy: stop).contains(key) && holding((map.pick(of: stop)?.picking(key) ?? []) + held) != nil
        }
    }
    
    /// Where the point of the lapse of the effect at `index` of the event lies, over the histories in which it has one:
    /// the first instant at which the stage the effect's reference to `entity` means has the personal time
    /// the lapse reads (`StageMap.lapsePoint(of:start:in:orderedWith:)`). `nil` where it has one in none; unbounded
    /// where a limit stops the reading.
    func timeRange(ofLapse event: String, effect index: Int, of entity: String, stage: String?) -> TimeRange? {
        guard let lapse = nodes[.lapse(event, effect: index)], let end = nodes[.event(event, .end)] else { return nil }
        
        let reference = reference(to: entity, stage: stage, effect: index, in: event)
        var joined: DistanceRange?
        for (key, meant) in meanings(of: reference, isHeld: false) {
            guard let point = map.lapsePoint(of: lapse, start: end, in: key, orderedWith: solutions.reads) else {
                return timeRange(within: DistanceRange(least: nil, most: nil))
            }
            
            for way in point.ways {
                let restricted = meant.solutions.holding(SolutionRestriction(way.alternatives))
                let condition = TimeConstraint(formula: way.condition)
                let held = condition.isAlways || restricted.isEmpty ? restricted : restricted.adding([condition])
                if let range = held.distance(from: 0, to: point.node) {
                    joined = joined?.joined(with: range) ?? range
                }
            }
        }
        
        return joined.map { timeRange(within: $0) }
    }
    
    /// The point's node; `nil` where it is not a point of the records.
    func node(of point: TimePoint) -> Int? {
        nodes[point]
    }
    
    /// The point of the records whose node is `node`; `nil` where none is.
    func point(of node: Int) -> TimePoint? {
        nodes.first { $0.value == node }?.key
    }
    
    /// How far the node `end` lies after the node `start`.
    func distance(fromNode start: Int, toNode end: Int) -> DistanceRange? {
        solutions.distance(from: start, to: end)
    }
    
    /// Whether the node `end` may lie no earlier than the node `start` in some history.
    func mayPrecede(_ start: Int, _ end: Int) -> Bool {
        distance(fromNode: start, toNode: end)?.most.map(\.isSatisfiable) ?? true
    }
    
    /// Whether the node `end` lies no earlier than the node `start` in every history.
    func mustPrecede(_ start: Int, _ end: Int) -> Bool {
        distance(fromNode: start, toNode: end)?.least.map { $0.value >= 0 } ?? false
    }
    
    /// Where the node lies, as `timeRange(of:)` writes a point's range.
    func timeRange(ofNode node: Int?) -> TimeRange {
        timeRange(within: node.flatMap { distance(fromNode: 0, toNode: $0) })
    }
    
    // MARK: - Private
    /// These histories as they place `nodes` alone, to be read at these and at nodes placed by them.
    private func read(at nodes: [Int]) -> History {
        holding(solutions.read(at: nodes))
    }
    
    /// These histories with the granule placed, as each of them has one placement of it.
    private func placing(_ granule: HeldGranule) -> History {
        holding(solutions.placing(granule.atoms))
    }
    
    /// How far `node` lies after `base`, from which ages are counted, in the histories in which the personal time from
    /// `origin`, `personalTime` over all of them, is not below 0; `nil` where in none. The base lies at the origin or
    /// starts the granule that holds it. So where personal time is below 0 the count is at most the first age, and the
    /// most over every history is that over these; and where one of these has the first age, it has the least.
    private func countedTime(
        _ personalTime: DistanceRange,
        at node: Int,
        from base: Int,
        origin: Int,
        _ count: AgeCount
    ) -> DistanceRange? {
        guard personalTime.most?.isSatisfiable ?? true, let whole = distance(fromNode: base, toNode: node) else {
            return nil
        }
        guard personalTime.least.map({ $0.value < 0 }) ?? true, solutions.reads(origin) else { return whole }
        guard !solutions.reaches(node, notBefore: origin, within: count.length, of: base) else {
            return DistanceRange(least: Bound(0), most: whole.most)
        }
        
        return holding([.difference(from: node, to: origin, most: Bound(0))])?
            .distance(fromNode: base, toNode: node)
    }
    
    /// Each personal origin the node may read in the stage (`StageMap.placements(at:in:)`), with the personal time
    /// there over the histories in which it reads that one, and those histories; none in which it reads it is left
    /// out. Inside a lived stretch the histories hold the course there, so the point's own origin there reads it; an
    /// entry whose origin no constraint reads may lie anywhere on it, so the course orders the point with the others
    /// alone. `nil` where the `stage_choices` limit stops the reading.
    private func personalTimes(
        of stage: StageKey,
        atNode node: Int
    ) -> [(time: DistanceRange, origin: Int, held: History)]? {
        guard let frame = map.frames[stage] else { return [] }
        guard !frame.stretches.isEmpty else {
            return distance(fromNode: frame.origin, toNode: node).map { [(time: $0, origin: frame.origin, held: self)] }
                ?? []
        }
        guard let placements = map.placements(at: node, in: stage, orderedWith: solutions.reads) else { return nil }
        
        var times: [(time: DistanceRange, origin: Int, held: History)] = []
        for placement in placements {
            let restricted = solutions.holding(SolutionRestriction(placement.alternatives))
            let condition = TimeConstraint(formula: placement.condition)
            let held = holding(condition.isAlways || restricted.isEmpty ? restricted : restricted.adding([condition]))
            if let time = held.distance(fromNode: placement.origin, toNode: node) {
                times.append((time: time, origin: placement.origin, held: held))
            }
        }
        
        return times
    }
    
    /// How far the instant that the personal time at `node`, read from `personalOrigin`, reaches from the stage's
    /// `origin` lies after `base`, `node - personalOrigin + origin - base`: the distance to a node of its own tied to
    /// the four, as no distance between two of them gives it.
    private func distance(
        after base: Int,
        reaching node: Int,
        from personalOrigin: Int,
        origin: Int
    ) -> DistanceRange? {
        let reached = table.makeNode()
        let link = DifferenceLink(
            from: node,
            to: reached,
            baseFrom: personalOrigin,
            baseTo: origin,
            range: DistanceRange(least: Bound(0), most: Bound(0))
        )
        
        return holding(solutions.placing([.link(link)])).distance(fromNode: base, toNode: reached)
    }
    
    /// The range of a node that lies `range` after node 0, as `timeRange(of:)` writes a point's range.
    private func timeRange(within range: DistanceRange?) -> TimeRange {
        let earliest = range?.least.flatMap { date(holding: $0.value) }
        let latest = range?.most.flatMap { most in
            date(holding: most.isStrict ? most.value - 1 : most.value)
        }
        
        return TimeRange(earliest: earliest, latest: latest)
    }
    
    private func date(holding instant: BigInteger) -> JSONObject? {
        reference?.date(holding: instant)
    }
}
