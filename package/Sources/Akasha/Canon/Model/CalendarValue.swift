//
//  CalendarValue.swift
//  Akasha
//

/// A value of a record that its calendar holds at the shape stage once every record is read, where that calendar is
/// in the copy and passes the stage itself (AKASHA-1, Validation), and where the record holds it.
enum CalendarValue: Equatable {
    // MARK: - Property
    /// A calendar's `start`. A partial date stands only in the `at` of a time form, and not there in the `start` of a
    /// calendar or an era or the `first` of a recurrence, the points dates and occurrences are counted from (AKASHA-3,
    /// Instants and granules).
    case date(CalendarDate, at: JSONPointer, isPartialAllowed: Bool)
    case span(Span, at: JSONPointer)
    /// A time form: its date, a partial one where `isPartialDateAllowed`, and its `ordinal` and part list, which its
    /// date or span gives a calendar and a unit (AKASHA-8, Time forms). Its spans are values of their own.
    case form(TimeForm, at: JSONPointer, isPartialDateAllowed: Bool)
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
