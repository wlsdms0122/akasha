//
//  OpenListQuestion.swift
//  Akasha
//

/// `open`: the open questions of the branch `select` picks, in the order of their kinds and then by key.
struct OpenListQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let list: String? = "questions"
    static let input = #"{"select"?: <select>}, a type in select one of "question", "time", "source", "route", "#
        + #""claim""#
    static let answer = #"{"questions": [<open question>]}"#
    static let answerFields = [
        "questions: the open questions select picks, of each kind in the order below and within a kind by its first "
            + "fields, by the events each names; an open question is one of:",
        #"  {"kind": "question", "id": <id>}: a question record"#,
        #"  {"kind": "time", "event": <id>}: an event whose start is unbounded on either side"#,
        #"  {"kind": "source", "entity": <id>, "event": <id> or "that": <proposition>, "by": [<id>]}: what the "#
            + "entity tells or acts on with no source of its knowing it before; by the events of those tellings and "
            + "actings",
        #"  {"kind": "route", "entity": <id>, "places": [<id>, <id>], "trips": [{"stays": [<id>, <id>], "#
            + #""gap": <bound>}], "known": <integer>}: by what route the entity got between the two places, in less "#
            + "time than the shortest recorded route takes; trips each pair of its stays that raises it, by the "
            + "records that give them, an event or the place whose within gives a lasting one, with gap the most "
            + "time between them, and known the shortest recorded route time in granules of the reference calendar's "
            + "last unit",
        #"  {"kind": "claim", "claim": <name>}: a claim whose truth is "open""#
    ]
    
    private let world: WorldHistory
    private let kinds: [OpenQuestionKind]
    private let selection: SelectionReader
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let selectField = input.field("select")
        let types = OpenQuestionKind.allCases.map(\.rawValue)
        let selection = Selection(selectField, types: types, reader: input.reader)
        guard selectField == nil || selection != nil else { return nil }
        
        self.world = input.world
        let kind = selection?.type.flatMap { OpenQuestionKind(rawValue: $0) }
        self.kinds = kind.map { [$0] } ?? OpenQuestionKind.allCases
        self.selection = SelectionReader(selection, world: input.world)
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let reader = OpenQuestionReader(world: world)
        
        return branches.map { branch in
            let questions = reader.questions(in: branch, of: kinds).compactMap { question -> JSONValue? in
                let picked = selection.truth(of: question.kind.rawValue, resting: question.events, in: branch)
                guard picked != .false, case let .object(object) = question.json else { return nil }
                
                return selection.entry(object.members, picked: picked)
            }
            
            return [JSONMember(name: "questions", value: .array(questions))]
        }
    }
    
    // MARK: - Private
}
