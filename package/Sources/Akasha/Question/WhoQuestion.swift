//
//  WhoQuestion.swift
//  Akasha
//

/// `who`: of an event, its `participants` and `involves` as recorded, and its knowers; of a proposition, its knowers
/// alone (`KnowerReader`), those of a point or a time where the input holds `at`. In a branch the event does not hold
/// in, it has no `participants` and no `involves`.
struct WhoQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let list: String? = "knowers"
    static let input = #"{"event": <event id>, "at"?: <anchor or time>} or {"that": <proposition>, "at"?: "#
        + "<anchor or time>}"
    static let answer = #"{"participants": [<participant>], "involves": [{"entity": <id>, "stage"?: <id>}], "#
        + #""knowers": [{"entity": <id>, "truth"?: <truth>, "ways": [{"way": <way>, "event": <id>, "of"?: <id>, "#
        + #""branch"?: <branch id>, "lasts"?: <span>, "lapse"?: <lapse>}], "stops": [<id>]}]}, or with that "#
        + #"{"knowers": [...]} alone"#
    static let answerFields = [
        "participants, involves: the event's own, as recorded and in its order, empty where it has none",
        "knowers: each entity with a way of knowing it, or a stop of knowing it, in every history; with at, each of "
            + "these who may know it there, and each other entity who surely does or whose truth stays undecided; "
            + "anyone else who exists then may still know it",
        "  entity: the knower",
        #"  truth: with at, whether the entity knows it there, read of one who exists then, as knows without entity "#
            + "is, so one who is gone is left out",
        "  ways: each way it knows it by, in the order of the ways below and then by event",
        #"    way: "participant": an entry of it in the event's participants; "learns": a learns effect of it; "#
            + #""tells": a learns effect of another whose from names it; "uses": a uses entry of it; "public": the "#
            + "event is public",
        "    event: the event whose record gives the way",
        "    of: with that, for a way of knowing the event a did proposition names, that event",
        "    branch: in a world with branches, the branch whose records give the way",
        "    lasts: the learns effect's lasts, as written",
        "    lapse: the lapse of that effect, for knowing what the way is a way of knowing",
        "  stops: the events that give each stop of its knowing"
    ]
    
    private let world: WorldHistory
    private let knowledge: Knowledge
    /// Where the knowing is read, `nil` for whoever has a way or a stop of it at any time.
    private let moment: Moment?
    
    // MARK: - Initializer
    /// Exactly one of `event` and `that`, else `"form"` at the input.
    init?(_ input: QuestionInput) {
        let field = input.field("event")
        let that = input.field("that")
        let event = input.reader.id(field, of: .event)
        let proposition = Proposition(that, reader: input.reader)
        let at = input.field("at")
        let moment = Moment(at, reader: input.reader)
        guard (field == nil) != (that == nil) else {
            input.report(.form, at: JSONPointer())
            return nil
        }
        guard (at == nil) == (moment == nil) else { return nil }
        
        if let event {
            self.knowledge = .event(event)
        } else if let proposition {
            self.knowledge = .proposition(proposition)
        } else {
            return nil
        }
        self.moment = moment
        self.world = input.world
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let reader = KnowerReader(world: world)
        
        return branches.map { branch in
            var members: [JSONMember] = []
            if case let .event(event) = knowledge, let record = world.canon.record(event),
                record.holds(in: branch) {
                for name in ["participants", "involves"] {
                    members.append(JSONMember(name: name, value: record.object[name] ?? .array([])))
                }
            }
            let knowers = reader.knowers(of: knowledge, at: moment, in: branch)
            members.append(JSONMember(name: "knowers", value: .array(knowers)))
            
            return members
        }
    }
    
    // MARK: - Private
}
