//
//  CalendarValue.swift
//  Akasha
//

/// A value of a record that its calendar holds at the shape phase once every record is read, where that calendar is
/// in the copy and passes the phase itself, and where the record holds it, or that needs the reference calendar.
enum CalendarValue: Equatable {
    // MARK: - Property
    /// A calendar's `start`. A partial date stands only in the `at` of a time form, and not there in the `start` of a
    /// calendar or an era or the `first` of a recurrence, the points dates and occurrences are counted from.
    case date(CalendarDate, at: JSONPointer, isPartialAllowed: Bool)
    case span(Span, at: JSONPointer)
    /// A range of two spans, each a value of its own.
    case range(SpanRange, at: JSONPointer)
    /// A time form: its date, a partial one unless `isOrigin`, and its `ordinal` and part list, which its date or
    /// span gives a calendar and a unit. Its spans are values of their own.
    case form(TimeForm, at: JSONPointer, isOrigin: Bool)
    /// An `age` proposition, whose integer counts the first unit of a calendar.
    case age(at: JSONPointer)
    /// The `start` of a cycle, a date the calendar it is in holds itself.
    case cycleStart(at: JSONPointer)
    
    /// The pointers of the values in it that need the reference calendar: its dates, spans, part lists and `age`
    /// propositions. A form's span is a value of its own, so an `after` or a `before` form gives its part list alone.
    var calendarPointers: [JSONPointer] {
        switch self {
        case let .date(_, pointer, _), let .span(_, pointer), let .age(pointer), let .cycleStart(pointer):
            return [pointer]
            
        case let .form(.at(_, part), pointer, _):
            return [pointer.appending("at")] + (part == nil ? [] : [pointer.appending("part")])
            
        case let .form(.offset(_, _, _, _, part), pointer, _):
            return part == nil ? [] : [pointer.appending("part")]
            
        case .range, .form(.bound, _, _):
            return []
            
        case let .form(.part, pointer, _):
            return [pointer.appending("part")]
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
