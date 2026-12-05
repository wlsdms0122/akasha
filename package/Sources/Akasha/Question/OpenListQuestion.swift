//
//  OpenListQuestion.swift
//  Akasha
//

/// `open` (AKASHA-6, Questions, Open questions): the open questions of the branch, in the order of their kinds and then
/// by key.
struct OpenListQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{}"#
    static let answer = "the open questions"
    
    private let world: WorldHistory
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        self.world = input.world
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let reader = OpenQuestionReader(world: world)
        
        return branches.map { branch in
            [JSONMember(name: "questions", value: .array(reader.questions(in: branch).map(\.json)))]
        }
    }
    
    // MARK: - Private
}
