//
//  CanonValidator.swift
//  Akasha
//

// The record types' stages (AKASHA-2, AKASHA-3, AKASHA-4, AKASHA-5, AKASHA-8, AKASHA-9): the shape stage reads
// each record into its type's form and holds what the forms bound across records, the reference stage holds every
// id a record refers to, the time stage places the points, and the checks stage runs the `travel` check over the
// histories (AKASHA-4, Checks). It stands apart from the canon and the time modules, as it runs both.
struct CanonValidator: RecordValidator {
    // MARK: - Property
    // MARK: - Initializer
    init() {}
    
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
    
    func time(_ canon: Canon) throws(StageRefusal<TimeReason>) -> History {
        try TimeStage(canon: canon).history()
    }
    
    func check(_ history: History) throws(StageRefusal<CheckReason>) {
        let reasons = TravelCheck(history: history).reasons()
        guard reasons.isEmpty else { throw StageRefusal(reasons: reasons) }
    }
    
    // MARK: - Public
    // MARK: - Private
}
