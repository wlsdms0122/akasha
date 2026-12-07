//
//  TruthQuestion.swift
//  Akasha
//

/// `truth`: each item's truth in the order asked, over the histories with the marks placed in them, or `not-in-canon`
/// where its proposition names an id the world does not hold or a record not of the type or kind its field requires.
/// With `subset`, a truth is taken over the constraints of the records it names and of the marks alone. Marks no
/// history can place refuse, with one reason at `/marks`. With `"grounds": true`, an item `true`, `false` or `open`
/// holds what decides it.
struct TruthQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = false
    static let input = #"{"marks"?: {<name>: <mark>}, "subset"?: [<id>], "grounds"?: <boolean>, "#
        + #""items": [{"label": <string>, "proposition": <proposition>}]}"#
    static let answer = #"{"items": [{"label": <string>, "truth": <truth>, "grounds"?: <grounds>}]}"#
    static let answerFields = [
        "items: each item, in the order asked",
        "  label: the item's label, as given",
        "  truth: the item's truth, over the records subset names where it is given",
        #"  grounds: with "grounds": true, for a truth "true", "false" or "open", what the records decide it by:"#
    ] + TruthGrounds.forms.map { "    \($0)" }
    
    private let world: WorldHistory
    private let marks: [Mark]
    /// The names of the marks, by the ids of their events.
    private let names: [String: String]
    /// The ids of the records in the subset with the marks' own, where the input gives `subset`.
    private let subset: Set<String>?
    /// In the order asked, each proposition with the ids it names.
    private let items: [TruthItem]
    private let isGrounded: Bool
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let placer = MarkPlacer(world: input.world)
        var ids: [String: String] = [:]
        var marks: [Mark] = []
        if let field = input.field("marks"), let object = input.reader.jsonObject(field) {
            ids = placer.ids(for: object.members.map(\.name))
            input.add(marks: Array(ids.values))
            for member in object.members {
                let mark = Field(value: member.value, pointer: field.pointer.appending(member.name))
                guard RecordID(member.name) != nil, let id = ids[member.name] else {
                    input.report(.form, at: mark.pointer)
                    continue
                }
                guard let read = Self.mark(mark, id: id, ids: ids, input: input, placer: placer) else { continue }
                
                marks.append(read)
            }
        }
        
        let subset = input.reader.ids(input.field("subset"), of: .record).map { Set($0).union(ids.values) }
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
            
            let value = placer.rewritten(field.value, at: field.pointer, ids: ids, input: input)
            let reader = FormReader()
            let proposition = Proposition(Field(value: value, pointer: field.pointer), reader: reader)
            input.take(reader)
            if let label, let proposition {
                items.append(TruthItem(
                    label: label,
                    proposition: proposition,
                    read: value,
                    written: field.value,
                    references: reader.references
                ))
            }
        }
        guard input.reader.problemCount == start, items.count == elements.count else { return nil }
        
        self.world = input.world
        self.marks = marks
        self.names = Dictionary(ids.map { ($0.value, $0.key) }) { first, _ in first }
        self.subset = subset
        self.items = items
        self.isGrounded = isGrounded
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) throws(QuestionRefusal) -> [[JSONMember]] {
        let marked = marks.isEmpty ? world : MarkPlacer(world: world).history(with: marks)
        guard let marked else { throw QuestionRefusal(reasons: [QuestionReason(field: "/marks", problem: .time)]) }
        
        let grounds = TruthGrounds(world: marked, marks: names, subset: subset)
        
        return branches.map { branch in
            let answers = items.map { item in
                let isInCanon = item.references.allSatisfy { $0.reason(of: "", in: marked.canon) == nil }
                let truth = isInCanon ? truth(of: item.proposition, in: branch, over: marked.supervaluation) : nil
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
    
    /// A mark, `{"time": <time>, "occurrence_of"?: <recurrence id>}`, whose time is read with every mark's anchor
    /// written as its event's; `nil` where it is not of its form.
    private static func mark(
        _ field: Field,
        id: String,
        ids: [String: String],
        input: QuestionInput,
        placer: MarkPlacer
    ) -> Mark? {
        guard var object = input.reader.object(field) else { return nil }
        
        let time = object.required("time", in: input.reader).map { time in
            Field(value: placer.rewritten(time.value, at: time.pointer, ids: ids, input: input), pointer: time.pointer)
        }
        // A recurrence of any branches: the mark's event holds in those its recurrence holds in.
        let recurrence = input.reader.id(object.field("occurrence_of"), of: .recurrence(branches: []))
        object.close(in: input.reader)
        let start = input.reader.problemCount
        guard let time, Time(time, reader: input.reader) != nil, input.reader.problemCount == start else { return nil }
        
        return Mark(id: id, time: time.value, occurrenceOf: recurrence)
    }
}
