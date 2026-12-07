//
//  QuestionAsker.swift
//  Akasha
//

/// Asks a question of a world: reads its input, refuses with every value at fault, and otherwise answers it, in a world
/// with branches in the branch the input names or else in each branch, with the list of each answer cut to the page
/// the input gives. The view, `branch` and `marks`, is read here for every question, before the question's own members.
/// The histories of the world are found only for a question that reads them, before it is answered.
struct QuestionAsker {
    // MARK: - Property
    /// The questions this implementation answers, by name, in the order of their rows.
    static var questions: [(name: String, type: any Question.Type)] {
        [
            ("record", RecordQuestion.self),
            ("find", FindQuestion.self),
            ("search", SearchQuestion.self),
            ("timeline", TimelineQuestion.self),
            ("between", BetweenQuestion.self),
            ("order", OrderQuestion.self),
            ("age", AgeQuestion.self),
            ("stages", StagesQuestion.self),
            ("who", WhoQuestion.self),
            ("where", WhereQuestion.self),
            ("truth", TruthQuestion.self),
            ("changes", ChangesQuestion.self),
            ("claims", ClaimsQuestion.self),
            ("open", OpenListQuestion.self),
            ("fit", FitQuestion.self)
        ]
    }
    
    /// The names of `questions`.
    static var names: Set<String> {
        Set(questions.map(\.name))
    }
    
    private let world: WorldHistory
    /// The input as a whole is not of its form.
    private let whole = QuestionReason(field: "", problem: .form)
    
    // MARK: - Initializer
    init(world: WorldHistory) {
        self.world = world
    }
    
    // MARK: - Public
    /// The answer to the question `name`, one of `names`, whose input is the JSON text `input`. It refuses with a
    /// `QuestionRefusal`, or with the time phase's refusal where the question reads histories and the records allow
    /// none.
    func answer(_ name: String, input text: [UInt8]) throws -> JSONValue {
        try asked(name, input: text).answer
    }
    
    /// The answer to the question `name`, one of `names`, whose input is the JSON text `input`, and whether it reads
    /// the histories the records allow. It refuses as `answer` does.
    func asked(
        _ name: String,
        input text: [UInt8]
    ) throws -> (answer: JSONValue, readsHistories: Bool) {
        guard let type = Self.questions.first(where: { $0.name == name })?.type else {
            throw QuestionRefusal(reasons: [whole])
        }
        guard case let .object(object)? = try? JSONParser().parse(text) else {
            throw QuestionRefusal(reasons: [whole])
        }
        
        var fields = FieldObject(object: object, pointer: JSONPointer())
        let view = QuestionView(&fields, world: world)
        let input = QuestionInput(object: fields, view: view)
        let question = type.init(input)
        let branches = world.canon.branches
        let page = type.list == nil ? nil : Page(input.field("page"), reader: input.reader)
        let reasons = input.closedReasons()
        guard reasons.isEmpty, let question else { throw QuestionRefusal(reasons: reasons.isEmpty ? [whole] : reasons) }
        guard !view.isUnplaced else {
            throw QuestionRefusal(reasons: [QuestionReason(field: "/marks", problem: .time)])
        }
        
        let readsHistories = question.readsHistories || !view.marks.isEmpty
        if readsHistories {
            try view.world.find()
        }
        guard !branches.isEmpty, view.branch == nil, !question.isAnsweredOnceAsAsked else {
            let answers = try paged(question.answers(in: [view.branch]), by: page, list: type.list)
            
            return (answer: .object(JSONObject(distinct: answers.first ?? [])), readsHistories: readsHistories)
        }
        
        let answers = try paged(question.answers(in: branches), by: page, list: type.list)
        let entries = zip(branches, answers).map { branch, members in
            JSONValue.object(JSONObject(distinct: [JSONMember(name: "branch", value: .string(branch))] + members))
        }
        
        return (
            answer: .object(JSONObject(distinct: [JSONMember(name: "branches", value: .array(entries))])),
            readsHistories: readsHistories
        )
    }
    
    // MARK: - Private
    /// Each answer with its list `list` cut to `page`, where both are given.
    private func paged(_ answers: [[JSONMember]], by page: Page?, list: String?) -> [[JSONMember]] {
        guard let page, let list else { return answers }
        
        return answers.map { page.cut($0, list: list) }
    }
}
