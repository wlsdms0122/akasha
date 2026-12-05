//
//  Refusal.swift
//  Akasha
//

/// A batch refused at the first stage that finds anything (AKASHA-1, Validation), with every reason that stage finds.
enum Refusal: Error, Equatable {
    // MARK: - Property
    case shape(StageRefusal<ShapeReason>)
    case reference(StageRefusal<ReferenceReason>)
    case time(StageRefusal<TimeReason>)
    /// Histories exist at the checks stage, so a batch's refusal reports the impact the batch would have had; a world
    /// as stored that `ask` holds to the stages has none (AKASHA-7, Reading and changing the world).
    case checks(StageRefusal<CheckReason>, impact: Impact?)
    
    /// As AKASHA-1, Refusals, writes it.
    var json: JSONValue {
        switch self {
        case let .shape(refusal):
            return .object(JSONObject(distinct: [refused("shape", refusal.json)]))
            
        case let .reference(refusal):
            return .object(JSONObject(distinct: [refused("reference", refusal.json)]))
            
        case let .time(refusal):
            return .object(JSONObject(distinct: [refused("time", refusal.json)]))
            
        case let .checks(refusal, impact):
            let impact = impact.map { [JSONMember(name: "impact", value: $0.json)] } ?? []
            
            return .object(JSONObject(distinct: [refused("checks", refusal.json)] + impact))
        }
    }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
    private func refused(_ stage: String, _ reasons: JSONValue) -> JSONMember {
        let members = [JSONMember(name: "stage", value: .string(stage)), JSONMember(name: "reasons", value: reasons)]
        
        return JSONMember(name: "refused", value: .object(JSONObject(distinct: members)))
    }
}
