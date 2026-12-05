//
//  Span.swift
//  Akasha
//

/// A span (AKASHA-3), held in its JSON form until its calendar reads it.
struct Span: Equatable {
    // MARK: - Property
    let object: JSONObject
    
    /// Of the reference calendar where `nil`.
    var calendar: String? {
        guard case let .string(calendar) = object["calendar"] else { return nil }
        
        return calendar
    }
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let field, let object = reader.calendarObject(field, era: false) else { return nil }
        
        self.object = object
        reader.add(.span(self, at: field.pointer))
    }
    
    // MARK: - Public
    /// Its unit, the finest of its keys, a cycle being coarser than its unit, where it is of `calendar`'s form: its
    /// keys besides `calendar` name units or cycles, at least one, each holding a non-negative integer, and with one
    /// cycle at most only the cycle's unit and the chain units after it (AKASHA-3, Spans).
    func unit(in calendar: WorldCalendar, at pointer: JSONPointer, reader: FormReader) -> String? {
        let start = reader.problemCount
        var indices: [Int] = []
        var cycles: [CalendarCycle] = []
        for member in object.members where member.name != "calendar" {
            let memberPointer = pointer.appending(member.name)
            if let index = calendar.unitIndex(named: member.name) {
                indices.append(index)
            } else if let cycle = calendar.cycle(named: member.name) {
                cycles.append(cycle)
            } else {
                reader.report(.extra, at: memberPointer)
                continue
            }
            if case let .number(number) = member.value, let integer = number.integer, integer < 0 {
                reader.report(.form, at: memberPointer)
            }
        }
        guard reader.problemCount == start else { return nil }
        
        let cycleUnit = cycles.first.flatMap { calendar.unitIndex(named: $0.unit) }
        guard
            !indices.isEmpty || !cycles.isEmpty,
            cycles.count <= 1,
            !indices.contains(where: { $0 < cycleUnit ?? 0 })
        else {
            reader.report(.form, at: pointer)
            return nil
        }
        guard let finest = indices.max() else { return cycles.first?.name }
        
        return calendar.units[finest].name
    }
    
    // MARK: - Private
}
