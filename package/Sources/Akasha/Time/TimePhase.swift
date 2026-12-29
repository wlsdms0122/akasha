//
//  TimePhase.swift
//  Akasha
//

/// The time phase: one placement meets the constraints of every branch at once. Where the search over every record
/// stops at its limit, the phase refuses only where it proves no history: with the set the deletion filter leaves
/// within the first of the doubling prefixes of the records that is left with none, as fewer records allow more
/// histories, never fewer. Where none is, it accepts.
struct TimePhase {
    // MARK: - Property
    /// The parts of the `visits` limit the searches of a batch and of each branch of it take turns under.
    private static let shares = [256, 64, 16, 4]
    
    private let table: PointTable
    /// In ascending code point order of their ids, as the canon holds them.
    let records: [RecordTime]
    /// By record id, written in a world with branches only.
    private let branches: [String: [String]]
    /// By record id, each statement with its `holds` as it writes it.
    private let statements: [String: (statement: Statement, holds: JSONValue)]
    let reference: CalendarGrid?
    private let map: StageMap
    private let stays: StayTable
    private let travel: TravelTime
    private let reader: RecordTimeReader
    /// How the reference calendar counts ages, which `History` counts them as.
    private let ageCount: AgeCount?
    private let hasReferenceCalendar: Bool
    /// By personal origin, the node of the base ages are counted from in the reference calendar, where it has `age`.
    private let ageBases: [Int: Int]
    /// The atoms that place `ageBases`, which hold in every placement of the records.
    private let ageDefinitions: [TimeAtom]
    
    /// Every record's constraints.
    var constraints: [TimeConstraint] {
        records.flatMap(\.closed)
    }
    
    /// Each pair of stays at two places that may be of one stage, in each branch: every pair `History.pairs(of:)` gives
    /// over any of the records' histories, as a stay it leaves out is of another stage in some of them.
    var pairs: [(pair: StayPair, key: StageKey, branch: String?)] {
        map.branches.flatMap { branch in
            let map = map.reading(in: branch)
            
            return stays.entities.flatMap { entity in
                map.stages(meant: entity, stage: nil, at: nil).flatMap { key in
                    stays.pairs(of: key, in: map).filter { $0.first.place != $0.second.place }.map { pair in
                        (pair: pair, key: key, branch: branch)
                    }
                }
            }
        }
    }
    
    // MARK: - Initializer
    /// With `released`, the constraints its own event's `time`, `duration` and `end` put on that point are left out.
    init(canon: Canon, released: TimePoint? = nil) {
        let table = PointTable()
        let calendars = canon.records.compactMap { record in record.calendar.map { (record.id, $0) } }
        let referenceID = calendars.first { $0.1.base == nil }?.0
        // The length of one granule of a calendar's last unit in granules of the reference calendar's last unit,
        // through each `base` to it.
        func tick(of id: String) -> BigInteger? {
            guard let calendar = canon.record(id)?.calendar else { return nil }
            guard let base = calendar.base else { return 1 }
            guard
                let length = canon.record(base.calendar)?.calendar?.lengths(of: base.unit)?.lowerBound,
                let scale = tick(of: base.calendar)
            else {
                return nil
            }
            
            return length * scale * BigInteger(base.count)
        }
        
        var grids: [String: CalendarGrid] = [:]
        for (id, calendar) in calendars {
            guard let tick = tick(of: id) else { continue }
            
            grids[id] = CalendarGrid(calendar: calendar, tick: tick)
        }
        // The calendar whose start a calendar's start lies a fixed distance past, through each start that is a date: a
        // date's granule starts a fixed distance past its calendar's start, and the start is placed there exactly.
        func root(of id: String, visited: Set<String>) -> (calendar: String, offset: BigInteger)? {
            guard !visited.contains(id) else { return nil }
            guard case let .date(date) = canon.record(id)?.calendar?.start else { return (calendar: id, offset: 0) }
            guard
                let calendar = date.calendar ?? referenceID,
                let grid = grids[calendar],
                let base = root(of: calendar, visited: visited.union([id]))
            else {
                return nil
            }
            
            let positions = grid.positions(of: date).compactMap { $0 }
            
            return (calendar: base.calendar, offset: base.offset + grid.instant(grid.start(of: positions)))
        }
        var frames: [String: CalendarFrame] = [:]
        for (id, grid) in grids {
            frames[id] = CalendarFrame(
                grid: grid,
                origin: id == referenceID ? 0 : table.node(.calendar(id, era: nil)),
                root: root(of: id, visited: []) ?? (calendar: id, offset: 0)
            )
        }
        let stages = StageMap(canon: canon, table: table)
        let formReader = TimeFormReader(
            table: table,
            frames: frames,
            reference: referenceID,
            stops: stages.pickedStops
        )
        let containment = PlaceContainment(canon: canon)
        let stays = StayTable(canon: canon, table: table, map: stages, containment: containment)
        let travel = TravelTime(canon: canon, containment: containment, reader: formReader)
        let movers = containment.free.subtracting(containment.loose)
        let reader = RecordTimeReader(
            canon: canon,
            table: table,
            reader: formReader,
            map: stages,
            choices: ChoiceTable(canon: canon, map: stages, table: table, movers: movers),
            stays: stays,
            travel: travel,
            containment: containment,
            released: released
        )
        // In a world with branches, the branches each record holds in, in ascending code point order.
        var branches: [String: [String]] = [:]
        if !canon.branches.isEmpty {
            for record in canon.records {
                let held = record.event?.branches ?? record.statement?.branches ?? record.recurrence?.branches
                    ?? canon.branches
                branches[record.id] = held.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            }
        }
        
        self.table = table
        self.records = reader.read(canon.records).filter { !$0.constraints.isEmpty }
        self.branches = branches
        var statements: [String: (statement: Statement, holds: JSONValue)] = [:]
        for record in canon.records {
            if let statement = record.statement, let holds = record.object["holds"] {
                statements[record.id] = (statement: statement, holds: holds)
            }
        }
        self.statements = statements
        self.reference = referenceID.flatMap { frames[$0]?.grid }
        self.map = stages
        self.stays = stays
        self.travel = travel
        self.reader = reader
        let ageCount = formReader.ageCount(in: nil)
        let bases = ageCount.map { Self.ageBases(of: stages, counted: $0, reader: formReader) } ?? [:]
        self.ageCount = ageCount
        self.hasReferenceCalendar = referenceID != nil
        self.ageBases = bases.mapValues(\.start)
        self.ageDefinitions = bases.keys.sorted().flatMap { bases[$0]?.atoms ?? [] }
    }
    
    // MARK: - Public
    func history() throws(PhaseRefusal<TimeReason>) -> History {
        // The bases ages are counted from are placed in the histories alone, as they hold wherever the records do.
        let bases = ageDefinitions.isEmpty ? [] : [TimeConstraint(ageDefinitions)]
        let whole = TimeNetwork(nodeCount: table.count, constraints: constraints + bases)
        let (solutions, outcome) = whole.searched()
        switch outcome {
        case .found, .unconfirmed:
            return history(of: solutions)
            
        case .empty:
            throw refusal(of: minimalConflict(of: reader.closing(records)))
            
        case .stopped:
            guard whole.outcome == .stopped, let prefix = conflictingPrefix() else { return history(of: solutions) }
            
            throw refusal(of: minimalConflict(of: prefix))
        }
    }
    
    /// The truth of propositions across the histories the records allow. Where they allow none, it is `undecided`.
    func supervaluation() -> Supervaluation {
        Supervaluation(table: table, reader: reader, records: records)
    }
    
    /// The network of every record's constraints.
    func network() -> TimeNetwork {
        network(of: records)
    }
    
    /// The network of every record's constraints, to add those of a question to, with the readings the records leave
    /// open for it (`DeferredReadings`).
    func openNetwork() -> TimeNetwork {
        TimeNetwork(nodeCount: table.count, constraints: records.flatMap(\.constraints))
    }
    
    /// The point's node; `nil` where no record places it.
    func node(of point: TimePoint) -> Int? {
        table.nodes[point]
    }
    
    /// The histories `solutions` hold. Its ages, where the reference calendar has `age`, are read from bases that only
    /// `history()`'s solutions place.
    func history(of solutions: Solutions) -> History {
        History(
            solutions: solutions,
            nodes: table.nodes,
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
    
    // MARK: - Private
    /// The limits of the work running now, with one part in `share` of the visits.
    private static func limits(to share: Int) -> ResourceLimits {
        let limits = ResourceLimits.current
        
        return limits.lowering(.visits, to: limits[.visits] / share)
    }
    
    /// By personal origin, the granule ages are counted from in each reading of each stage, where `count` has a unit
    /// (`AgeCount`); none where it has none.
    private static func ageBases(
        of map: StageMap,
        counted count: AgeCount,
        reader: TimeFormReader
    ) -> [Int: HeldGranule] {
        let origins = Set(map.branches.flatMap { map.reading(in: $0).frames.values.map(\.origin) })
        var bases: [Int: HeldGranule] = [:]
        for origin in origins.sorted() {
            bases[origin] = reader.ageBase(of: origin, counted: count)
        }
        
        return bases
    }
    
    private func refusal(of conflict: [RecordTime]) -> PhaseRefusal<TimeReason> {
        let reasons = conflict.indices.map { index in
            let rest = conflict.indices.filter { $0 != index }.map { conflict[$0] }
            let history = history(of: network(of: rest).unlistedSolutions())
            let record = conflict[index]
            let points = record.points.map { PointRange(point: $0, allows: history.timeRange(of: $0)) }
            
            return TimeReason(
                id: record.id,
                branches: branches[record.id],
                constraints: record.constrainingValues,
                points: points,
                fluents: fluents(of: record)
            )
        }
        
        return PhaseRefusal(reasons: reasons)
    }
    
    /// For a statement, what the records but it give each fluent its proposition reads. `nil` for any other record.
    private func fluents(of record: RecordTime) -> [FluentReading]? {
        guard let (statement, holds) = statements[record.id] else { return nil }
        
        let others = records.filter { $0.id != record.id }.flatMap(\.constraints)
        let lastChanges = LastChangeReader(reader: reader) { added in
            let constraints = others + added + reader.deferredConstraints()
            
            return TimeNetwork(nodeCount: table.count, constraints: constraints).hasHistory
        }
        
        return reader.scoped(settledBy: nil) {
            lastChanges.readings(
                of: statement.holds,
                written: holds,
                in: reader.branches.filter { statement.holds(in: $0) }
            )
        }
    }
    
    /// The first of the prefixes of the records, each twice as long as the one before, that allows no history, or all
    /// the records where what they give in one branch allows none: the search over all of them stopped.
    private func conflictingPrefix() -> [RecordTime]? {
        let records = reader.closing(records)
        var count = 1
        while count < records.count {
            let prefix = Array(records[..<count])
            if !mayHaveHistory(prefix) {
                return prefix
            }
            count *= 2
        }
        
        let parts = networksInEachBranch(of: records)
        let isRefuted = Self.shares.contains { isRefuted(inOneOf: parts, under: Self.limits(to: $0)) }
        
        return isRefuted ? records : nil
    }
    
    /// The set a deletion filter leaves of `records`, which allow no history. The filter keeps a record exactly where
    /// the records it kept before it and those after it allow a history, so the next one it keeps is found by halving
    /// the records left, as the more records, the fewer histories. A search stopped at its limit counts as a history,
    /// so the set always allows none.
    private func minimalConflict(of records: [RecordTime]) -> [RecordTime] {
        var kept: [RecordTime] = []
        // The kept records and the records from `start` on allow no history.
        var start = records.startIndex
        while start < records.endIndex, mayHaveHistory(kept) {
            // The kept records and those from `low` on allow no history; those from `high` on allow one.
            var low = start
            var high = records.endIndex
            while high - low > 1 {
                let middle = low + (high - low) / 2
                if mayHaveHistory(kept + records[middle...]) {
                    high = middle
                } else {
                    low = middle
                }
            }
            kept.append(records[low])
            start = low + 1
        }
        
        return kept
    }
    
    /// Whether the records may allow a history, a search stopped at its limit counting as one. What they give in one
    /// branch is a part of all they give, so where it allows none, that does not either, and it leaves out the choices
    /// the other branches multiply its own by. Which of them is decided soonest is not known, so each is searched under
    /// a growing share of the limit.
    private func mayHaveHistory(_ records: [RecordTime]) -> Bool {
        let whole = network(of: records)
        let parts = networksInEachBranch(of: records)
        for share in parts.isEmpty ? [] : Self.shares {
            let limits = Self.limits(to: share)
            guard ResourceLimits.$current.withValue(limits, operation: { whole.hasHistory }) else { return false }
            guard limits.reached.contains(.visits) else {
                ResourceLimits.current.record(limits.reached)
                
                return true
            }
            guard !isRefuted(inOneOf: parts, under: limits) else { return false }
        }
        
        return ResourceLimits.current.disregarding(where: { !$0 }) { whole.hasHistory }
    }
    
    /// What the records give in each branch alone, where they give something in more than one. No limit it stops at
    /// counts: what one of them refutes is refuted, and what none does all the records decide.
    private func networksInEachBranch(of records: [RecordTime]) -> [TimeNetwork] {
        let branches = Set(records.flatMap(\.branches))
        
        guard branches.count > 1 else { return [] }
        
        return ResourceLimits.current.disregarding(where: { _ in true }) {
            branches.sorted().map { branch in
                let invariants = leftOut(of: records).flatMap { $0.invariants(in: branch) }
                
                return TimeNetwork(
                    nodeCount: table.count,
                    constraints: records.flatMap { $0.closed(in: branch) } + invariants
                )
            }
        }
    }
    
    /// Whether one of the networks is left with no history by a search under `limits`.
    private func isRefuted(inOneOf networks: [TimeNetwork], under limits: ResourceLimits) -> Bool {
        ResourceLimits.$current.withValue(limits) { networks.contains { !$0.hasHistory } }
    }
    
    /// The network of some of the records' constraints, with the invariants of the others.
    private func network(of records: [RecordTime]) -> TimeNetwork {
        let invariants = leftOut(of: records).flatMap(\.invariants)
        
        return TimeNetwork(nodeCount: table.count, constraints: records.flatMap(\.closed) + invariants)
    }
    
    /// The records not among `records`.
    private func leftOut(of records: [RecordTime]) -> [RecordTime] {
        let ids = Set(records.map(\.id))
        
        return self.records.filter { !ids.contains($0.id) }
    }
}
