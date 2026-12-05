//
//  GroundReader.swift
//  Akasha
//

/// Reads the things of an `open` item's grounds over the histories of one side (AKASHA-6, Grounds): the range of each
/// point of an event, of a mark and of a participant entry, and the length between each two points of the anchors and
/// events the proposition names. The things a history fixes by its choices are not read.
struct GroundReader {
    // MARK: - Property
    /// The names of the marks, by the ids of their events.
    private let marks: [String: String]
    /// The points of the anchors and events the proposition names, its inner propositions' included, each once.
    private let named: [TimePoint]
    
    // MARK: - Initializer
    init(proposition: Proposition, marks: [String: String]) {
        var named: [TimePoint] = []
        for point in Self.points(of: proposition) where !named.contains(point) {
            named.append(point)
        }
        
        self.marks = marks
        self.named = named
    }
    
    // MARK: - Public
    /// Each thing and its values over `history`, in no order.
    func readings(over history: History) -> [GroundReading] {
        pointReadings(over: history) + lengthReadings(over: history)
    }
    
    // MARK: - Private
    private func pointReadings(over history: History) -> [GroundReading] {
        history.points.compactMap { point in
            thing(of: point).map { GroundReading(thing: $0, values: history.timeRange(of: point).json) }
        }
    }
    
    /// The length from the first of each two named points to the second, the two in ascending order as JSON text.
    private func lengthReadings(over history: History) -> [GroundReading] {
        let anchors = named
            .compactMap { point in thing(of: point).map { (point: point, anchor: $0) } }
            .map { (point: $0.point, anchor: $0.anchor, key: JSONWriter(form: .compact).write($0.anchor)) }
            .sorted { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }
        var readings: [GroundReading] = []
        for (index, first) in anchors.enumerated() {
            for second in anchors[(index + 1)...] {
                let length = history.distance(from: first.point, to: second.point)
                    ?? DistanceRange(least: nil, most: nil)
                readings.append(GroundReading(
                    thing: .object(JSONObject(distinct: [
                        JSONMember(name: "length", value: .array([first.anchor, second.anchor]))
                    ])),
                    values: .object(JSONObject(distinct: length.members))
                ))
            }
        }
        
        return readings
    }
    
    /// The point as a thing: an event's as an anchor, a mark's as `{"mark": <name>}`, an entry's as `entry`; `nil` for
    /// a point no anchor or entry names.
    private func thing(of point: TimePoint) -> JSONValue? {
        switch point {
        case let .event(id, boundary):
            if let name = marks[id] {
                return boundary == .start ? object([JSONMember(name: "mark", value: .string(name))]) : nil
            }
            
            return object([
                JSONMember(name: "event", value: .string(id)),
                JSONMember(name: "point", value: .string(boundary.rawValue))
            ])
            
        case let .entry(id, index, boundary):
            return object([JSONMember(name: "entry", value: object([
                JSONMember(name: "event", value: .string(id)),
                JSONMember(name: "index", value: JSONValue(index)),
                JSONMember(name: "point", value: .string(boundary == .start ? "from" : "to"))
            ]))])
            
        case .calendar, .recurrence:
            return nil
        }
    }
    
    private func object(_ members: [JSONMember]) -> JSONValue {
        .object(JSONObject(distinct: members))
    }
    
    private static func points(of proposition: Proposition) -> [TimePoint] {
        switch proposition {
        case let .did(_, _, event, _):
            return points(ofEvent: event)
            
        case let .says(_, _, that, event):
            return points(ofEvent: event) + points(of: that)
            
        case let .knows(_, _, knowledge, at, _):
            switch knowledge {
            case let .event(event):
                return points(ofEvent: event) + points(of: at)
                
            case let .proposition(that):
                return points(of: that) + points(of: at)
            }
            
        case let .believes(_, _, that, at, _):
            return points(of: that) + points(of: at)
            
        case let .located(_, _, _, at), let .exists(_, _, at), let .age(_, _, _, at, _), let .fluent(_, _, at):
            return points(of: at)
            
        case let .lived(_, _, from, to, _), let .elapsed(from, to, _):
            return [point(of: from), point(of: to)]
            
        case let .precedes(earlier, later):
            return points(ofEvent: earlier) + points(ofEvent: later)
            
        case let .when(anchor, time):
            return [point(of: anchor)] + points(of: time)
            
        case let .not(inner), let .holdsIn(_, inner):
            return points(of: inner)
            
        case .text:
            return []
        }
    }
    
    private static func points(of moment: Moment) -> [TimePoint] {
        switch moment {
        case let .anchor(anchor):
            return [point(of: anchor)]
            
        case let .time(time):
            return points(of: time)
        }
    }
    
    private static func points(of time: Time) -> [TimePoint] {
        time.forms.compactMap { form in
            switch form {
            case let .offset(_, anchor, _, _, _), let .within(_, anchor, _):
                return point(of: anchor)
                
            case .at, .part:
                return nil
            }
        }
    }
    
    private static func points(ofEvent event: String) -> [TimePoint] {
        [.event(event, .start), .event(event, .end)]
    }
    
    private static func point(of anchor: Anchor) -> TimePoint {
        .event(anchor.event, anchor.point == .start ? .start : .end)
    }
}
