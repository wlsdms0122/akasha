//
//  GroundReader.swift
//  Akasha
//

/// Reads the things of an `open` item's grounds over the histories of one side: the range of each point of an event, of
/// a mark, of a participant entry, of a lapse, of a calendar's or an era's start and of a recurrence's first point, the
/// length between each two points of the anchors and events the proposition names, and each thing a history fixes that
/// has a node the side's histories hold. A thing with no node is free in every history of both sides, so its values do
/// not differ and it is not read.
struct GroundReader {
    // MARK: - Property
    /// A thing that lies in a place at a point.
    private typealias Lying = (entity: String, stage: String?, place: String, point: TimePoint)
    
    /// The names of the marks, by the ids of their events.
    private let marks: [String: String]
    /// The points of the anchors and events the proposition names, its inner propositions' included, each once.
    private let named: [TimePoint]
    private let world: WorldHistory
    private let branch: String?
    private let written: WrittenPropositions
    private let containment: PlaceContainment
    private let proposition: Proposition
    /// What lies where in every history of the records.
    private let lying: [Lying]
    /// The stages a reference without `stage` at an anchor's point may mean, where it may mean more than one.
    private let referents: [(entity: String, point: TimePoint, stages: [StageKey])]
    /// The stages each stop without `stage` may belong to, where it may belong to more than one.
    private let stops: [(entity: String, stop: StageStop)]
    /// The stages whose personal time an `age` or `lived` reads at an anchor's point.
    private let personal: [(key: StageKey, point: TimePoint)]
    
    // MARK: - Initializer
    /// The reader of `proposition` in `branch` of `world`, whose records and item write the propositions known or
    /// believed as `written` gives.
    init(
        proposition: Proposition,
        marks: [String: String],
        world: WorldHistory,
        branch: String?,
        written: WrittenPropositions
    ) {
        var named: [TimePoint] = []
        for point in Self.points(of: proposition) where !named.contains(point) {
            named.append(point)
        }
        let map = world.history.map.reading(in: branch)
        var propositions = [proposition]
        var lying: [Lying] = []
        for record in world.canon.records {
            if let statement = record.statement, statement.holds(in: branch) {
                propositions.append(statement.holds)
                lying += Self.lying(where: statement.holds)
            }
            if let event = record.event, event.holds(in: branch) {
                lying += event.asserted(where: { !map.readings(of: $0).isEmpty }).flatMap { Self.lying(where: $0) }
            }
        }
        var referents: [(entity: String, point: TimePoint, stages: [StageKey])] = []
        var personal: [(key: StageKey, point: TimePoint)] = []
        for reference in propositions.flatMap(Self.references) {
            let stages = map.stages(meant: reference.entity, stage: reference.stage, at: nil)
            if reference.stage == nil, stages.count > 1,
               !referents.contains(where: { $0.entity == reference.entity && $0.point == reference.point }) {
                referents.append((entity: reference.entity, point: reference.point, stages: stages))
            }
            if reference.isPersonal {
                for key in stages where !personal.contains(where: { $0.key == key && $0.point == reference.point }) {
                    personal.append((key: key, point: reference.point))
                }
            }
        }
        var stops: [(entity: String, stop: StageStop)] = []
        for record in world.canon.records {
            guard let event = record.event, event.holds(in: branch) else { continue }
            
            for (index, effect) in (event.effects ?? []).enumerated() {
                let stop = StageStop(event: record.id, effect: index, branch: branch)
                if case let .exists(entity, .stop(nil)) = effect, map.stages(endedBy: stop).count > 1 {
                    stops.append((entity: entity, stop: stop))
                }
            }
        }
        
        self.marks = marks
        self.named = named
        self.world = world
        self.branch = branch
        self.written = written
        self.containment = PlaceContainment(canon: world.canon)
        self.proposition = proposition
        self.lying = lying
        self.referents = referents
        self.stops = stops
        self.personal = personal
    }
    
    // MARK: - Public
    /// Each thing and its values over the histories of `side`, those in which the proposition is false where
    /// `isNegated`, in no order.
    func readings(over side: HistorySide, isNegated: Bool) throws -> [GroundReading] {
        let history = world.history.reading(in: branch).holding(side.solutions)
        
        let readings = try pointReadings(over: history)
            + lengthReadings(over: history)
            + side.choices.flatMap { entry in
                try readings(
                    of: entry.choice,
                    in: entry.branch,
                    over: side,
                    isNegated: isNegated,
                    history: history
                )
            }
            + stageReadings(over: side, history: history)
        
        return merged(readings)
    }
    
    // MARK: - Private
    /// The range of each point; a lapse's over the histories in which it has a point, `null` where in none.
    private func pointReadings(over history: History) -> [GroundReading] {
        history.points.compactMap { point in
            guard let thing = thing(of: point) else { return nil }
            
            return GroundReading(thing: thing, values: range(of: point, in: history))
        }
    }
    
    private func range(of point: TimePoint, in history: History) -> JSONValue {
        guard
            case let .lapse(id, index) = point,
            let effects = world.canon.record(id)?.event?.effects,
            effects.indices.contains(index)
        else {
            return history.timeRange(of: point).json
        }
        
        let effect = effects[index]
        
        return history.timeRange(ofLapse: id, effect: index, of: effect.entity, stage: effect.stage)?.json ?? .null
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
    
    /// The point as a thing: an event's as an anchor, a mark's as `{"mark": <name>}`, an entry's as `entry`, a lapse's
    /// as `lapse`, and a calendar's or an era's start and a recurrence's first point as a time refusal's `points`
    /// writes them; `nil` for a mark's end, which is no point of the question.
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
            
        case let .lapse(id, index):
            return object([JSONMember(name: "lapse", value: object([
                JSONMember(name: "event", value: .string(id)),
                JSONMember(name: "index", value: JSONValue(index))
            ]))])
            
        case .calendar, .recurrence:
            return point.json
        }
    }
    
    /// The readings of a choice: its values over the side's histories, and for an instant of coming to know or
    /// believe, or of being at an event, its range over those in which there is one. Its thing holds the branch it is
    /// read in (`thing(_:_:in:)`).
    private func readings(
        of choice: Choice,
        in read: String?,
        over side: HistorySide,
        isNegated: Bool,
        history: History
    ) throws -> [GroundReading] {
        switch choice {
        case let .text(text, truth):
            let thing = thing("text", .string(text.text), in: read)
            
            return [GroundReading(thing: thing, values: try truths(of: truth, over: side))]
            
        case let .initial(key, values, node):
            // At most 0 the node names none of the values.
            var found = try side.admits(ChoiceTable.truth(of: node, isNegated: true)) ? [none(of: key)] : []
            found += try values.indices
                .filter { try side.admits(ChoiceTable.value(node, at: $0, of: values.count)) }
                .map { written(values[$0], of: key) }
            
            return [GroundReading(thing: thing("initial", key.json, in: read), values: sorted(found))]
            
        case let .position(key, point, node):
            guard let at = thing(of: point), case let .event(event, boundary) = point else { return [] }
            
            let position = object(stage(key) + [JSONMember(name: "at", value: at)])
            let anchor = Anchor(event: event, point: boundary == .start ? .start : .end)
            let values = try positions(
                of: node,
                of: key.entity,
                containing: read == branch ? contents(of: key.entity, at: point, isNegated: isNegated) : [],
                where: world.supervaluation.givingPosition(of: key, at: anchor, in: read),
                over: side
            )
            
            return [GroundReading(thing: thing("position", position, in: read), values: values)]
            
        case let .knowing(entity, knowledge, instant):
            let known: JSONValue?
            switch knowledge {
            case let .event(event):
                known = .string(event)
                
            case let .proposition(proposition):
                known = written.json(of: proposition)
            }
            guard let known else { return [] }
            
            let subject = comer(entity, at: instant) + [JSONMember(name: "knows", value: known)]
            let came = world.supervaluation.coming(to: knowledge, by: entity, at: instant)
            
            return try coming(object(subject), at: instant, where: came, over: side, history: history)
            
        case let .believing(entity, proposition, instant):
            guard let believed = written.json(of: proposition) else { return [] }
            
            let subject = comer(entity, at: instant) + [JSONMember(name: "believes", value: believed)]
            let came = world.supervaluation.coming(believing: proposition, by: entity, at: instant)
            
            return try coming(object(subject), at: instant, where: came, over: side, history: history)
            
        case let .participation(key, event, role, _):
            let members = stage(key) + [member("event", event)] + (role.map { [member("role", $0.text)] } ?? [])
            
            return [GroundReading(
                thing: thing("did", object(members), in: read),
                values: try .array([false, true].filter { holds in
                    try side.admits(partaking(key, at: event, role: role, isNegated: !holds, in: read))
                }.map { .bool($0) })
            )]
            
        case let .presence(key, event, instant, _):
            let there = partaking(key, at: event, role: nil, isNegated: false, in: read)
            let values = try range(of: instant, where: there, over: side, history: history)
            
            let present = object(stage(key) + [member("event", event)])
            
            return [GroundReading(thing: thing("present", present, in: read), values: values)]
        }
    }
    
    /// `comes`, whether the entity came to know or believe through no recorded way, and `came`, the range of the
    /// instant it came so over the histories in which it did, those `came` holds in.
    private func coming(
        _ subject: JSONValue,
        at instant: UnrecordedInstant,
        where came: TimeConstraint,
        over side: HistorySide,
        history: History
    ) throws -> [GroundReading] {
        // A history that gives no instant is one whose truth node is false.
        let values = try [(false, ChoiceTable.truth(of: instant.truth, isNegated: true)), (true, came)]
            .filter { try side.admits($0.1) }
            .map { JSONValue.bool($0.0) }
        
        return [
            GroundReading(
                thing: thing("comes", subject, in: instant.branch),
                values: .array(values)
            ),
            GroundReading(
                thing: thing("came", subject, in: instant.branch),
                values: try range(of: instant.node, where: [came], over: side, history: history)
            )
        ]
    }
    
    /// The stage a reference without `stage` at an anchor's point means and the stage a stop without `stage` belongs
    /// to, each by the event of its start, and the personal time of the stages `age` and `lived` read.
    private func stageReadings(over side: HistorySide, history: History) throws -> [GroundReading] {
        var readings: [GroundReading] = []
        for referent in referents {
            guard let node = history.node(of: referent.point), let at = thing(of: referent.point) else { continue }
            
            let (pick, agreement) = history.map.pick(of: referent.entity, stage: nil, at: node)
            let meant = try referent.stages.filter { key in
                let holding = history.map.holding(key, from: node, to: node)
                
                return try side.admits(history.map.reading(TimeConstraint(pick.picking(key) + holding).and(agreement)))
            }
            readings.append(GroundReading(
                thing: object([JSONMember(name: "referent", value: object([
                    member("entity", referent.entity),
                    JSONMember(name: "at", value: at)
                ]))]),
                values: sorted(meant.map(\.json))
            ))
        }
        for (entity, stop) in stops {
            let belonging = try history.map.stages(endedBy: stop).filter { key in
                try side.admits(world.supervaluation.stopping(stop, as: key, in: branch))
            }
            readings.append(GroundReading(
                thing: object([JSONMember(name: "stop", value: object([
                    member("entity", entity),
                    member("event", stop.event)
                ]))]),
                values: sorted(belonging.map(\.json))
            ))
        }
        for (key, point) in personal {
            guard let at = thing(of: point), let length = history.personalTime(of: key, at: point) else { continue }
            
            let thing = object(stage(key) + [JSONMember(name: "at", value: at)])
            readings.append(GroundReading(
                thing: object([JSONMember(name: "personal", value: thing)]),
                values: .object(JSONObject(distinct: length.members))
            ))
        }
        
        return readings
    }
    
    /// The readings with each thing read more than once, as the stops of one entity an event holds, read once: lists of
    /// values joined, other values the first.
    private func merged(_ readings: [GroundReading]) -> [GroundReading] {
        var merged: [GroundReading] = []
        var indices: [CodePointString: Int] = [:]
        for reading in readings {
            guard let index = indices[reading.key] else {
                indices[reading.key] = merged.count
                merged.append(reading)
                continue
            }
            
            if case let .array(first) = merged[index].values, case let .array(other) = reading.values {
                merged[index] = GroundReading(thing: reading.thing, values: sorted(first + other))
            }
        }
        
        return merged
    }
    
    private func partaking(
        _ key: StageKey,
        at event: String,
        role: CodePointString?,
        isNegated: Bool,
        in read: String?
    ) -> [TimeConstraint] {
        world.supervaluation.partaking(key, at: event, role: role, isNegated: isNegated, in: read)
    }
    
    /// `[false]`, `[true]` or both: the truth values the node names in some history of the side.
    private func truths(of node: Int, over side: HistorySide) throws -> JSONValue {
        .array(try [true, false]
            .filter { try side.admits(ChoiceTable.truth(of: node, isNegated: !$0)) }
            .sorted { !$0 && $1 }
            .map { .bool($0) })
    }
    
    /// A value of an `initial` reading: an attribute's value, and for a relation `true` for the fluent without `value`
    /// and `{"value": <value>}` for one with it, which a boolean value alone would write alike.
    private func written(_ value: JSONValue?, of key: FluentKey) -> JSONValue {
        guard case .relation = key else { return value ?? .null }
        
        return value.map { object([JSONMember(name: "value", value: $0)]) } ?? .bool(true)
    }
    
    /// The value of an `initial` reading for none of the values: `null` for an attribute, `false` for a relation.
    private func none(of key: FluentKey) -> JSONValue {
        guard case .relation = key else { return .null }
        
        return .bool(false)
    }
    
    /// The runs of numbers of places the loose place `place` contains at the point in every history of the side, as the
    /// proposition or a record has something lie in it there: those that go along with the first mover the climb of
    /// such a thing meets, which is in `place` too.
    private func contents(of place: String, at point: TimePoint, isNegated: Bool) -> [ClosedRange<Int>] {
        guard containment.loose.contains(place) else { return [] }
        
        let map = world.history.map.reading(in: branch)
        
        return (lying + Self.lying(where: proposition, isNegated: isNegated)).flatMap { held -> [ClosedRange<Int>] in
            guard
                held.place == place,
                held.point == point,
                // A place is read in the stage a reference without `stage` means, which may be another than the named.
                held.stage == nil || map.stages(meant: held.entity, stage: nil, at: nil).count == 1,
                case let .mover(mover) = containment.climb(from: held.entity, to: place)
            else {
                return []
            }
            
            return containment.fixedRuns(of: mover)
        }
    }
    
    /// The places the node, a position of `entity`, names in some history of the side in which each of `given`
    /// holds, those in which the position says where the entity is, and `null` where it names somewhere no record names
    /// in one. The places numbered `contents` lie in `entity` in each, so it is in none of them.
    private func positions(
        of node: Int,
        of entity: String,
        containing contents: [ClosedRange<Int>],
        where given: [TimeConstraint],
        over side: HistorySide
    ) throws -> JSONValue {
        let places = world.supervaluation.places
        guard !places.isEmpty else { return .array(try side.admits(given) ? [.null] : []) }
        
        // A position in a place the entity contains is read as in none, which the side then admits too.
        let contained = world.supervaluation.contained(by: entity) + contents
        var found: [JSONValue] = try places.indices
            .filter { index in !contained.contains { $0.contains(index + 1) } }
            .filter { index in
                let named = ChoiceTable.position(node, in: (index + 1)...(index + 1), isNegated: false)
            
                return try side.admits(given + [named])
            }
            .map { .string(places[$0]) }
        if try side.admits(given + [ChoiceTable.position(node, in: 1...places.count, isNegated: true)]) {
            found.append(.null)
        }
        
        return sorted(found)
    }
    
    /// The range of the node over the histories of the side in which each of `constraints` holds; `null` where in none.
    private func range(
        of node: Int,
        where constraints: [TimeConstraint],
        over side: HistorySide,
        history: History
    ) throws -> JSONValue {
        guard let solutions = try side.admitting(constraints) else { return .null }
        
        return history.holding(solutions).timeRange(ofNode: node).json
    }
    
    /// The values each once, in ascending order as JSON text in the compact form.
    private func sorted(_ values: [JSONValue]) -> JSONValue {
        var entries = JSONEntryList()
        for value in values {
            entries.append(value)
        }
        
        return .array(entries.values)
    }
    
    /// The entity an unrecorded instant is of, with the stage it lies in where each has its own.
    private func comer(_ entity: String, at instant: UnrecordedInstant) -> [JSONMember] {
        instant.key.map(stage) ?? [member("entity", entity)]
    }
    
    /// The thing a choice read in `read` is, with that branch where it is not the item's.
    private func thing(_ name: String, _ value: JSONValue, in read: String?) -> JSONValue {
        let other = read == branch ? nil : read
        
        return object([JSONMember(name: name, value: value)] + (other.map { [member("branch", $0)] } ?? []))
    }
    
    /// The members naming a stage: its entity, and the event of its start, `null` for a first stage with none.
    private func stage(_ key: StageKey) -> [JSONMember] {
        [member("entity", key.entity), JSONMember(name: "stage", value: key.json)]
    }
    
    private func member(_ name: String, _ text: String) -> JSONMember {
        JSONMember(name: name, value: .string(text))
    }
    
    private func object(_ members: [JSONMember]) -> JSONValue {
        .object(JSONObject(distinct: members))
    }
    
    /// What lies where in each history in which the proposition is true, or false where `isNegated`: what is known is
    /// so, and of what is not known nothing follows.
    private static func lying(where proposition: Proposition, isNegated: Bool = false) -> [Lying] {
        switch proposition {
        case let .located(entity, stage, place, .anchor(anchor)) where !isNegated:
            return [(entity: entity, stage: stage, place: place, point: point(of: anchor))]
            
        case let .knows(_, _, .proposition(known), _, _) where !isNegated:
            return lying(where: known)
            
        case let .not(inner):
            return lying(where: inner, isNegated: !isNegated)
            
        default:
            return []
        }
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
    
    /// The references to an entity the proposition reads at an anchor's point, each with whether it reads personal
    /// time there.
    private static func references(
        of proposition: Proposition
    ) -> [(entity: String, stage: String?, point: TimePoint, isPersonal: Bool)] {
        switch proposition {
        case let .exists(entity, stage, .anchor(anchor)),
             let .located(entity, stage, _, .anchor(anchor)),
             let .knows(.some(entity), stage, _, .anchor(anchor), _),
             let .believes(.some(entity), stage, _, .anchor(anchor), _):
            return [(entity: entity, stage: stage, point: point(of: anchor), isPersonal: false)]
            
        case let .fluent(fluent, stage, .anchor(anchor)):
            return [(entity: fluent.entity, stage: stage, point: point(of: anchor), isPersonal: false)]
            
        case let .age(entity, stage, _, .anchor(anchor), _):
            return [(entity: entity, stage: stage, point: point(of: anchor), isPersonal: true)]
            
        case let .lived(entity, stage, from, to, _):
            return [from, to].map { (entity: entity, stage: stage, point: point(of: $0), isPersonal: true) }
            
        case let .not(inner), let .holdsIn(_, inner):
            return references(of: inner)
            
        default:
            return []
        }
    }
    
    private static func points(of moment: Moment) -> [TimePoint] {
        switch moment {
        case let .anchor(anchor):
            return [point(of: anchor)]
            
        case let .time(time):
            return points(of: time)
            
        case let .span(from, to):
            return [from, to]
        }
    }
    
    private static func points(of time: Time) -> [TimePoint] {
        time.forms.compactMap { form in
            switch form {
            case let .offset(_, anchor, _, _, _), let .bound(_, anchor):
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
