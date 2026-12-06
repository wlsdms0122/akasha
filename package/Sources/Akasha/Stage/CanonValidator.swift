//
//  CanonValidator.swift
//  Akasha
//

/// The record types' stages (AKASHA-2, AKASHA-3, AKASHA-4, AKASHA-5, AKASHA-8, AKASHA-9, AKASHA-11): the shape stage
/// reads each record into its type's form and holds what the forms bound across records, the reference stage holds
/// every id a record refers to, the time stage places the points, and the checks stage runs the `travel` check over the
/// histories (AKASHA-11, Checks). It stands apart from the canon and the time modules, as it runs both, and reads the
/// impact of a batch from the histories of the worlds before and after it (AKASHA-1, Acceptance).
struct CanonValidator: RecordValidator {
    // MARK: - Property
    /// The branches each search for a history visits before it stops (AKASHA-10, Search limit).
    private let visitLimit: Int
    
    // MARK: - Initializer
    init(visitLimit: Int = TimeNetwork.visitLimit) {
        self.visitLimit = visitLimit
    }
    
    // MARK: - Lifecycle
    func shape(_ copy: WorldCopy) throws(StageRefusal<ShapeReason>) -> Canon {
        var reasons: [ShapeReason] = []
        var records: [CanonRecord] = []
        for record in copy.records {
            let reader = FormReader()
            let form = RecordForm(record, reader: reader)
            reasons += reader.problems.map { $0.reason(about: record.id, in: copy) }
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
        reasons += CalendarConformance(canon: canon).reasons(copy: copy)
        guard reasons.isEmpty else { throw StageRefusal(reasons: reasons) }
        
        return canon
    }
    
    func reference(_ canon: Canon) throws(StageRefusal<ReferenceReason>) {
        let reasons = canon.records.flatMap { record in
            record.references.compactMap { $0.reason(of: record.id, in: canon) }
        }
        guard reasons.isEmpty else { throw StageRefusal(reasons: reasons) }
    }
    
    func time(_ canon: Canon) throws(StageRefusal<TimeReason>) -> WorldHistory {
        let stage = TimeStage(canon: canon, visitLimit: visitLimit)
        
        return WorldHistory(
            canon: canon,
            history: try stage.history(),
            supervaluation: stage.supervaluation(),
            visitLimit: visitLimit
        )
    }
    
    func check(_ history: WorldHistory) throws(StageRefusal<CheckReason>) {
        let reasons = TravelCheck(history: history.history).reasons()
        guard reasons.isEmpty else { throw StageRefusal(reasons: reasons) }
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
        before: WorldHistory?,
        after: WorldHistory
    ) -> Impact {
        ImpactReader(before: before, after: after, puts: puts).impact(of: changes)
    }
    
    // MARK: - Public
    // MARK: - Private
}
