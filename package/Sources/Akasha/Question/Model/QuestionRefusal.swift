//
//  QuestionRefusal.swift
//  Akasha
//

/// A question refused (AKASHA-6, Answers), with one reason for each value at fault, in order, each once.
struct QuestionRefusal: Error, Equatable {
    // MARK: - Property
    let reasons: [QuestionReason]
    
    var json: JSONValue {
        let refused = JSONObject(distinct: [
            JSONMember(name: "phase", value: .string("question")),
            JSONMember(name: "reasons", value: .array(reasons.map(\.json)))
        ])
        
        return .object(JSONObject(distinct: [JSONMember(name: "refused", value: .object(refused))]))
    }
    
    // MARK: - Initializer
    init(reasons: [QuestionReason]) {
        var ordered: [QuestionReason] = []
        for reason in reasons.sorted(by: { $0.precedes($1) }) where ordered.last != reason {
            ordered.append(reason)
        }
        self.reasons = ordered
    }
    
    // MARK: - Public
    // MARK: - Private
}
