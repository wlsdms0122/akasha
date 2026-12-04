//
//  TimeStage.swift
//  Akasha
//

// The time stage (AKASHA-1, Validation): the records allow at least one history (AKASHA-8). Where they allow none,
// the refusal names a minimal conflicting set, found by a deletion filter over the records that make a time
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
    // Each record in turn is dropped where the rest still allow no history; what is left is the set.
    private func minimalConflict() -> [RecordTime] {
        var kept = records
        for record in records {
            guard let index = kept.firstIndex(where: { $0.id.utf8.elementsEqual(record.id.utf8) }) else { continue }
            
            var trial = kept
            trial.remove(at: index)
            if !network(of: trial).hasHistory {
                kept = trial
            }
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
