//
//  TruthQuestion.swift
//  Akasha
//

/// `truth`: each item's truth in the order asked, over the histories the view gives, or `not-in-canon` where its
/// proposition names an id the world does not hold or a record not of the type or kind its field requires. With
/// `subset`, a truth is taken over the constraints of the records it names and of the view's marks alone. With
/// `"grounds": true`, an item `true`, `false` or `open` holds what decides it, a mark's point by the mark's name.
struct TruthQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{"subset"?: [<id>], "grounds"?: <boolean>, "#
        + #""items": [{"label": <string>, "proposition": <proposition>}]}"#
    static let answer = #"{"items": [{"label": <string>, "truth": <truth>, "grounds"?: <grounds>}]}"#
    static let answerFields = [
        "items: each item, in the order asked",
        "  label: the item's label, as given",
        "  truth: the item's truth, over the time constraints of the records subset names and of the view's marks"
            + #", where it is given: then "true" where they allow no history with it false, "false" where they allow "#
            + #"none with it true, and "undecided" otherwise, as a history they allow may not be one the world allows"#,
        #"  grounds: with "grounds": true, for a truth "true", "false" or "open", what the records decide it by, "#
            + "none where the search for the histories of either side stopped at a limit:"
    ] + TruthGrounds.forms.map { "    \($0)" }
    
    private let world: WorldHistory
    /// The names of the view's marks, by the ids of their events.
    private let names: [String: String]
    /// The ids of the records in the subset with the marks' own, where the input gives `subset`.
    private let subset: Set<String>?
    /// In the order asked, each proposition with the ids it names.
    private let items: [TruthItem]
    private let isGrounded: Bool
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let names = Dictionary(input.view.marks.map { ($0.id, $0.name) }) { first, _ in first }
        let subset = input.reader.ids(input.field("subset"), of: .record).map { Set($0).union(names.keys) }
        let isGrounded = input.reader.boolean(input.field("grounds")) ?? false
        
        var items: [TruthItem] = []
        let start = input.reader.problemCount
        let elements = input.reader.array(input.required("items")) ?? []
        for element in elements {
            guard var object = input.reader.object(element) else { continue }
            
            let label = input.reader.string(object.required("label", in: input.reader))
            let field = object.required("proposition", in: input.reader)
            object.close(in: input.reader)
            guard let field else { continue }
            
            let reader = FormReader(marks: input.reader.marks)
            let proposition = Proposition(field, reader: reader)
            input.take(reader)
            if let label, let proposition {
                items.append(TruthItem(
                    label: label,
                    proposition: proposition,
                    written: field.value,
                    references: reader.references
                ))
            }
        }
        guard input.reader.problemCount == start, items.count == elements.count else { return nil }
        
        self.world = input.world
        self.names = names
        self.subset = subset
        self.items = items
        self.isGrounded = isGrounded
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let grounds = TruthGrounds(world: world, marks: names, subset: subset)
        
        return branches.map { branch in
            let answers = items.map { item in
                let isInCanon = item.references.allSatisfy { $0.reason(of: "", in: world.canon) == nil }
                let truth = isInCanon ? truth(of: item.proposition, in: branch, over: world.supervaluation) : nil
                var members = [
                    JSONMember(name: "label", value: .string(item.label)),
                    JSONMember(name: "truth", value: .string(truth?.rawValue ?? "not-in-canon"))
                ]
                if isGrounded, let truth, let found = grounds.grounds(of: item, truth: truth, in: branch) {
                    members.append(JSONMember(name: "grounds", value: found))
                }
                
                return JSONValue.object(JSONObject(distinct: members))
            }
            
            return [JSONMember(name: "items", value: .array(answers))]
        }
    }
    
    // MARK: - Private
    private func truth(of proposition: Proposition, in branch: String?, over supervaluation: Supervaluation) -> Truth {
        guard let subset else { return supervaluation.truth(of: proposition, in: branch) }
        
        return supervaluation.truth(of: proposition, in: branch, over: subset)
    }
}
