//
//  WhereQuestion.swift
//  Akasha
//

/// `where`: each place where the entity's `located` proposition is `true` or `undecided`, and each where it is `open`
/// and a stay makes it `true` in some history, with the events of those stays. A stay is asked of each place that may
/// contain its place at some instant (`PlaceContainment.possibleContainers(of:)`); a place no stay puts the entity in
/// may still be where it is in every history, as a statement may say.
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
        "  stays: the events of the stays that put it there, none where no event does"
    ]
    
    private let reading: EntityReading
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        guard let reading = EntityReading(input) else { return nil }
        
        self.reading = reading
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        // The stays are read at a mark the time places, the truths at the time, as a history in which it allows no
        // instant has the entity nowhere.
        let placed = reading.placed()
        let containment = PlaceContainment(canon: reading.world.canon)
        
        return branches.map { branch in
            let stays = placed.map { stays(in: $0.world, at: $0.point, $0.moment, within: containment, branch) }
            let places = stays.map { places(givenBy: $0, within: containment, in: branch) } ?? []
            
            return [JSONMember(name: "places", value: .array(places))]
        }
    }
    
    // MARK: - Private
    /// By place, the events of the stays that put the entity there at the point in some history, none for the stay a
    /// place's `within` gives, and whether such a history is found. A place is at itself by no stay.
    private func stays(
        in world: WorldHistory,
        at point: TimePoint,
        _ moment: Moment,
        within containment: PlaceContainment,
        _ branch: String?
    ) -> [String: (events: Set<String>, isFound: Bool)] {
        let history = world.history.reading(in: branch)
        guard let node = history.node(of: point) else { return [:] }
        
        var found: [String: (events: Set<String>, isFound: Bool)] = [:]
        for (key, held) in reading.stages(in: history, at: point) {
            for stay in history.stays.whereabouts(of: key, in: history.map) where stay.place != reading.entity {
                guard
                    stay.reference.map({ held.meanings(of: $0).contains { $0.key == key } }) ?? true,
                    stay.from.map({ history.mayFollow(fromNode: $0, toNode: node) }) ?? true,
                    stay.isCut != nil || stay.to.map({ history.mayFollow(fromNode: node, toNode: $0) }) ?? true
                else {
                    continue
                }
                
                func outcome(in place: String) -> SearchOutcome {
                    world.supervaluation.outcome(
                        ofPutting: stay,
                        of: key,
                        stage: reading.stage,
                        in: place,
                        at: moment,
                        in: branch
                    )
                }
                func put(in place: String, _ outcome: SearchOutcome) {
                    guard outcome != .empty else { return }
                    
                    let (events, isFound) = found[place] ?? (events: [], isFound: false)
                    found[place] = (
                        events: events.union([stay.event].compactMap { $0 }),
                        isFound: isFound || outcome == .found
                    )
                }
                let own = outcome(in: stay.place)
                guard own != .empty else { continue }
                
                // The places that contain the stay's place at every instant have the entity wherever that place does.
                let fixed = [stay.place] + containment.fixedContainers(of: stay.place)
                for place in fixed {
                    put(in: place, own)
                }
                let moving = containment.possibleContainers(of: stay.place).filter { place in
                    place != reading.entity && !fixed.contains(place)
                }
                for place in moving {
                    put(in: place, outcome(in: place))
                }
            }
        }
        
        return found
    }
    
    /// The places of the answer in ascending code point order: those where the entity may be in every history, and of
    /// the others those `stays` gives.
    private func places(
        givenBy stays: [String: (events: Set<String>, isFound: Bool)],
        within containment: PlaceContainment,
        in branch: String?
    ) -> [JSONValue] {
        let groups = [
            containment.places.filter { $0 == reading.entity },
            containment.places.filter { $0 != reading.entity && stays[$0] != nil },
            containment.places.filter { $0 != reading.entity && stays[$0] == nil }
        ]
        var truths: [String: Truth] = [:]
        for (place, truth) in groups.flatMap({ surely($0, in: branch) }) {
            truths[place] = truth
        }
        for (place, stay) in stays where truths[place] == nil {
            truths[place] = stay.isFound ? .open : truth(in: place, branch)
        }
        
        return truths
            .filter { $0.value != .false }
            .sorted { $0.key.utf8.lexicographicallyPrecedes($1.key.utf8) }
            .map { place, truth in
                let events = (stays[place]?.events ?? []).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
            
                return .object(JSONObject(distinct: [
                    JSONMember(name: "place", value: .string(place)),
                    JSONMember(name: "truth", value: .string(truth.rawValue)),
                    JSONMember(name: "stays", value: .array(events.map { .string($0) }))
                ]))
            }
    }
    
    /// Of `places`, those where the entity is in every history, or where that stays undecided, with that truth: none
    /// where a history is found with it in none of them, and otherwise those of each half. Each place is asked, as one
    /// inside another may be nearer by a route of its own than the place around it.
    private func surely(_ places: [String], in branch: String?) -> [(place: String, truth: Truth)] {
        let supervaluation = reading.world.supervaluation
        guard
            !places.isEmpty,
            supervaluation.outcome(ofFailing: places.map(located), in: branch) != .found
        else {
            return []
        }
        guard places.count > 1 else {
            return places
                .map { (place: $0, truth: truth(in: $0, branch)) }
                .filter { $0.truth == .true || $0.truth == .undecided }
        }
        
        let middle = places.count / 2
        
        return surely(Array(places[..<middle]), in: branch) + surely(Array(places[middle...]), in: branch)
    }
    
    private func truth(in place: String, _ branch: String?) -> Truth {
        reading.world.supervaluation.truth(of: located(in: place), in: branch)
    }
    
    private func located(in place: String) -> Proposition {
        .located(entity: reading.entity, stage: reading.stage, place: place, at: reading.moment)
    }
}
