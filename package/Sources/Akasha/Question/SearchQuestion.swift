//
//  SearchQuestion.swift
//  Akasha
//

/// `search` (AKASHA-6, Questions, Search): the records whose text matches the input's, best first, as a reference
/// answer. A record's text is its id, `name`, aliases, `summary`, `question` and, for a rule, `text`; with `branch`
/// only the records that hold in it count.
///
/// The ranking: the input's text, in lower case, is split at white space into terms. A record matches where one of its
/// fields holds a term. Its score is, for each term, the times the term occurs in each field, without overlap, 3 for
/// each in its id, `name` or an alias and 1 for each in another field, plus 10 for each field equal to the whole input
/// text in lower case. Hits are ordered by descending score and then by id, at most `limit` of them.
struct SearchQuestion: Question {
    // MARK: - Property
    static let isAnsweredOnce = true
    static let input = #"{"text": <string>, "limit"?: <positive integer>}"#
    static let answer = "records ranked by how well their text matches the text, best first"
    
    private let world: WorldHistory
    private let text: String
    private let limit: Int?
    
    // MARK: - Initializer
    init?(_ input: QuestionInput) {
        let text = input.reader.string(input.required("text"))
        let limitField = input.field("limit")
        let limit = input.reader.positiveInteger(limitField)
        guard let text, limitField == nil || limit != nil else { return nil }
        
        self.world = input.world
        self.text = text.lowercased()
        self.limit = limit
    }
    
    // MARK: - Public
    func answers(in branches: [String?]) -> [[JSONMember]] {
        let terms = text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        
        return branches.map { branch in
            let hits = world.canon.records.compactMap { record -> (id: String, score: Int)? in
                guard record.holds(in: branch) else { return nil }
                
                let score = score(of: record, terms: terms)
                
                return score > 0 ? (id: record.id, score: score) : nil
            }
            let sorted = hits.sorted { first, second in
                guard first.score == second.score else { return first.score > second.score }
                
                return first.id.utf8.lexicographicallyPrecedes(second.id.utf8)
            }
            let kept = limit.map { Array(sorted.prefix($0)) } ?? sorted
            let values = kept.map { hit in
                JSONValue.object(JSONObject(distinct: [
                    JSONMember(name: "id", value: .string(hit.id)),
                    JSONMember(name: "score", value: JSONValue(hit.score))
                ]))
            }
            
            return [
                JSONMember(name: "reference", value: .bool(true)),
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
