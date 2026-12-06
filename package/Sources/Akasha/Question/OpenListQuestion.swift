//
//  OpenListQuestion.swift
//  Akasha
//

/// `open` (AKASHA-6, Questions, Open questions): the open questions of the branch, of `kind` alone where it is given,
/// in the order of their kinds and then by key.
struct OpenListQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{"kind"?: "undecided" | "time" | "source" | "way" | "claim"}"#
    static let answer = "the open questions, of the given kind alone"
    
    private let world: WorldHistory
    private let kinds: [OpenQuestionKind]
    
    // MARK: - Initializer
    /// A `kind` the table of AKASHA-6 does not give is `"form"` at `/kind`.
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
