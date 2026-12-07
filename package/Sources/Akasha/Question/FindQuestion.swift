//
//  FindQuestion.swift
//  Akasha
//

/// `find`: every record whose id, `name`, an alias, `summary` or `question` contains the text, of those `select` picks,
/// with `branch` only those that hold in it.
struct FindQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = true
    static let list: String? = "ids"
    static let input = #"{"text": <string>, "select"?: <select>}"#
    static let answer = #"{"ids": [<id>]}"#
    static let answerFields = [
        "ids: every record whose id, name, an alias, summary or question contains the text, of those select "
            + #"picks; with a select that holds place or during, each is {"id": <id>, "picked": <truth>}"#
    ]
    
    private let world: WorldHistory
    private let text: [Unicode.Scalar]
    private let selection: SelectionReader
    
    var readsHistories: Bool {
        selection.readsHistories
    }
    
    var isAnsweredOnceAsAsked: Bool {
        !selection.readsHistories
    }
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let text = input.reader.string(input.required("text"))
        let selectField = input.field("select")
        let types = RecordType.allCases.map(\.rawValue)
        let selection = Selection(selectField, types: types, reader: input.reader)
        guard let text, selectField == nil || selection != nil else { return nil }
        
        self.world = input.world
        self.text = Array(text.unicodeScalars)
        self.selection = SelectionReader(selection, world: input.world)
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        branches.map { branch in
            let ids = world.canon.records.compactMap { record -> JSONValue? in
                guard record.holds(in: branch), texts(of: record).contains(where: { contains($0) }) else { return nil }
                
                let events = record.event == nil ? [] : [record.id]
                let picked = selection.truth(of: record.type, resting: events, in: branch)
                guard picked != .false else { return nil }
                guard selection.readsHistories else { return .string(record.id) }
                
                return selection.entry([JSONMember(name: "id", value: .string(record.id))], picked: picked)
            }
            
            return [JSONMember(name: "ids", value: .array(ids))]
        }
    }
    
    // MARK: - Private
    /// Its id and the strings of its `name`, `aliases`, `summary` and `question`, as written.
    private func texts(of record: CanonRecord) -> [String] {
        var texts = [record.id]
        for name in ["name", "summary", "question"] {
            if case let .string(text)? = record.object[name] {
                texts.append(text)
            }
        }
        if case let .array(aliases)? = record.object["aliases"] {
            for alias in aliases {
                if case let .string(text) = alias {
                    texts.append(text)
                }
            }
        }
        
        return texts
    }
    
    /// Whether the text's code points occur in `other` in a row.
    private func contains(_ other: String) -> Bool {
        let scalars = Array(other.unicodeScalars)
        guard scalars.count >= text.count else { return false }
        
        return (0...(scalars.count - text.count)).contains { start in
            scalars[start..<(start + text.count)].elementsEqual(text)
        }
    }
}
