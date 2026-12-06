//
//  PhaseRefusal.swift
//  Akasha
//

/// What one phase finds: every reason, which a refusal at that phase lists.
struct PhaseRefusal<Reason: PhaseReason>: Error, Equatable {
    // MARK: - Property
    /// In the order of AKASHA-1, Refusals, no two equal.
    let reasons: [Reason]
    
    var json: JSONValue {
        .array(reasons.map { .object(JSONObject(distinct: $0.members)) })
    }
    
    // MARK: - Initializer
    init(reasons: [Reason]) {
        self.reasons = ReasonOrder().arrange(reasons)
    }
    
    // MARK: - Public
    // MARK: - Private
}
