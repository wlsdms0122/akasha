//
//  FitQuestion.swift
//  Akasha
//

/// `fit`: the stretches of world time where the event's point can lie with the constraints its own `time`, `duration`
/// and `end` put on it left out and every check met (`FitReader`), within the granules `from` and `to` name, and beside
/// them the stretches it has not decided. A side that may hold infinitely many stretches is not told from one that
/// holds finitely many, so it is held undecided and `unbounded` is not given.
struct FitQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = true
    static let list: String? = "stretches"
    static let input = #"{"event": <event id>, "point": "start" | "end", "from"?: <date>, "to"?: <date>}"#
    static let answer = #"{"stretches": [<stretch>], "undecided": [<stretch>]}"#
    static let answerFields = [
        "stretches: where the point can lie were the event's own time, duration and end to say nothing of it, with "
            + "every other record kept and every check met, in time order",
        "undecided: where this implementation has not decided whether it can lie, empty where it decided all",
        #"<stretch> is {"from": <end> | null, "to": <end> | null}, null for an unbounded side, and <end> is "#
            + #"{"date": <date>, "strict": <boolean>}: the instant at the start of the date's granule of the "#
            + "reference calendar's last unit, strict where the point cannot lie at that instant itself"
    ]
    
    /// It places the point by the records alone, with every other record kept, and reads no history they allow.
    var readsHistories: Bool {
        false
    }
    
    private let world: WorldHistory
    private let point: TimePoint
    private let from: CalendarDate?
    private let to: CalendarDate?
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let event = input.reader.id(input.required("event"), of: .event)
        let point = EventPoint(input.required("point"), reader: input.reader)
        let from = Self.date(input.field("from"), in: input)
        let to = Self.date(input.field("to"), in: input)
        guard let event, let point, from.isRead, to.isRead else { return nil }
        
        self.world = input.world
        self.point = .event(event, point == .start ? .start : .end)
        self.from = from.date
        self.to = to.date
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) throws(QuestionRefusal) -> [[JSONMember]] {
        let reader = FitReader(canon: world.canon, point: point)
        let grid = reader.reference
        var window = DistanceRange(least: nil, most: nil)
        if let from {
            guard let grid else { throw QuestionRefusal(reasons: [QuestionReason(field: "/from", problem: .form)]) }
            
            let instants = granule(of: from, in: grid)
            window = DistanceRange(least: Bound(instants.start), most: window.most)
        }
        if let to {
            guard let grid else { throw QuestionRefusal(reasons: [QuestionReason(field: "/to", problem: .form)]) }
            
            let instants = granule(of: to, in: grid)
            window = DistanceRange(least: window.least, most: Bound(instants.end, isStrict: true))
        }
        
        let answer = reader.answer(within: window)
        let members = [
            JSONMember(name: "stretches", value: .array(answer.stretches.ranges.map { written($0, in: grid) })),
            JSONMember(name: "undecided", value: .array(answer.undecided.ranges.map { written($0, in: grid) }))
        ]
        
        return branches.map { _ in members }
    }
    
    // MARK: - Private
    /// A date of the reference calendar without `era`, held to that calendar with the input's other dates; `isRead`
    /// is `false` where the field is given and not of that form.
    private static func date(_ field: Field?, in input: QuestionInput) -> (date: CalendarDate?, isRead: Bool) {
        guard let field else { return (date: nil, isRead: true) }
        guard let date = CalendarDate(field, reader: input.reader) else { return (date: nil, isRead: false) }
        
        guard date.object["era"] == nil else {
            input.report(.extra, at: field.pointer.appending("era"))
            return (date: nil, isRead: false)
        }
        // The reference calendar cannot be named, and what is no calendar has the reason of its id.
        guard date.calendar.flatMap({ input.world.canon.record($0)?.calendar?.base }) == nil else {
            input.report(.form, at: field.pointer.appending("calendar"))
            return (date: nil, isRead: false)
        }
        
        input.reader.add(.date(date, at: field.pointer, isPartialAllowed: false))
        
        return (date: date, isRead: true)
    }
    
    /// The first instant of the date's granule and the first after it. The date is checked, so it names a unit.
    private func granule(of date: CalendarDate, in grid: CalendarGrid) -> (start: BigInteger, end: BigInteger) {
        let positions = grid.positions(of: date).compactMap { $0 }
        guard let last = positions.last else { preconditionFailure("a checked date names a unit") }
        
        let start = grid.start(of: positions)
        let end = start + grid.length(positions.count - 1, at: last)
        
        return (start: grid.instant(start), end: grid.instant(end))
    }
    
    private func written(_ stretch: DistanceRange, in grid: CalendarGrid?) -> JSONValue {
        .object(JSONObject(distinct: [
            JSONMember(name: "from", value: end(stretch.least, in: grid)),
            JSONMember(name: "to", value: end(stretch.most, in: grid))
        ]))
    }
    
    /// An end of a stretch as JSON: the date of the granule of the reference calendar's last unit that starts at the
    /// bound's instant, strict where the point cannot lie at that instant; `null` where unbounded.
    private func end(_ bound: Bound?, in grid: CalendarGrid?) -> JSONValue {
        guard let bound, let date = grid?.date(holding: bound.value) else { return .null }
        
        return .object(JSONObject(distinct: [
            JSONMember(name: "date", value: .object(date)),
            JSONMember(name: "strict", value: .bool(bound.isStrict))
        ]))
    }
}
