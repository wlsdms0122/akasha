//
//  OpenListQuestion.swift
//  Akasha
//

/// `open`: the open questions of the branch, of `kind` alone where it is given, in the order of their kinds and then by
/// key.
struct OpenListQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{"kind"?: "question" | "time" | "source" | "route" | "claim"}"#
    static let answer = #"{"questions": [<open question>]}"#
    static let answerFields = [
        "questions: the open questions, of each kind in the order below and within a kind by its first fields; an "
            + "open question is one of:",
        #"  {"kind": "question", "id": <id>}: a question record"#,
        #"  {"kind": "time", "event": <id>}: an event whose start is unbounded on either side"#,
        #"  {"kind": "source", "entity": <id>, "event": <id> or "that": <proposition>, "by": [<id>]}: what the "#
            + "entity tells or acts on with no source of its knowing it before; by the events of those tellings and "
            + "actings",
        #"  {"kind": "route", "entity": <id>, "places": [<id>, <id>], "trips": [{"stays": [<id>, <id>], "#
            + #""gap": <bound>}], "known": <integer>}: by what route the entity got between the two places, in less "#
            + "time than the shortest recorded route takes; trips each pair of its stays that raises it, by the "
            + "events that give them, with gap the most time between them, and known the shortest recorded route "
            + "time in granules of the reference calendar's last unit",
        #"  {"kind": "claim", "claim": <name>}: a claim whose truth is "open""#
    ]
    
    private let world: WorldHistory
    private let kinds: [OpenQuestionKind]
    
    // MARK: - Initializer
    /// A `kind` that is not an `OpenQuestionKind` is `"form"` at `/kind`.
    init?(_ input: QuestionInput) {
        let kindField = input.field("kind")
        let kind = OpenQuestionKind(kindField, reader: input.reader)
        guard kindField == nil || kind != nil else { return nil }
        
        self.world = input.world
        self.kinds = kind.map { [$0] } ?? OpenQuestionKind.allCases
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let reader = OpenQuestionReader(world: world)
        
        return branches.map { branch in
            [JSONMember(name: "questions", value: .array(reader.questions(in: branch, of: kinds).map(\.json)))]
        }
    }
    
    // MARK: - Private
}
