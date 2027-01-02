//
//  CalendarConformance.swift
//  Akasha
//

/// Holds the bounds on calendars across records at the shape phase: at most one reference calendar, and one where a
/// record needs it; each `base` to a unit of one length and no cycle; and every date, span and part list to its
/// calendar where that passes the phase itself, and otherwise to its JSON form alone. A calendar passes it when it
/// reads into its form and its `base` holds, whatever the dates its own `start` and eras hold, so that two calendars
/// may start from each other's dates.
struct CalendarConformance {
    // MARK: - Property
    private let canon: Canon
    /// The calendars without `base`, of which a world holds at most one, of their form or not.
    private let referenceCalendars: [String]
    
    /// The calendar a date, a span or a part list without `calendar` is of, where the world holds one.
    private var reference: String? {
        referenceCalendars.count == 1 ? referenceCalendars.first : nil
    }
    
    // MARK: - Initializer
    /// Of a world whose records are of their forms.
    init(canon: Canon) {
        self.canon = canon
        self.referenceCalendars = canon.records.filter { $0.calendar != nil && $0.calendar?.base == nil }.map(\.id)
    }
    
    /// Of the copy whose records of their forms `canon` holds.
    init(canon: Canon, copy: WorldCopy) {
        self.canon = canon
        self.referenceCalendars = copy.records
            .filter { $0.type == RecordType.calendar.rawValue && $0.object["base"] == nil }
            .map(\.id)
    }
    
    // MARK: - Public
    /// `values` are the values each record of the copy holds for its calendars, by where it is.
    func reasons(of values: [(place: RecordPlace, values: [CalendarValue])], copy: WorldCopy) -> [ShapeReason] {
        var reasons: [ShapeReason] = []
        if referenceCalendars.isEmpty {
            // One reason for each record that needs the reference calendar, at the first value that needs it in
            // ascending code point order of pointers.
            for (place, values) in values {
                let first = values.flatMap(\.calendarPointers).min { first, second in
                    first.text.utf8.lexicographicallyPrecedes(second.text.utf8)
                }
                if let first {
                    reasons.append(copy.reason(at: place, field: first, problem: .count))
                }
            }
        } else if referenceCalendars.count > 1 {
            reasons += referenceCalendars.map { copy.reason(about: $0, field: "", problem: .count) }
        }
        reasons += canon.records.compactMap { record in
            baseProblem(of: record.id)?.reason(at: .copy(id: record.id), in: copy)
        }
        for (place, values) in values {
            let reader = FormReader()
            for value in values {
                hold(value, reader: reader)
            }
            reasons += reader.problems.map { $0.reason(at: place, in: copy) }
        }
        
        return reasons
    }
    
    /// Holds values read outside the copy, as a question's input, to their calendars, reporting into `reader`. In a
    /// world without a reference calendar, each value that needs one is not of its form.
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
    /// all have one length. A `base` naming no calendar is the reference phase's.
    private func baseProblem(of id: String) -> FieldProblem? {
        guard let base = canon.record(id)?.calendar?.base else { return nil }
        
        let pointer = JSONPointer().appending("base")
        guard !isInBaseCycle(id) else { return FieldProblem(pointer: pointer.appending("calendar"), problem: .cycle) }
        guard let named = canon.record(base.calendar)?.calendar else { return nil }
        guard
            named.unitIndex(named: base.unit) != nil,
            let lengths = named.lengths(of: base.unit),
            lengths.lowerBound == lengths.upperBound
        else {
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
    
    /// The calendar `id` names where it is in the canon and passes the phase itself.
    private func calendar(_ id: String) -> WorldCalendar? {
        guard let calendar = canon.record(id)?.calendar, baseProblem(of: id) == nil else { return nil }
        
        return calendar
    }
    
    /// The calendar a value naming `named` is of: the reference calendar where it names none. A value naming the
    /// reference calendar is not of its form.
    private func calendarID(named: String?, at pointer: JSONPointer, reader: FormReader) -> String? {
        guard let named else { return reference }
        guard named != reference else {
            reader.report(.form, at: pointer)
            return nil
        }
        
        return named
    }
    
    /// The length of one granule of the last unit of the calendar `id`, in granules of the reference calendar's
    /// last unit, through the `base` of each calendar to it.
    private func scale(of id: String) -> BigInteger? {
        guard let calendar = self.calendar(id) else { return nil }
        guard let base = calendar.base else { return id == reference ? 1 : nil }
        guard
            let length = self.calendar(base.calendar)?.lengths(of: base.unit),
            let scale = scale(of: base.calendar)
        else {
            return nil
        }
        
        return length.lowerBound * scale * BigInteger(base.count)
    }
    
    private func hold(_ value: CalendarValue, reader: FormReader) {
        switch value {
        case let .date(date, pointer, isPartialAllowed):
            hold(date, at: pointer, isPartialAllowed: isPartialAllowed, reader: reader)
            
        case let .span(span, pointer):
            let id = calendarID(named: span.calendar, at: pointer, reader: reader)
            guard let calendar = id.flatMap({ self.calendar($0) }) else {
                holdNumbers(of: span.object, at: pointer, reader: reader)
                return
            }
            
            _ = span.unit(in: calendar, at: pointer, reader: reader)
            
        case let .range(range, pointer):
            hold(range, at: pointer, reader: reader)
            
        case let .form(form, pointer, isOrigin):
            hold(form, at: pointer, isOrigin: isOrigin, reader: reader)
            
        case .cycleStart, .age:
            break
        }
    }
    
    /// The unit of the date in its calendar, and that calendar's id, where the date is held to it.
    @discardableResult
    private func hold(
        _ date: CalendarDate,
        at pointer: JSONPointer,
        isPartialAllowed: Bool,
        reader: FormReader
    ) -> (calendar: String?, unit: String?) {
        let id = calendarID(named: date.calendar, at: pointer, reader: reader)
        guard let calendar = id.flatMap({ self.calendar($0) }) else {
            holdNumbers(of: date.object, at: pointer, reader: reader)
            return (calendar: id, unit: nil)
        }
        
        let unit = date.unit(in: calendar, at: pointer, isPartialAllowed: isPartialAllowed, reader: reader)
        
        return (calendar: id, unit: unit)
    }
    
    /// A date or a span no calendar holds is of its JSON form alone: each value but its calendar and era an integer.
    private func holdNumbers(of object: JSONObject, at pointer: JSONPointer, reader: FormReader) {
        for member in object.members where !["calendar", "era"].contains(member.name) {
            _ = reader.integer(Field(value: member.value, pointer: pointer.appending(member.name)))
        }
    }
    
    private func hold(_ form: TimeForm, at pointer: JSONPointer, isOrigin: Bool, reader: FormReader) {
        switch form {
        case let .at(date, part):
            let form = hold(date, at: pointer.appending("at"), isPartialAllowed: !isOrigin, reader: reader)
            if let part {
                let partPointer = pointer.appending("part")
                hold(part, at: partPointer, formCalendar: form.calendar, formUnit: form.unit, reader: reader)
            }
            
        case let .offset(_, _, range, isOrdinal, part):
            // The spans are held as values of their own, so their units are found here without their reasons.
            let silent = FormReader()
            let id = calendarID(named: range.least.calendar, at: pointer, reader: silent)
            let calendar = id.flatMap { self.calendar($0) }
            let unit = calendar.flatMap { range.least.unit(in: $0, at: pointer, reader: silent) }
            // With `ordinal` the anchor's granule is the first, so the finest number of each span counts from 1.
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
            
        case .bound:
            break
            
        case let .part(list):
            // A part form has no date or span, so its list is of any unit.
            hold(list, at: pointer.appending("part"), formCalendar: nil, formUnit: nil, reader: reader)
        }
    }
    
    /// A range's spans are of one calendar and one unit, and make an ordered range (`SpanOrder`). Where either span is
    /// not of its form, that is a reason of its own.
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
            range.most.unit(in: calendar, at: pointer, reader: silent) != nil
        else {
            return
        }
        
        let grid = CalendarGrid(calendar: calendar, tick: 1)
        let least = SpanMeasure(range.least, in: grid, isOrdinal: false)
        let most = SpanMeasure(range.most, in: grid, isOrdinal: false)
        if !SpanOrder(grid: grid).isOrderedRange(from: least, to: most) {
            reader.report(.form, at: pointer)
        }
    }
    
    /// A part list without `calendar` is of the form's calendar, or the reference calendar where the form has none, and
    /// has the form's unit; one naming that calendar is not of its form, and one of another has a unit none of whose
    /// granules is longer than the form's unit's shortest.
    private func hold(
        _ list: PartList,
        at pointer: JSONPointer,
        formCalendar: String?,
        formUnit: String?,
        reader: FormReader
    ) {
        if let named = list.calendar, named == formCalendar ?? reference {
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
        
        if listLongest * listScale > formShortest * formScale {
            reader.report(.form, at: pointer)
        }
    }
}
