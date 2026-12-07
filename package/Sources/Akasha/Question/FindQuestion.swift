//
//  FindQuestion.swift
//  Akasha
//

/// `find`: every record whose id, `name`, an alias, `summary` or `question` contains the text, with `branch` only those
/// that hold in it.
struct FindQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = true
    static let input = #"{"text": <string>}"#
    static let answer = #"{"ids": [<id>]}"#
    static let answerFields = [
        "ids: every record whose id, name, an alias, summary or question contains the text"
    ]
    
    private let world: WorldHistory
    private let text: [Unicode.Scalar]
    
    var readsHistories: Bool {
        false
    }
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        guard let text = input.reader.string(input.required("text")) else { return nil }
        
        self.world = input.world
        self.text = Array(text.unicodeScalars)
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        branches.map { branch in
            let ids = world.canon.records.filter { record in
                record.holds(in: branch) && texts(of: record).contains { contains($0) }
            }
            
            return [JSONMember(name: "ids", value: .array(ids.map { .string($0.id) }))]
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
