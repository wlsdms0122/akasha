//
//  TimeFixture.swift
//  AkashaTests
//

@testable import Akasha

/// Worlds for the time phase's tests, read through the shape and reference phases as a batch's copy would be.
struct TimeFixture {
    // MARK: - Property
    /// A reference calendar of three months of 31, 28 and 31 days, so a year is 2160 hours and instant 0 is hour 0 of
    /// its first day. Day 1 of year 1 is the first day of a week.
    static let calendar = #"""
        {"type": "calendar", "id": "cal",
         "units": [{"name": "year"}, {"name": "month", "per": 3}, {"name": "day", "per": [31, 28, 31]},
                   {"name": "hour", "per": 24, "first": 0}],
         "cycles": [{"name": "week", "unit": "day", "per": 7, "start": {"year": 1, "month": 1, "day": 1}}],
         "parts": [{"name": "spring", "of": "year", "from": 1, "to": 1},
                   {"name": "night", "of": "day", "from": 21, "to": 3},
                   {"name": "morning", "of": "day", "from": 6, "to": 11},
                   {"name": "weekend", "of": "week", "from": 6, "to": 7}]}
        """#
    /// A court calendar on the hours of `calendar` from its first hour, with a night from 21 to 3 and an evening from
    /// 18 to 20.
    static let court = #"""
        {"type": "calendar", "id": "court",
         "units": [{"name": "court_day"}, {"name": "court_hour", "per": 24, "first": 0}],
         "parts": [{"name": "court_night", "of": "court_day", "from": 21, "to": 3},
                   {"name": "court_evening", "of": "court_day", "from": 18, "to": 20}],
         "base": {"calendar": "cal", "unit": "hour", "count": 1}, "start": {"year": 1, "month": 1, "day": 1}}
        """#
    /// A calendar whose aeons and years hold as many granules as an integer names, over three months of 31, 28 and
    /// 31 days: the granules of each unit down to the year are alike, and months differ.
    static let vast = #"""
        {"type": "calendar", "id": "vast",
         "units": [{"name": "epoch"}, {"name": "aeon", "per": 9007199254740991},
                   {"name": "year", "per": 9007199254740991}, {"name": "month", "per": 3},
                   {"name": "day", "per": [31, 28, 31]}]}
        """#
    
    private let parser = JSONParser()
    
    // MARK: - Initializer
    init() {}
    
    // MARK: - Public
    func canon(_ texts: [String]) throws -> Canon {
        let validator = CanonValidator()
        let canon = try validator.shape(WorldCopy(records: try texts.map { try record($0) }))
        try validator.reference(canon)
        
        return canon
    }
    
    func calendar(_ text: String) throws -> WorldCalendar {
        guard let calendar = try canon([text]).records.first?.calendar else { throw JSONParseError.syntax(offset: 0) }
        
        return calendar
    }
    
    func object(_ text: String) throws -> JSONObject {
        guard case let .object(object) = try parser.parse(text) else { throw JSONParseError.syntax(offset: 0) }
        
        return object
    }
    
    func calendarDate(_ object: JSONObject) throws -> CalendarDate {
        let field = Field(value: .object(object), pointer: JSONPointer())
        guard let date = CalendarDate(field, reader: FormReader()) else { throw JSONParseError.syntax(offset: 0) }
        
        return date
    }
    
    func proposition(_ text: String) throws -> Proposition {
        let field = Field(value: .object(try object(text)), pointer: JSONPointer())
        guard let proposition = Proposition(field, reader: FormReader()) else { throw JSONParseError.syntax(offset: 0) }
        
        return proposition
    }
    
    /// A date of `cal` to its hour, as Akasha writes it.
    func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) -> JSONObject {
        let numbers = [("year", year), ("month", month), ("day", day), ("hour", hour)]
        
        return JSONObject(distinct: numbers.map { JSONMember(name: $0.0, value: JSONValue($0.1)) })
    }
    
    static func event(_ id: String, _ fields: String) -> String {
        #"{"type": "event", "id": "\#(id)", "summary": "s"\#(fields.isEmpty ? "" : ", ")\#(fields)}"#
    }
    
    static func statement(_ id: String, _ proposition: String) -> String {
        #"{"type": "statement", "id": "\#(id)", "holds": \#(proposition)}"#
    }
    
    /// The `time` field placing an event in a day of month 1 of year 1, or in day 1 of a year.
    static func day(_ day: Int) -> String {
        #""time": {"at": {"year": 1, "month": 1, "day": \#(day)}}"#
    }
    
    static func year(_ year: Int) -> String {
        #""time": {"at": {"year": \#(year), "month": 1, "day": 1, "hour": 0}}"#
    }
    
    // MARK: - Private
    private func record(_ text: String) throws -> Record {
        guard let record = Record(try object(text)) else { throw JSONParseError.syntax(offset: 0) }
        
        return record
    }
}
