//
//  WhereQuestion.swift
//  Akasha
//

/// `where` (AKASHA-6, Questions): each place where the entity's `located` proposition at an anchor's point or a time
/// is `true`, and each where it is `open` and a stay makes it `true` in some history, with the events of the stays
/// that may (AKASHA-4, Whereabouts in one history). Each where it is `undecided` is listed as an `open` one is
/// (AKASHA-6, Answers).
///
/// A place is a candidate where a stay of a stage the reading may mean lies at a place it contains; a `located` that is
/// `true` needs such a stay, as a position no stay gives is free. A stay may make it `true` where its stage may hold
/// the point and the stay may hold it, as far as the bounds between their points tell.
struct WhereQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{"entity": <id>, "stage"?: <event id>, "at": <anchor or time>}"#
    static let answer = "the places where the entity is, true or open, with the stays that place it there"
    
    private let reading: EntityReading
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        guard let reading = EntityReading(input) else { return nil }
        
        self.reading = reading
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let placed = reading.placed()
        
        return branches.map { branch in
            let places = placed.map { places(in: $0.world, at: $0.point, branch: branch) } ?? []
            
            return [JSONMember(name: "places", value: .array(places))]
        }
    }
    
    // MARK: - Private
    private func places(in world: WorldHistory, at point: TimePoint, branch: String?) -> [JSONValue] {
        let history = world.history.reading(in: branch)
        guard let node = history.node(of: point) else { return [] }
        
        let containment = PlaceContainment(canon: world.canon)
        let stays = reading.stages(in: history, at: point).flatMap { key in
            history.stays.stays(of: key, in: history.map)
        }.filter { stay in
            history.mayFollow(fromNode: stay.from, toNode: node) && history.mayFollow(fromNode: node, toNode: stay.to)
        }
        var places: Set<String> = []
        for stay in stays {
            places.insert(stay.place)
            places.formUnion(containment.containers(of: stay.place))
        }
        
        return places.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }.compactMap { place in
            let located = Proposition.located(
                entity: reading.entity,
                stage: reading.stage,
                place: place,
                at: reading.moment
            )
            let truth = world.supervaluation.truth(of: located, in: branch)
            let events = Set(stays.filter { containment.contains(place, $0.place) }.map(\.event))
            guard truth == .true || (truth == .open || truth == .undecided) && !events.isEmpty else { return nil }
            
            let sorted = events.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            
            return .object(JSONObject(distinct: [
                JSONMember(name: "place", value: .string(place)),
                JSONMember(name: "truth", value: .string(truth.rawValue)),
                JSONMember(name: "stays", value: .array(sorted.map { .string($0) }))
            ]))
        }
    }
}
