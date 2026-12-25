//
//  RecordParts.swift
//  Akasha
//

/// The records of two worlds, held by part: two records share one where a chain of readings every history must meet
/// joins them. Branches and calendars that start at a fixed instant join no part, as node 0 joins no component; a
/// calendar or an era that starts at a point of the histories joins the records dated by it, each of which may narrow
/// it. A claim that ranges over every entity joins none, and every change reaches it.
struct RecordParts {
    // MARK: - Property
    /// For each record, a record of its part.
    private var parents: [String: String] = [:]
    /// The calendars and the branches of either world.
    private let shared: Set<String>
    /// The records holding a proposition with a `knows` or `believes` without `entity`.
    private var ranging: Set<String> = []
    
    // MARK: - Initializer
    init(_ canons: [Canon]) {
        let records = canons.flatMap(\.records)
        shared = Set(records.filter(Self.isShared).map(\.id))
        func ids(_ isOfKind: (CanonRecord) -> Bool) -> [String] {
            Set(records.filter(isOfKind).map(\.id)).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
        }
        let events = ids { $0.event != nil }
        let entities = ids { $0.entity != nil }
        let places = ids { $0.entity?.isPlace == true }
        let routes = ids { $0.route != nil }
        let moving = Self.moving(among: records)
        let placed = moving.union(ids { $0.calendar?.eras.isEmpty == false })
        let referenceCalendar = ids { $0.calendar != nil && $0.calendar?.base == nil }.first
        
        var texts: [CodePointString: String] = [:]
        for record in records where !shared.contains(record.id) || placed.contains(record.id) {
            join(record.id, record.id)
            for reference in record.references
            where !shared.contains(reference.target) || moving.contains(reference.target) {
                join(record.id, reference.target)
            }
            join(record.id, Self.eraDates(of: record).compactMap { $0.calendar ?? referenceCalendar })
            if Self.selectsAnywhere(record) {
                join(record.id, events)
            }
            let asserted = Self.asserted(by: record).flatMap(Self.propositions)
            if asserted.contains(where: Self.ranges) {
                join(record.id, entities)
            }
            let held = asserted + Self.claims(of: record).flatMap(Self.propositions)
            for case let .text(text, nil) in held {
                if let first = texts[text] {
                    join(record.id, first)
                } else {
                    texts[text] = record.id
                }
            }
            if held.contains(where: Self.ranges) {
                ranging.insert(record.id)
            }
        }
        for canon in canons {
            let containment = PlaceContainment(canon: canon)
            for mover in containment.movers {
                join(mover, routes)
                if containment.free.contains(mover) {
                    join(mover, places)
                }
            }
        }
    }
    
    // MARK: - Public
    /// The records whose items a change of `changed` may reach: those of the parts holding them and those holding a
    /// claim that ranges over every entity; `nil` where one is a calendar or a branch, as every record reads it.
    func records(reaching changed: [String]) -> Set<String>? {
        guard changed.allSatisfy({ !shared.contains($0) }) else { return nil }
        
        let reached = Set(changed.map(root))
        
        return Set(parents.keys.filter { reached.contains(root($0)) }).union(ranging)
    }
    
    /// Whether the proposition, or one inside it, is a `knows` or `believes` without `entity`, and so reads every
    /// entity.
    static func rangesOverEntities(_ proposition: Proposition) -> Bool {
        propositions(proposition).contains(where: ranges)
    }
    
    // MARK: - Private
    private mutating func join(_ record: String, _ other: String) {
        let (one, two) = (find(record), find(other))
        if one != two {
            parents[two] = one
        }
    }
    
    private mutating func join(_ record: String, _ others: [String]) {
        for other in others {
            join(record, other)
        }
    }
    
    private mutating func find(_ record: String) -> String {
        var record = record
        if parents[record] == nil {
            parents[record] = record
        }
        while let parent = parents[record], parent != record {
            parents[record] = parents[parent] ?? parent
            record = parent
        }
        
        return record
    }
    
    private func root(_ record: String) -> String {
        var record = record
        while let parent = parents[record], parent != record {
            record = parent
        }
        
        return record
    }
    
    /// Whether the record is a calendar or a branch.
    private static func isShared(_ record: CanonRecord) -> Bool {
        switch record.form {
        case .calendar, .branch:
            return true
            
        default:
            return false
        }
    }
    
    /// The calendars whose granules lie where a point of the histories does: each but the reference calendar and those
    /// that start at a date of a calendar already fixed, counted from no era.
    private static func moving(among records: [CanonRecord]) -> Set<String> {
        let calendars = records.filter { $0.calendar != nil }
        var fixed: Set<String> = []
        func isFixed(_ record: CanonRecord) -> Bool {
            switch record.calendar?.start {
            case nil:
                return true
                
            case .anchor, .time:
                return false
                
            case let .date(date):
                return date.object["era"] == nil && date.calendar.map(fixed.contains) != false
            }
        }
        while let next = calendars.first(where: { !fixed.contains($0.id) && isFixed($0) }) {
            fixed.insert(next.id)
        }
        
        return Set(calendars.map(\.id)).subtracting(fixed)
    }
    
    /// The dates of the record that count from an era's start.
    private static func eraDates(of record: CanonRecord) -> [CalendarDate] {
        record.calendarValues.compactMap { value in
            switch value {
            case let .date(date, _, _), let .form(.at(date, _), _, _):
                return date.object["era"] == nil ? nil : date
                
            default:
                return nil
            }
        }
    }
    
    /// Whether one of the record's `learns` effects is of an event selector that names neither an entity nor a place.
    private static func selectsAnywhere(_ record: CanonRecord) -> Bool {
        (record.event?.effects ?? []).contains { effect in
            guard case let .learns(_, _, .selected(selector), _, _, _, _) = effect else { return false }
            
            return selector.entity == nil && selector.place == nil
        }
    }
    
    /// The propositions the record asserts, which every history makes hold: a statement's `holds`, and the proposition
    /// of each `learns` effect and `uses` entry.
    private static func asserted(by record: CanonRecord) -> [Proposition] {
        var asserted = record.statement.map { [$0.holds] } ?? []
        for effect in record.event?.effects ?? [] {
            if case let .learns(_, _, .proposition(proposition), _, _, _, _) = effect {
                asserted.append(proposition)
            }
        }
        for use in record.event?.uses ?? [] {
            if case let .proposition(proposition) = use.knowledge {
                asserted.append(proposition)
            }
        }
        
        return asserted
    }
    
    /// The claims of the record's `says` and `believes` effects.
    private static func claims(of record: CanonRecord) -> [Proposition] {
        (record.event?.effects ?? []).compactMap { effect in
            switch effect {
            case let .says(_, _, _, claim), let .believes(_, _, claim, _, _):
                return claim
                
            default:
                return nil
            }
        }
    }
    
    /// The proposition and each proposition inside it.
    private static func propositions(_ proposition: Proposition) -> [Proposition] {
        switch proposition {
        case let .says(_, _, inner, _),
            let .knows(_, _, .proposition(inner), _, _),
            let .believes(_, _, inner, _, _),
            let .not(inner),
            let .holdsIn(_, inner):
            return [proposition] + propositions(inner)
            
        default:
            return [proposition]
        }
    }
    
    /// Whether the proposition is a `knows` or `believes` without `entity`, which reads every entity.
    private static func ranges(_ proposition: Proposition) -> Bool {
        switch proposition {
        case .knows(nil, _, _, _, _), .believes(nil, _, _, _, _):
            return true
            
        default:
            return false
        }
    }
}
