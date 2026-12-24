//
//  CalendarDate.swift
//  Akasha
//

/// A date, whole or partial, held in its JSON form until its calendar reads it.
struct CalendarDate: Equatable {
    // MARK: - Property
    let object: JSONObject
    
    /// Of the reference calendar where `nil`.
    var calendar: String? {
        guard case let .string(calendar) = object["calendar"] else { return nil }
        
        return calendar
    }
    
    // MARK: - Initializer
    init?(_ field: Field?, reader: FormReader) {
        guard let object = reader.calendarObject(field, era: true) else { return nil }
        
        self.object = object
    }
    
    // MARK: - Public
    /// Its unit, the finest of its keys, where it is of `calendar`'s form: its keys besides `calendar` and `era` name
    /// units of the chain without a gap, each holding an integer, from the first unit but where `isPartialAllowed`,
    /// `era` names an era and stands only with the first unit, and each number lies in its parent's count, any count
    /// its parent can have where the date does not give the parent.
    func unit(
        in calendar: WorldCalendar,
        at pointer: JSONPointer,
        isPartialAllowed: Bool,
        reader: FormReader
    ) -> String? {
        let start = reader.problemCount
        // Keyed by the unit's index in the chain.
        var numbers: [Int: Int] = [:]
        for member in object.members where !["calendar", "era"].contains(member.name) {
            guard let index = calendar.unitIndex(named: member.name) else {
                reader.report(.extra, at: pointer.appending(member.name))
                continue
            }
            let field = Field(value: member.value, pointer: pointer.appending(member.name))
            guard let integer = reader.integer(field) else { continue }
            
            numbers[index] = integer
        }
        guard reader.problemCount == start else { return nil }
        
        let indices = numbers.keys.sorted()
        guard
            let coarsest = indices.first,
            let finest = indices.last,
            finest - coarsest + 1 == indices.count,
            coarsest == 0 || isPartialAllowed && object["era"] == nil
        else {
            reader.report(.form, at: pointer)
            return nil
        }
        
        if case let .string(era) = object["era"], calendar.era(named: era) == nil {
            reader.report(.form, at: pointer.appending("era"))
        }
        for index in indices {
            guard
                let number = numbers[index],
                let range = calendar.numbers(of: index, inParentNumbered: numbers[index - 1]),
                !range.contains(number)
            else {
                continue
            }
            
            reader.report(.form, at: pointer.appending(calendar.units[index].name))
        }
        guard reader.problemCount == start else { return nil }
        
        return calendar.units[finest].name
    }
    
    // MARK: - Private
}
