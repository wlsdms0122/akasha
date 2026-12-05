//
//  TimelineQuestion.swift
//  Akasha
//

/// `timeline` (AKASHA-6, Questions, Timeline): every event of the branch that each given field picks, with its range,
/// `true` where it is picked in every history and `open` where `during` picks it in some histories and not in others,
/// or `undecided`, listed as an `open` one is (AKASHA-6, Answers).
/// `entity` picks the events it is a participant of, is involved in, or is named in an effect of, as the effect's
/// `entity` or `a`, `b`, `place`, `from` or an entry of `to`; `place` picks those with a place reference to a place it
/// contains; `during` those whose start the time allows.
struct TimelineQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{"entity"?: <id>, "place"?: <place id>, "during"?: <time>}, at least one"#
    static let answer = "the events each given field picks, each with its range and its truth"
    
    private let world: WorldHistory
    private let entity: String?
    private let place: String?
    private let during: Time?
    
    // MARK: - Initializer
    /// At least one of `entity`, `place` and `during`, else `"form"` at the input.
    init?(_ input: QuestionInput) {
        let entityField = input.field("entity")
        let placeField = input.field("place")
        let duringField = input.field("during")
        let entity = input.reader.id(entityField, of: .entity)
        let place = input.reader.id(placeField, of: .place)
        let during = Time(duringField, reader: input.reader)
        guard entityField != nil || placeField != nil || duringField != nil else {
            input.report(.form, at: JSONPointer())
            return nil
        }
        guard
            entityField == nil || entity != nil,
            placeField == nil || place != nil,
            duringField == nil || during != nil
        else {
            return nil
        }
        
        self.world = input.world
        self.entity = entity
        self.place = place
        self.during = during
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let containment = PlaceContainment(canon: world.canon)
        
        return branches.map { branch in
            let events = world.canon.records.compactMap { record -> JSONValue? in
                guard let event = record.event, event.holds(in: branch) else { return nil }
                
                if let entity, !names(entity, event) {
                    return nil
                }
                if let place, !places(of: event).contains(where: { containment.contains(place, $0) }) {
                    return nil
                }
                var truth = Truth.true
                if let during {
                    let start = Anchor(event: record.id, point: .start)
                    truth = world.supervaluation.truth(of: .when(point: start, time: during), in: branch)
                    guard truth != .false else { return nil }
                }
                
                return entry(of: record.id, truth: truth)
            }
            
            return [JSONMember(name: "events", value: .array(events))]
        }
    }
    
    // MARK: - Private
    private func names(_ entity: String, _ event: Event) -> Bool {
        if (event.participants ?? []).contains(where: { $0.entity == entity }) {
            return true
        }
        if (event.involves ?? []).contains(where: { $0.entity == entity }) {
            return true
        }
        
        return (event.effects ?? []).contains { named(by: $0).contains(entity) }
    }
    
    /// The entities an effect names as the value of one of its own fields or an element of one, not inside its claim or
    /// its `that`.
    private func named(by effect: Effect) -> [String] {
        switch effect {
        case let .exists(entity, _):
            return [entity]
            
        case let .attribute(entity, _, _, _):
            return [entity]
            
        case let .relation(entity, _, _, counterpart, _):
            return [entity, counterpart]
            
        case let .location(entity, _, place, _, _):
            return [entity, place]
            
        case let .learns(entity, _, _, from, _, _):
            return [entity] + (from.map { [$0.entity] } ?? [])
            
        case let .says(entity, _, to, _):
            return [entity] + (to ?? []).map(\.entity)
            
        case let .believes(entity, _, _, _):
            return [entity]
        }
    }
    
    /// Its place references (AKASHA-4, Event fields read here): its `place`, the `place` of each entry of its
    /// `participants`, and the `place` of each `location` effect.
    private func places(of event: Event) -> [String] {
        var places = event.place.map { [$0] } ?? []
        places += (event.participants ?? []).compactMap(\.place)
        for effect in event.effects ?? [] {
            if case let .location(_, _, place, _, _) = effect {
                places.append(place)
            }
        }
        
        return places
    }
    
    /// The event's range: `earliest` its start's, `latest` its end's (AKASHA-8, Ranges, lengths and ages).
    private func entry(of event: String, truth: Truth) -> JSONValue {
        let start = world.history.timeRange(of: .event(event, .start))
        let end = world.history.timeRange(of: .event(event, .end))
        let range = TimeRange(earliest: start.earliest, latest: end.latest)
        
        return .object(JSONObject(distinct: [
            JSONMember(name: "id", value: .string(event)),
            JSONMember(name: "range", value: range.json),
            JSONMember(name: "truth", value: .string(truth.rawValue))
        ]))
    }
}
