//
//  RecordTimeReader.swift
//  Akasha
//

// Reads the time constraints a record makes (AKASHA-1, Validation): an event's points and the fields that place them
// (AKASHA-8, Events in time), the stages its `exists` effects, participant entries and places mean (AKASHA-8, Stages
// and personal time; AKASHA-4, Event fields read here), the bound each source its `learns` effects give puts on
// coming to know, and what its `learns` effects and `uses` entries assert (AKASHA-4, Ways of knowing; AKASHA-2,
// Facts), another calendar's start and each era's (AKASHA-3), and a statement whose proposition speaks of time,
// stages, personal time, events, fluents, whereabouts, knowing, believing or `text` (AKASHA-8, Time in propositions;
// AKASHA-2, Propositions, Claims; AKASHA-4). A `believes` effect, a claim, adds no constraint of its own.
struct RecordTimeReader {
    // MARK: - Property
    // The effects whose values a time refusal quotes (AKASHA-1, Refusals).
    private static let quotedEffects = ["exists", "location", "learns"]
    
    private let table: PointTable
    private let reader: TimeFormReader
    private let stageReader: StageTimeReader
    private let eventReader: EventPropositionReader
    private let fluentReader: FluentTimeReader
    private let whereaboutsReader: WhereaboutsReader
    private let knowledgeReader: KnowledgeReader
    private let choices: ChoiceTable
    
    // MARK: - Initializer
    init(
        table: PointTable,
        reader: TimeFormReader,
        stageReader: StageTimeReader,
        eventReader: EventPropositionReader,
        fluentReader: FluentTimeReader,
        whereaboutsReader: WhereaboutsReader,
        knowledgeReader: KnowledgeReader,
        choices: ChoiceTable
    ) {
        self.table = table
        self.reader = reader
        self.stageReader = stageReader
        self.eventReader = eventReader
        self.fluentReader = fluentReader
        self.whereaboutsReader = whereaboutsReader
        self.knowledgeReader = knowledgeReader
        self.choices = choices
    }
    
    // MARK: - Public
    func read(_ record: CanonRecord) -> RecordTime? {
        switch record.form {
        case let .event(event):
            return read(event, of: record)
            
        case let .calendar(calendar):
            return read(calendar, of: record)
            
        case let .statement(statement):
            return read(statement, of: record)
            
        default:
            return nil
        }
    }
    
    // The constraints a proposition makes in one history, or its negation: `not` swaps them and `in` reads its
    // proposition at the same instants, as one placement of the points serves every branch (AKASHA-1, Validation).
    // Outside a window is one of several alternatives. Each set of constraints holds in every history where the
    // proposition holds, or fails where negated, so a negation whose outside is not known adds no constraint.
    func constraints(of proposition: Proposition, isNegated: Bool) -> [TimeConstraint] {
        switch proposition {
        case let .when(point, time):
            let node = reader.node(of: point)
            
            return holding(node, in: reader.windows(of: time, for: node), isNegated: isNegated)
            
        case let .elapsed(from, to, value):
            let node = reader.node(of: to)
            
            return holding(node, in: [reader.window(placing: value, after: from, for: node)], isNegated: isNegated)
            
        case let .precedes(earlier, later):
            let end = table.node(.event(earlier, .end))
            let start = table.node(.event(later, .start))
            
            return isNegated
                ? [TimeConstraint([.difference(from: end, to: start, most: Bound(0, isStrict: true))])]
                : [TimeConstraint([.difference(from: start, to: end, most: Bound(0))])]
            
        case let .not(inner):
            return constraints(of: inner, isNegated: !isNegated)
            
        case let .holdsIn(_, inner):
            return constraints(of: inner, isNegated: isNegated)
            
        case .exists, .age, .lived:
            return stageReader.constraints(of: proposition, isNegated: isNegated)
            
        case .did, .says:
            return eventReader.constraints(of: proposition, isNegated: isNegated)
            
        case let .fluent(fluent, stage, at):
            return fluentReader.constraints(of: fluent, stage: stage, at: at, isNegated: isNegated)
            
        case let .located(entity, stage, place, at):
            return whereaboutsReader.constraints(of: entity, stage: stage, place: place, at: at, isNegated: isNegated)
            
        case let .knows(entity, stage, knowledge, at, except):
            var truth: TimeConstraint?
            if case let .proposition(inner) = knowledge {
                // A conjunct left out where the alternatives are too many leaves a wider set.
                let read = constraints(of: inner, isNegated: isNegated)
                truth = read.reduce(TimeConstraint.always) { truth, constraint in truth.and(constraint) ?? truth }
            }
            
            return knowledgeReader.constraints(
                of: entity,
                stage: stage,
                knowledge: knowledge,
                at: at,
                except: except ?? [],
                truth: truth,
                isNegated: isNegated
            )
            
        case let .believes(entity, stage, that, at, except):
            return knowledgeReader.constraints(
                of: entity,
                stage: stage,
                believing: that,
                at: at,
                except: except ?? [],
                isNegated: isNegated
            )
            
        case let .text(_, .some(truth)):
            return truth != isNegated ? [] : [.never]
            
        case let .text(text, nil):
            return [choices.text(text, isNegated: isNegated)]
        }
    }
    
    // MARK: - Private
    // Its start, its end not before it, and each presence inside it in the order start, `from`, `to`, end.
    private func read(_ event: Event, of record: CanonRecord) -> RecordTime {
        let start = table.node(.event(record.id, .start))
        let end = table.node(.event(record.id, .end))
        var points: [TimePoint] = [.event(record.id, .start), .event(record.id, .end)]
        var constraints = [TimeConstraint([.difference(from: end, to: start, most: Bound(0))])]
        if let time = event.time {
            constraints.append(membership(time, for: start))
            if event.duration == nil, event.end == nil {
                constraints.append(membership(time, for: end))
            }
        }
        if let duration = event.duration {
            constraints.append(lasting(duration, from: start, to: end))
        }
        if let time = event.end {
            constraints.append(membership(time, for: end))
        }
        for (index, participant) in (event.participants ?? []).enumerated() {
            var presence = [start, end]
            for (boundary, moment) in [(Boundary.start, participant.from), (Boundary.end, participant.to)] {
                guard let moment else { continue }
                
                let point = TimePoint.entry(record.id, index: index, boundary)
                let node = table.node(point)
                points.append(point)
                constraints.append(placing(node, at: moment))
                presence[boundary == .start ? 0 : 1] = node
            }
            if presence != [start, end] {
                let order = [start] + presence + [end]
                constraints.append(TimeConstraint(zip(order, order.dropFirst()).map { earlier, later in
                    .difference(from: later, to: earlier, most: Bound(0))
                }))
            }
        }
        constraints += stageReader.constraints(of: event, id: record.id)
        constraints += knowledgeReader.constraints(of: event, id: record.id)
        if event.branches == nil {
            for proposition in knowledgeReader.asserted(by: event) {
                constraints += self.constraints(of: proposition, isNegated: false)
            }
        }
        
        return RecordTime(
            id: record.id,
            says: says(record, fields: ["time", "duration", "end", "occurrence_of", "place"]),
            points: points,
            constraints: constraints
        )
    }
    
    // Another calendar's start, and each era's start, placed as an event's start is (AKASHA-3, Other calendars).
    private func read(_ calendar: WorldCalendar, of record: CanonRecord) -> RecordTime {
        var points: [TimePoint] = []
        var constraints: [TimeConstraint] = []
        if calendar.base != nil, let start = calendar.start {
            let point = TimePoint.calendar(record.id, era: nil)
            let node = table.node(point)
            points.append(point)
            switch start {
            case let .anchor(anchor):
                constraints.append(placing(node, at: .anchor(anchor)))
                
            case let .time(time):
                constraints.append(membership(time, for: node))
                
            case let .date(date):
                constraints.append(placing(node, atStartOf: date))
            }
        }
        for era in calendar.eras {
            let point = TimePoint.calendar(record.id, era: era.name)
            points.append(point)
            constraints.append(membership(era.start, for: table.node(point)))
        }
        
        return RecordTime(
            id: record.id,
            says: says(record, fields: ["start"]),
            points: points,
            constraints: constraints
        )
    }
    
    private func read(_ statement: Statement, of record: CanonRecord) -> RecordTime {
        RecordTime(
            id: record.id,
            says: says(record, fields: ["holds"]),
            points: points(of: statement.holds),
            constraints: constraints(of: statement.holds, isNegated: false)
        )
    }
    
    private func holding(_ node: Int, in windows: [PointWindow], isNegated: Bool) -> [TimeConstraint] {
        guard isNegated else { return [TimeConstraint(windows.flatMap { $0.membership(of: node) })] }
        
        var alternatives: [[TimeAtom]] = []
        for window in windows {
            guard let outside = window.complement(of: node) else { return [] }
            
            alternatives += outside
        }
        
        return [TimeConstraint(alternatives: alternatives)]
    }
    
    private func points(of proposition: Proposition) -> [TimePoint] {
        switch proposition {
        case let .when(anchor, _):
            return [point(of: anchor)]
            
        case let .elapsed(from, to, _):
            return [point(of: from), point(of: to)]
            
        case let .precedes(earlier, later):
            return [.event(earlier, .end), .event(later, .start)]
            
        case let .not(inner):
            return points(of: inner)
            
        case let .holdsIn(_, inner):
            return points(of: inner)
            
        case let .exists(_, _, .anchor(anchor)), let .age(_, _, _, .anchor(anchor), _),
            let .fluent(_, _, .anchor(anchor)), let .located(_, _, _, .anchor(anchor)),
            let .knows(_, _, _, .anchor(anchor), _), let .believes(_, _, _, .anchor(anchor), _):
            return [point(of: anchor)]
            
        case let .lived(_, _, from, to, _):
            return [point(of: from), point(of: to)]
            
        default:
            return []
        }
    }
    
    private func point(of anchor: Anchor) -> TimePoint {
        .event(anchor.event, anchor.point == .start ? .start : .end)
    }
    
    private func membership(_ time: Time, for node: Int) -> TimeConstraint {
        TimeConstraint(reader.windows(of: time, for: node).flatMap { $0.membership(of: node) })
    }
    
    // An anchor places the point at the anchor's point, a time as an event's `time` places its start.
    private func placing(_ node: Int, at moment: Moment) -> TimeConstraint {
        switch moment {
        case let .anchor(anchor):
            let anchorNode = reader.node(of: anchor)
            
            return TimeConstraint([
                .difference(from: anchorNode, to: node, most: Bound(0)),
                .difference(from: node, to: anchorNode, most: Bound(0))
            ])
            
        case let .time(time):
            return membership(time, for: node)
        }
    }
    
    private func placing(_ node: Int, atStartOf date: CalendarDate) -> TimeConstraint {
        do {
            let start = try reader.start(of: date)
            
            return TimeConstraint([
                .difference(from: start.node, to: node, most: Bound(start.offset)),
                .difference(from: node, to: start.node, most: Bound(try start.offset.negated()))
            ])
        } catch {
            return TimeConstraint([.never])
        }
    }
    
    // The end lies after the start by as long as the span lasts (AKASHA-8, Events in time).
    private func lasting(_ span: Span, from start: Int, to end: Int) -> TimeConstraint {
        do {
            let lasting = try reader.lasting(span)
            var atoms: [TimeAtom] = []
            if let least = lasting.least {
                atoms.append(.difference(from: end, to: start, most: Bound(try least.value.negated())))
            }
            if let most = lasting.most {
                atoms.append(.difference(from: start, to: end, most: most))
            }
            
            return TimeConstraint(atoms)
        } catch {
            return TimeConstraint([.never])
        }
    }
    
    // From a JSON Pointer within the record to the value there, for each value that makes a time constraint: the
    // `fields` it holds, each entry of `participants` and `uses`, each `exists`, `location` and `learns` effect, and
    // each era's `start` (AKASHA-1, Refusals).
    private func says(_ record: CanonRecord, fields: [String]) -> JSONObject {
        var members: [JSONMember] = []
        for field in fields {
            if let value = record.object[field] {
                members.append(JSONMember(name: JSONPointer().appending(field).text, value: value))
            }
        }
        for field in ["participants", "uses", "effects", "eras"] {
            guard case let .array(entries) = record.object[field] else { continue }
            
            for (index, entry) in entries.enumerated() {
                let pointer = JSONPointer().appending(field).appending(index)
                switch field {
                case "effects":
                    guard
                        case let .object(effect) = entry,
                        case let .string(kind) = effect["kind"],
                        RecordTimeReader.quotedEffects.contains(kind)
                    else {
                        continue
                    }
                    
                    members.append(JSONMember(name: pointer.text, value: entry))
                    
                case "eras":
                    guard case let .object(era) = entry, let start = era["start"] else { continue }
                    
                    members.append(JSONMember(name: pointer.appending("start").text, value: start))
                    
                default:
                    members.append(JSONMember(name: pointer.text, value: entry))
                }
            }
        }
        
        return JSONObject(distinct: members)
    }
}
