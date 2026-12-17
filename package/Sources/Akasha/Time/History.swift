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
    /// How the reference calendar counts ages; `nil` where they are not counted (see `TimeFormReader.ageCount`).
    private let ageCount: AgeCount?
    /// Whether the world holds a reference calendar, without which no age is counted.
    private let hasReferenceCalendar: Bool
    /// By personal origin, the node of the base ages are counted from, where the reference calendar has `age`.
    private let ageBases: [Int: Int]
    
    /// Every point of the records, in no order.
    var points: [TimePoint] {
        Array(nodes.keys)
    }
    
    // MARK: - Initializer
    init(
        solutions: Solutions,
        nodes: [TimePoint: Int],
        reference: CalendarGrid?,
        map: StageMap,
        stays: StayTable,
        travel: TravelTime,
        ageCount: AgeCount?,
        hasReferenceCalendar: Bool,
        ageBases: [Int: Int]
    ) {
        self.map = map
        self.stays = stays
        self.travel = travel
        self.solutions = solutions
        self.nodes = nodes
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
            reference: reference,
            map: map,
            stays: stays,
            travel: travel,
            ageCount: ageCount,
            hasReferenceCalendar: hasReferenceCalendar,
            ageBases: ageBases
        )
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
        for (personalTime, personalOrigin, held) in times {
            guard hasReferenceCalendar else {
                joined = AgeRange(uncountedAt: personalTime).map { joined?.joined(with: $0) ?? $0 } ?? joined
                continue
            }
            guard let ageCount else { return nil }
            
            let base = ageCount.granularity == nil ? origin : ageBases[origin]
            guard let base else { return nil }
            
            // From another origin than the stage's, the instant the personal time would reach from the stage's
            // origin lies the personal time after it, so its distance after the base is that less the base's after
            // the origin, read as two ranges.
            let counted: DistanceRange?
            if personalOrigin == origin {
                counted = held.distance(fromNode: base, toNode: node)
            } else if base == origin {
                counted = personalTime
            } else {
                counted = held.distance(fromNode: origin, toNode: base).map { personalTime.subtracting($0) }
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
    
    /// Where the lapse of the effect at `index` of the event lies, over the histories in which it has a point: in which
    /// a stage the effect's reference to `entity` may mean holds both the event's end and it. `nil` where it has one in
    /// none.
    func timeRange(ofLapse event: String, effect index: Int, of entity: String, stage: String?) -> TimeRange? {
        guard let lapse = lapse(event, effect: index, of: entity, stage: stage) else { return nil }
        
        let held = holding(solutions.holding(SolutionRestriction(lapse.alternatives)))
        guard let range = held.distance(fromNode: 0, toNode: lapse.node) else { return nil }
        
        return held.timeRange(within: range)
    }
    
    /// The node of the lapse of the effect at `index` of the event, and where it has a point: one alternative for each
    /// stage the effect's reference to `entity` may mean, holding both the event's end and the node. `nil` where
    /// either is not a point of the records.
    func lapse(
        _ event: String,
        effect index: Int,
        of entity: String,
        stage: String?
    ) -> (node: Int, alternatives: [[TimeAtom]])? {
        guard let node = nodes[.lapse(event, effect: index)], let end = nodes[.event(event, .end)] else { return nil }
        
        let stages = map.stages(meant: entity, stage: stage, at: event)
        
        return (node: node, alternatives: stages.map { map.holding($0, from: end, to: node) })
    }
    
    /// Whether the stage, read in the map's branch, may hold the instants from the node `from` to the node `to` in
    /// some history, as `mayFollow` tells it; a stage not in the branch holds none.
    func mayHold(_ key: StageKey, from: Int, to: Int) -> Bool {
        guard let frame = map.frames[key] else { return false }
        
        let isAfterStart = frame.start.map { mayFollow(fromNode: $0, toNode: from) } ?? true
        let isBeforeStop = frame.stop.map { mayFollow(fromNode: to, toNode: $0) } ?? true
        
        return isAfterStart && isBeforeStop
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
    /// Each personal origin the node may read in the stage (`StageMap.placements(at:in:)`), with the personal time
    /// there over the histories in which it reads that one, and those histories; none in which it reads it is left
    /// out. Inside a lived stretch it is the distance from the point's own origin there, within the personal times at
    /// the stretch's start and end. `nil` where the `stage_choices` limit stops the reading.
    private func personalTimes(
        of stage: StageKey,
        atNode node: Int
    ) -> [(time: DistanceRange, origin: Int?, held: History)]? {
        guard let frame = map.frames[stage] else { return [] }
        guard !frame.stretches.isEmpty else {
            return distance(fromNode: frame.origin, toNode: node).map { [(time: $0, origin: frame.origin, held: self)] }
                ?? []
        }
        guard let placements = map.placements(at: node, in: stage) else { return nil }
        
        var times: [(time: DistanceRange, origin: Int?, held: History)] = []
        for placement in placements {
            let held = holding(solutions.holding(SolutionRestriction(placement.alternatives)))
            guard let stretch = placement.stretch else {
                if let origin = placement.origin, let time = held.distance(fromNode: origin, toNode: node) {
                    times.append((time: time, origin: origin, held: held))
                }
                continue
            }
            guard
                let start = held.distance(fromNode: stretch.before, toNode: stretch.stretch.start),
                let end = held.distance(fromNode: stretch.after, toNode: stretch.stretch.end)
            else {
                continue
            }
            
            let hull = DistanceRange(least: start.least, most: end.most)
            let own = placement.origin.flatMap { held.distance(fromNode: $0, toNode: node) }
            times.append((time: own.map { Self.narrower(hull, $0) } ?? hull, origin: placement.origin, held: held))
        }
        
        return times
    }
    
    /// The tighter bound of the two on each side.
    private static func narrower(_ first: DistanceRange, _ second: DistanceRange) -> DistanceRange {
        func greater(_ one: Bound?, _ other: Bound?) -> Bound? {
            guard let one, let other else { return one ?? other }
            
            return one.value != other.value ? (one.value > other.value ? one : other) : (one.isStrict ? one : other)
        }
        func lesser(_ one: Bound?, _ other: Bound?) -> Bound? {
            guard let one, let other else { return one ?? other }
            
            return one.value != other.value ? (one.value < other.value ? one : other) : (one.isStrict ? one : other)
        }
        
        return DistanceRange(least: greater(first.least, second.least), most: lesser(first.most, second.most))
    }
    
    /// The range of a node that lies `range` after node 0, as `timeRange(of:)` writes a point's range.
    private func timeRange(within range: DistanceRange?) -> TimeRange {
        let earliest = range?.least.flatMap { date(holding: $0.value) }
        let latest = range?.most.flatMap { most in
            date(holding: most.isStrict && most.value > Int.min ? most.value - 1 : most.value)
        }
        
        return TimeRange(earliest: earliest, latest: latest)
    }
    
    private func date(holding instant: Int) -> JSONObject? {
        try? reference?.date(holding: instant)
    }
}
