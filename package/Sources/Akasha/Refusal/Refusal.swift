//
//  Refusal.swift
//  Akasha
//

/// A batch refused at the first phase that finds anything, with every reason that phase finds.
enum Refusal: Error, Equatable {
    // MARK: - Property
    /// Its form and what each field holds, as help gives them, a line inside another indented by two more spaces.
    static let form = #"{"refused": {"phase": <phase>, "reasons": [<reason>]}, "impact"?: <impact>}"#
    static let fields = [
        #"phase: the phase that refused, "shape", "reference", "time" or "checks""#,
        "reasons: every fault the phase finds, each of the form its phase gives",
        "impact: at the checks phase, the impact the batch would have had"
    ]
    
    case shape(PhaseRefusal<ShapeReason>)
    case reference(PhaseRefusal<ReferenceReason>)
    case time(PhaseRefusal<TimeReason>)
    /// Histories exist at the checks phase, so a batch's refusal reports the impact the batch would have had; a world
    /// as stored that `ask` holds to the phases has none.
    case checks(PhaseRefusal<CheckReason>, impact: Impact?)
    
    /// The refusal as JSON.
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
    private func refused(_ phase: String, _ reasons: JSONValue) -> JSONMember {
        let members = [JSONMember(name: "phase", value: .string(phase)), JSONMember(name: "reasons", value: reasons)]
        
        return JSONMember(name: "refused", value: .object(JSONObject(distinct: members)))
    }
}
