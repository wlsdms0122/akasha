//
//  SearchQuestion.swift
//  Akasha
//

/// The `search` question. The ranking chosen here: the input's text, in lower case, is split at white space into terms,
/// and a record scores, for each term, 3 for each time it occurs without overlap in the id, `name` or an alias and 1 in
/// another field, plus 10 for each field equal to the whole text in lower case.
struct SearchQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = true
    static let input = #"{"text": <string>, "limit"?: <positive integer>, "select"?: <select>}"#
    static let answer = #"{"exact": false, "hits": [{"id": <id>, "score": <number>}]}"#
    static let answerFields = [
        "exact: always false: which records match, their order and their scores are this implementation's choice",
        "hits: the records whose text matches the text, of those select picks, best first, at most limit of them",
        "  id: the record",
        "  score: how well it matches, which orders the hits of this answer alone"
    ]
    
    var readsHistories: Bool {
        selection.readsHistories
    }
    
    var isAnsweredOnceAsAsked: Bool {
        !selection.readsHistories
    }
    
    private let world: WorldHistory
    private let text: String
    private let limit: Int?
    private let selection: SelectionReader
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let text = input.reader.string(input.required("text"))
        let limitField = input.field("limit")
        let limit = input.reader.positiveInteger(limitField)
        let selectField = input.field("select")
        let types = RecordType.allCases.map(\.rawValue)
        let selection = Selection(selectField, types: types, reader: input.reader)
        guard let text, limitField == nil || limit != nil, selectField == nil || selection != nil else { return nil }
        
        self.world = input.world
        self.text = text.lowercased()
        self.limit = limit
        self.selection = SelectionReader(selection, world: input.world)
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let terms = text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        
        return branches.map { branch in
            let hits = world.canon.records.compactMap { record -> (id: String, score: Int, picked: Truth)? in
                guard record.holds(in: branch) else { return nil }
                
                let score = score(of: record, terms: terms)
                guard score > 0 else { return nil }
                
                let events = record.event == nil ? [] : [record.id]
                let picked = selection.truth(of: record.type, resting: events, in: branch)
                
                return picked == .false ? nil : (id: record.id, score: score, picked: picked)
            }
            let sorted = hits.sorted { first, second in
                guard first.score == second.score else { return first.score > second.score }
                
                return first.id.utf8.lexicographicallyPrecedes(second.id.utf8)
            }
            let kept = limit.map { Array(sorted.prefix($0)) } ?? sorted
            let values = kept.map { hit in
                selection.entry(
                    [
                        JSONMember(name: "id", value: .string(hit.id)),
                        JSONMember(name: "score", value: JSONValue(hit.score))
                    ],
                    picked: hit.picked
                )
            }
            
            return [
                JSONMember(name: "exact", value: .bool(false)),
                JSONMember(name: "hits", value: .array(values))
            ]
        }
    }
    
    // MARK: - Private
    private func score(of record: CanonRecord, terms: [String]) -> Int {
        var score = 0
        for (field, weight) in fields(of: record) {
            let lowered = field.lowercased()
            if lowered == text {
                score += 10
            }
            for term in terms {
                score += weight * occurrences(of: term, in: lowered)
            }
        }
        
        return score
    }
    
    /// The record's text, each field with the weight of a term found in it.
    private func fields(of record: CanonRecord) -> [(String, Int)] {
        var fields = [(record.id, 3)]
        let names: [(String, Int)] = [("name", 3), ("summary", 1), ("question", 1)]
        for (name, weight) in names {
            if case let .string(value)? = record.object[name] {
                fields.append((value, weight))
            }
        }
        if case let .array(aliases)? = record.object["aliases"] {
            for alias in aliases {
                if case let .string(value) = alias {
                    fields.append((value, 3))
                }
            }
        }
        if case .string("rule")? = record.object["type"], case let .string(value)? = record.object["text"] {
            fields.append((value, 1))
        }
        
        return fields
    }
    
    /// The times the term's code points occur in a row in the field, without overlap.
    private func occurrences(of term: String, in field: String) -> Int {
        let scalars = Array(field.unicodeScalars)
        let wanted = Array(term.unicodeScalars)
        guard !wanted.isEmpty else { return 0 }
        
        var count = 0
        var index = 0
        while index + wanted.count <= scalars.count {
            if scalars[index..<(index + wanted.count)].elementsEqual(wanted) {
                count += 1
                index += wanted.count
            } else {
                index += 1
            }
        }
        
        return count
    }
}
