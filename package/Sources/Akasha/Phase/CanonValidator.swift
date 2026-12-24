//
//  CanonValidator.swift
//  Akasha
//

/// The record types' phases: the shape phase reads each record into its type's form and holds what the forms bound
/// across records, the reference phase holds every id a record refers to, the time phase places the points, and the
/// checks phase runs the `travel` check over the histories. It stands apart from the canon and the time modules, as it
/// runs both, and reads the impact of a batch from the histories of the worlds before and after it.
struct CanonValidator: RecordValidator {
    // MARK: - Property
    // MARK: - Initializer
    init() {}
    
    // MARK: - Lifecycle
    func shape(_ copy: WorldCopy) throws(PhaseRefusal<ShapeReason>) -> Canon {
        var reasons: [ShapeReason] = []
        var records: [CanonRecord] = []
        // The dates, spans and time forms of every record, whether or not the rest of it reads.
        var values: [(place: RecordPlace, values: [CalendarValue])] = []
        for (object, operation) in copy.unplaced {
            let reader = FormReader()
            _ = RecordForm(object, reader: reader)
            reasons += reader.problems.map { $0.reason(at: .operation(operation), in: copy) }
            values.append((place: .operation(operation), values: reader.calendarValues))
        }
        for record in copy.records {
            let reader = FormReader()
            let form = RecordForm(record.object, reader: reader)
            reasons += reader.problems.map { $0.reason(at: .copy(id: record.id), in: copy) }
            values.append((place: .copy(id: record.id), values: reader.calendarValues))
            if let form {
                let canonRecord = CanonRecord(
                    id: record.id,
                    form: form,
                    references: reader.references,
                    calendarValues: reader.calendarValues,
                    object: record.object
                )
                records.append(canonRecord)
            }
        }
        
        let branches = copy.records.filter { $0.type == "branch" }.map(\.id)
        let canon = Canon(records: records, branches: branches)
        reasons += StageCounter().reasons(in: canon, copy: copy)
        reasons += PlaceNesting().reasons(in: canon, copy: copy)
        reasons += CalendarConformance(canon: canon, copy: copy).reasons(of: values, copy: copy)
        guard reasons.isEmpty else { throw PhaseRefusal(reasons: reasons) }
        
        return canon
    }
    
    func reference(_ canon: Canon) throws(PhaseRefusal<ReferenceReason>) {
        let reasons = canon.records.flatMap { record in
            record.references.compactMap { $0.reason(of: record.id, in: canon) }
        }
        guard reasons.isEmpty else { throw PhaseRefusal(reasons: reasons) }
    }
    
    func time(_ canon: Canon) throws(PhaseRefusal<TimeReason>) -> WorldHistory {
        let world = WorldHistory(canon: canon)
        try world.find()
        
        return world
    }
    
    func stored(_ canon: Canon) -> WorldHistory {
        WorldHistory(canon: canon)
    }
    
    func check(_ history: WorldHistory) throws(PhaseRefusal<CheckReason>) {
        let reasons = TravelCheck(history: history.history) { history.supervaluation }.reasons()
        guard reasons.isEmpty else { throw PhaseRefusal(reasons: reasons) }
    }
    
    func history(of world: WorldCopy) -> WorldHistory? {
        do {
            let canon = try shape(world)
            try reference(canon)
            let history = try time(canon)
            try check(history)
            
            return history
        } catch {
            return nil
        }
    }
    
    func impact(
        of changes: [RecordChange],
        puts: Set<String>,
        before: @escaping () -> WorldHistory?,
        after: WorldHistory
    ) -> Impact {
        ImpactReader(before: before, after: after, puts: puts).impact(of: changes)
    }
    
    // MARK: - Public
    // MARK: - Private
}
