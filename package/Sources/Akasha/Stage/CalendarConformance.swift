//
//  CalendarConformance.swift
//  Akasha
//

/// Holds what AKASHA-3 bounds across records at the shape stage: at most one reference calendar, and one where a
/// record needs it; each `base` naming a unit of one length and forming no cycle between calendars; and every date,
/// span and part list to its calendar where that calendar is in the copy and passes the stage itself (AKASHA-1,
/// Validation). A calendar passes it itself when it reads into its form and its `base` holds; the dates its own
/// `start` and eras hold do not decide it, so that two calendars may start from each other's dates.
struct CalendarConformance {
    // MARK: - Property
    private let canon: Canon
    /// The calendars without `base`, of which a world holds at most one.
    private let referenceCalendars: [String]
    
    /// The calendar a date, a span or a part list without `calendar` is of, where the world holds one.
    private var reference: String? {
        referenceCalendars.count == 1 ? referenceCalendars.first : nil
    }
    
    // MARK: - Initializer
    init(canon: Canon) {
        self.canon = canon
        self.referenceCalendars = canon.records.filter { $0.calendar != nil && $0.calendar?.base == nil }.map(\.id)
    }
    
    // MARK: - Public
    func reasons(copy: WorldCopy) -> [ShapeReason] {
        var reasons: [ShapeReason] = []
        if referenceCalendars.isEmpty {
            // One reason for each record that needs the reference calendar, at the first value that needs it in
            // ascending code point order of pointers (AKASHA-3, The calendar record).
            for record in canon.records {
                let pointers = record.calendarValues.flatMap(\.calendarPointers).map(\.text)
                guard let first = pointers.min(by: { $0.utf8.lexicographicallyPrecedes($1.utf8) }) else { continue }
                
                reasons.append(copy.reason(about: record.id, field: first, problem: .count))
            }
        } else if referenceCalendars.count > 1 {
            reasons += referenceCalendars.map { copy.reason(about: $0, field: "", problem: .count) }
        }
        for record in canon.records {
            let reader = FormReader()
            if let problem = baseProblem(of: record.id) {
                reader.report(problem.problem, at: problem.pointer)
            }
            for value in record.calendarValues {
                hold(value, reader: reader)
            }
            reasons += reader.problems.map { $0.reason(about: record.id, in: copy) }
        }
        
        return reasons
    }
    
    /// Holds values read outside the copy, as a question's input, to their calendars, reporting into `reader`. In a
    /// world without a reference calendar, each value that needs one is not of its form (AKASHA-6, Answers).
    func hold(_ values: [CalendarValue], reader: FormReader) {
        guard !referenceCalendars.isEmpty else {
            for pointer in values.flatMap(\.calendarPointers) {
                reader.report(.form, at: pointer)
            }
            return
        }
        
        for value in values {
            hold(value, reader: reader)
        }
    }
    
    // MARK: - Private
    /// `base` forms a cycle between calendars, or names a calendar of the canon and not a unit of it whose granules
    /// all have one length (AKASHA-3, The calendar record). A `base` naming no calendar is the reference stage's.
    private func baseProblem(of id: String) -> FieldProblem? {
        guard let base = canon.record(id)?.calendar?.base else { return nil }
        
        let pointer = JSONPointer().appending("base")
        guard !isInBaseCycle(id) else { return FieldProblem(pointer: pointer.appending("calendar"), problem: .cycle) }
        guard let named = canon.record(base.calendar)?.calendar else { return nil }
        // Lengths past `Int`'s range are the time stage's: no placement reaches them.
        let lengths = named.lengths(of: base.unit)
        guard named.unitIndex(named: base.unit) != nil, lengths.map({ $0.lowerBound == $0.upperBound }) ?? true else {
            return FieldProblem(pointer: pointer.appending("unit"), problem: .form)
        }
        
        return nil
    }
    
    private func isInBaseCycle(_ id: String) -> Bool {
        var visited: Set<String> = []
        var current = canon.record(id)?.calendar?.base?.calendar
        while let calendar = current, !visited.contains(calendar) {
            guard calendar != id else { return true }
            
            visited.insert(calendar)
            current = canon.record(calendar)?.calendar?.base?.calendar
        }
        
        return false
    }
    
    /// The calendar `id` names where it is in the canon and passes the stage itself.
    private func calendar(_ id: String) -> WorldCalendar? {
        guard let calendar = canon.record(id)?.calendar, baseProblem(of: id) == nil else { return nil }
        
        return calendar
    }
    
    /// The calendar a value naming `named` is of: the reference calendar where it names none. A value naming the
    /// reference calendar is not of its form (AKASHA-3, Other calendars).
    private func calendarID(named: String?, at pointer: JSONPointer, reader: FormReader) -> String? {
        guard let named else { return reference }
        guard named != reference else {
            reader.report(.form, at: pointer)
            return nil
        }
        
        return named
    }
    
    /// The length of one granule of the last unit of the calendar `id`, in granules of the reference calendar's
    /// last unit, through the `base` of each calendar to it; `nil` past `Int`'s range.
    private func scale(of id: String) -> Int? {
        guard let calendar = self.calendar(id) else { return nil }
        guard let base = calendar.base else { return id == reference ? 1 : nil }
        guard
            let length = self.calendar(base.calendar)?.lengths(of: base.unit),
            let scale = scale(of: base.calendar)
        else {
            return nil
        }
        
        let unitScale = length.lowerBound.multipliedReportingOverflow(by: scale)
        let product = unitScale.partialValue.multipliedReportingOverflow(by: base.count)
        guard !unitScale.overflow, !product.overflow else { return nil }
        
        return product.partialValue
    }
    
    private func hold(_ value: CalendarValue, reader: FormReader) {
        switch value {
        case let .date(date, pointer, isPartialAllowed):
            guard
                let id = calendarID(named: date.calendar, at: pointer, reader: reader),
                let calendar = self.calendar(id)
            else {
                return
            }
            
            _ = date.unit(in: calendar, at: pointer, isPartialAllowed: isPartialAllowed, reader: reader)
            
        case let .span(span, pointer):
            guard
                let id = calendarID(named: span.calendar, at: pointer, reader: reader),
                let calendar = self.calendar(id)
            else {
                return
            }
            
            _ = span.unit(in: calendar, at: pointer, reader: reader)
            
        case let .range(range, pointer):
            hold(range, at: pointer, reader: reader)
            
        case let .form(form, pointer, isPartialDateAllowed):
            hold(form, at: pointer, isPartialDateAllowed: isPartialDateAllowed, reader: reader)
            
        case .age:
            break
        }
    }
    
    private func hold(_ form: TimeForm, at pointer: JSONPointer, isPartialDateAllowed: Bool, reader: FormReader) {
        switch form {
        case let .at(date, part):
            let datePointer = pointer.appending("at")
            let id = calendarID(named: date.calendar, at: datePointer, reader: reader)
            let unit = id.flatMap { self.calendar($0) }.flatMap { calendar in
                date.unit(in: calendar, at: datePointer, isPartialAllowed: isPartialDateAllowed, reader: reader)
            }
            if let part {
                hold(part, at: pointer.appending("part"), formCalendar: id, formUnit: unit, reader: reader)
            }
            
        case let .offset(_, _, range, isOrdinal, part):
            // The spans are held as values of their own, so their units are found here without their reasons.
            let silent = FormReader()
            let id = calendarID(named: range.least.calendar, at: pointer, reader: silent)
            let calendar = id.flatMap { self.calendar($0) }
            let unit = calendar.flatMap { range.least.unit(in: $0, at: pointer, reader: silent) }
            // With `ordinal` the anchor's granule is the first, so the finest number of each span counts from 1
            // (AKASHA-8, Time forms).
            let isFinestZero = [range.least, range.most].contains { span in
                guard
                    let calendar,
                    let finest = span.unit(in: calendar, at: pointer, reader: silent),
                    case let .number(number) = span.object[finest]
                else {
                    return false
                }
                
                return number.integer == 0
            }
            if isOrdinal, isFinestZero {
                reader.report(.form, at: pointer)
            }
            if let part {
                hold(part, at: pointer.appending("part"), formCalendar: id, formUnit: unit, reader: reader)
            }
            
        case .within:
            break
            
        case let .part(list):
            // A part form has no date or span, so its list may name any calendar.
            hold(list, at: pointer.appending("part"), formCalendar: nil, formUnit: nil, reader: reader)
        }
    }
    
    /// A range's spans are of one calendar and one unit, and make an ordered range (`SpanOrder`; AKASHA-3, Spans).
    /// Where either span is not of its form, that is a reason of its own; where placing them leaves `Int`'s range, the
    /// time stage holds them.
    private func hold(_ range: SpanRange, at pointer: JSONPointer, reader: FormReader) {
        let silent = FormReader()
        let leastID = calendarID(named: range.least.calendar, at: pointer, reader: silent)
        let mostID = calendarID(named: range.most.calendar, at: pointer, reader: silent)
        guard let leastID, let mostID else { return }
        guard leastID == mostID else {
            reader.report(.form, at: pointer)
            return
        }
        guard
            let calendar = calendar(leastID),
            range.least.unit(in: calendar, at: pointer, reader: silent) != nil,
            range.most.unit(in: calendar, at: pointer, reader: silent) != nil,
            let grid = CalendarGrid(calendar: calendar, tick: 1)
        else {
            return
        }
        
        do {
            let least = try SpanMeasure(range.least, in: grid, isOrdinal: false)
            let most = try SpanMeasure(range.most, in: grid, isOrdinal: false)
            if try !SpanOrder(grid: grid).isOrderedRange(from: least, to: most) {
                reader.report(.form, at: pointer)
            }
        } catch {
            return
        }
    }
    
    /// A part list without `calendar` is of the form's calendar and has the form's unit; one naming the form's
    /// calendar is not of its form, and one of another calendar has a unit none of whose granules is longer than the
    /// form's unit's shortest (AKASHA-3, Instants and granules; AKASHA-8, Time forms).
    private func hold(
        _ list: PartList,
        at pointer: JSONPointer,
        formCalendar: String?,
        formUnit: String?,
        reader: FormReader
    ) {
        if let named = list.calendar, named == formCalendar {
            reader.report(.form, at: pointer)
            return
        }
        guard
            let id = list.calendar ?? formCalendar ?? reference,
            let calendar = self.calendar(id),
            let unit = list.unit(in: calendar, at: pointer, reader: reader),
            let formCalendar,
            let formUnit
        else {
            return
        }
        guard list.calendar != nil else {
            if !unit.utf8.elementsEqual(formUnit.utf8) {
                reader.report(.form, at: pointer)
            }
            return
        }
        guard
            let listLongest = calendar.lengths(of: unit)?.upperBound,
            let formShortest = self.calendar(formCalendar)?.lengths(of: formUnit)?.lowerBound,
            let listScale = scale(of: id),
            let formScale = scale(of: formCalendar)
        else {
            return
        }
        
        // A length past `Int`'s range is the time stage's to refuse.
        let listLength = listLongest.multipliedReportingOverflow(by: listScale)
        let formLength = formShortest.multipliedReportingOverflow(by: formScale)
        if !listLength.overflow, !formLength.overflow, listLength.partialValue > formLength.partialValue {
            reader.report(.form, at: pointer)
        }
    }
}
