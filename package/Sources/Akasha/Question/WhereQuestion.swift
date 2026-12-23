//
//  WhereQuestion.swift
//  Akasha
//

/// `where`: each place where the entity's `located` proposition is `true`, and each where it is `open` or `undecided`
/// and a stay may make it `true`, with the events of those stays. A candidate is a place that may contain the place of
/// a stay that may hold the point, at some instant (`PlaceContainment.possibleContainers(of:)`).
struct WhereQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let list: String? = "places"
    static let input = #"{"entity": <id>, "stage"?: <event id>, "at": <anchor or time>}"#
    static let answer = #"{"places": [{"place": <id>, "truth": "true" | "open", "stays": [<id>]}]}"#
    static let answerFields = [
        "places: each place where the entity is in every history, or where a stay puts it in some; a place it may "
            + "be at with no stay putting it there is not listed",
        "  place: the place",
        #"  truth: "true" where the entity is there, or inside it, in every history, "open" where a stay puts it "#
            + "there in some",
        "  stays: the events of the stays that put it there"
    ]
    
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
        let stays = reading.stages(in: history, at: point).flatMap { key, held in
            history.stays.stays(of: key, in: history.map).filter { stay in
                held.meanings(of: stay.reference).contains { $0.key == key }
            }
        }.filter { stay in
            history.mayFollow(fromNode: stay.from, toNode: node) && history.mayFollow(fromNode: node, toNode: stay.to)
        }
        var containers: [String: Set<String>] = [:]
        for stay in stays where containers[stay.place] == nil {
            containers[stay.place] = Set(containment.possibleContainers(of: stay.place) + [stay.place])
        }
        let places = containers.values.reduce(into: Set<String>()) { $0.formUnion($1) }
        
        return places.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }.compactMap { place in
            let located = Proposition.located(
                entity: reading.entity,
                stage: reading.stage,
                place: place,
                at: reading.moment
            )
            let truth = world.supervaluation.truth(of: located, in: branch)
            let events = Set(stays.filter { containers[$0.place]?.contains(place) ?? false }.map(\.event))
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
