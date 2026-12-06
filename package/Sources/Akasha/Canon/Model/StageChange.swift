//
//  StageChange.swift
//  Akasha
//

/// What an `exists` effect does to its entity's being in world time, one of its three forms (AKASHA-8, Stages and
/// personal time).
enum StageChange: Equatable {
    // MARK: - Property
    /// The start of the entity's first stage, at the start of its event.
    case firstStart
    /// A stop at the end of its event, of the stage the start in `stage` begins where given.
    case stop(stage: String?)
    /// The start of a later stage, continuing the greatest personal time at the stops of the entity the events of
    /// `from` hold, in the order recorded.
    case laterStart(from: [String], lived: SpanRange?)
    
    var isStart: Bool {
        guard case .stop = self else { return true }
        
        return false
    }
    
    // MARK: - Initializer
    /// `ends` with `from` or `lived`, `stage` without `ends`, or `lived` without `from` is no form of the three. `from`
    /// is one event id or an array of at least one, each once.
    init?(_ object: inout FieldObject, entity: String?, branches: [String]?, reader: FormReader) {
        let ends = reader.flag(object.field("ends"), holding: true)
        let stage = reader.stage(object.field("stage"), of: entity)
        let continued = entity.map { ReferenceRequirement.stop(of: $0, branches: branches) } ?? .event
        let from = Self.stops(object.field("from"), of: continued, reader: reader)
        let lived = SpanRange(object.field("lived"), reader: reader)
        let holdsEnds = object.holds("ends")
        let holdsFrom = object.holds("from")
        let holdsLived = object.holds("lived")
        if holdsEnds && (holdsFrom || holdsLived) || object.holds("stage") && !holdsEnds || holdsLived && !holdsFrom {
            reader.report(.form, at: object.pointer)
        }
        
        if ends {
            self = .stop(stage: stage)
        } else if let from {
            self = .laterStart(from: from, lived: lived)
        } else {
            self = .firstStart
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    private static func stops(_ field: Field?, of requirement: ReferenceRequirement, reader: FormReader) -> [String]? {
        guard let field else { return nil }
        guard case .array = field.value else { return reader.id(field, of: requirement).map { [$0] } }
        
        return reader.distinctIds(field, of: requirement)
    }
}
