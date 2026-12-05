//
//  TimeStage.swift
//  Akasha
//

// The time stage (AKASHA-1, Validation): the records allow at least one history (AKASHA-8). Where they allow none,
// the refusal names a minimal conflicting set, the one a deletion filter leaves over the records that make a time
// constraint in ascending code point order of their ids, and gives for each of its records the range the rest of the
// set allows each point the record's constraints place. In a world with branches one placement meets the constraints of
// every branch at once, and a reason lists the branches its record holds in (AKASHA-9, Checking).
struct TimeStage {
    // MARK: - Property
    private let table: PointTable
    // In ascending code point order of their ids, as the canon holds them.
    private let records: [RecordTime]
    // By record id, written in a world with branches only.
    private let branches: [String: [String]]
    private let reference: CalendarGrid?
    private let map: StageMap
    private let stays: StayTable
    private let travel: TravelTime
    private let reader: RecordTimeReader
    // L of an age in the reference calendar, which `History` counts ages in.
    private let ageLength: Int?
    
    // MARK: - Initializer
    init(canon: Canon) {
        let table = PointTable()
        let calendars = canon.records.compactMap { record in record.calendar.map { (record.id, $0) } }
        let referenceID = calendars.first { $0.1.base == nil }?.0
        // The length of one granule of a calendar's last unit in granules of the reference calendar's last unit,
        // through each `base` to it; `nil` past `Int`'s range.
        func tick(of id: String) -> Int? {
            guard let calendar = canon.record(id)?.calendar else { return nil }
            guard let base = calendar.base else { return 1 }
            guard
                let length = canon.record(base.calendar)?.calendar?.lengths(of: base.unit)?.lowerBound,
                let scale = tick(of: base.calendar)
            else {
                return nil
            }
            
            let unitScale = length.multipliedReportingOverflow(by: scale)
            let product = unitScale.partialValue.multipliedReportingOverflow(by: base.count)
            guard !unitScale.overflow, !product.overflow else { return nil }
            
            return product.partialValue
        }
        
        var frames: [String: CalendarFrame] = [:]
        for (id, calendar) in calendars {
            guard
                let tick = tick(of: id),
                let grid = CalendarGrid(calendar: calendar, tick: tick)
            else {
                continue
            }
            
            frames[id] = CalendarFrame(grid: grid, origin: id == referenceID ? 0 : table.node(.calendar(id, era: nil)))
        }
        let formReader = TimeFormReader(table: table, frames: frames, reference: referenceID)
        let stages = StageMap(canon: canon, table: table)
        let containment = PlaceContainment(canon: canon)
        let stays = StayTable(canon: canon, table: table)
        let travel = TravelTime(canon: canon, containment: containment, reader: formReader)
        let reader = RecordTimeReader(
            canon: canon,
            table: table,
            reader: formReader,
            map: stages,
            choices: ChoiceTable(canon: canon, map: stages, table: table),
            stays: stays,
            travel: travel,
            containment: containment
        )
        // In a world with branches, the branches each record holds in, in ascending code point order.
        var branches: [String: [String]] = [:]
        if !canon.branches.isEmpty {
            for record in canon.records {
                let held = record.event?.branches ?? record.statement?.branches ?? canon.branches
                branches[record.id] = held.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            }
        }
        
        self.table = table
        self.records = canon.records.compactMap { reader.read($0) }.filter { !$0.constraints.isEmpty }
        self.branches = branches
        self.reference = referenceID.flatMap { frames[$0]?.grid }
        self.map = stages
        self.stays = stays
        self.travel = travel
        self.reader = reader
        self.ageLength = try? formReader.ageLength(in: nil)
    }
    
    // MARK: - Public
    func history() throws(StageRefusal<TimeReason>) -> History {
        let solutions = network(of: records).solutions()
        guard solutions.isEmpty else { return history(of: solutions) }
        
        let conflict = minimalConflict()
        let reasons = conflict.indices.map { index in
            let rest = conflict.indices.filter { $0 != index }.map { conflict[$0] }
            let history = history(of: network(of: rest).solutions())
            let record = conflict[index]
            let points = record.points.map { PointRange(point: $0, allows: history.timeRange(of: $0)) }
            
            return TimeReason(id: record.id, branches: branches[record.id], says: record.says, points: points)
        }
        throw StageRefusal(reasons: reasons)
    }
    
    // The truth of propositions across the histories the records allow. Where they allow none, it is `open`.
    func supervaluation() -> Supervaluation {
        Supervaluation(table: table, reader: reader, constraints: records.flatMap(\.constraints))
    }
    
    // MARK: - Private
    // The set a deletion filter leaves, which drops each record in turn where the rest still allow no history. The
    // filter keeps a record exactly where the records it kept before it and those after it allow a history; so the
    // next record it keeps is the last from which the kept records and the records from it on allow none, as the
    // more records, the fewer histories. That record is found by halving the records left, and the filter ends where
    // the kept records alone allow none. A search cut at its limit counts as a history, so the set always allows none.
    private func minimalConflict() -> [RecordTime] {
        var kept: [RecordTime] = []
        // The kept records and the records from `start` on allow no history.
        var start = records.startIndex
        while start < records.endIndex, network(of: kept).hasHistory {
            // The kept records and those from `low` on allow no history; those from `high` on allow one.
            var low = start
            var high = records.endIndex
            while high - low > 1 {
                let middle = low + (high - low) / 2
                if network(of: kept + records[middle...]).hasHistory {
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
    
    private func network(of records: [RecordTime]) -> TimeNetwork {
        TimeNetwork(nodeCount: table.count, constraints: records.flatMap(\.constraints))
    }
    
    private func history(of solutions: [DistanceMatrix]) -> History {
        History(
            solutions: solutions,
            nodes: table.nodes,
            reference: reference,
            map: map,
            stays: stays,
            travel: travel,
            ageLength: ageLength
        )
    }
}
