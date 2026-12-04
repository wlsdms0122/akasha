//
//  StageChange.swift
//  Akasha
//

// What an `exists` effect does to its entity's being in world time, one of its three forms (AKASHA-8, Stages and
// personal time).
enum StageChange: Equatable {
    // MARK: - Property
    // The start of the entity's first stage, at the start of its event.
    case firstStart
    // A stop at the end of its event, of the stage the start in `stage` begins where given.
    case stop(stage: String?)
    // The start of a later stage, continuing the personal time from the stop of the entity the event `from` holds.
    case laterStart(from: String, lived: Span?)
    
    var isStart: Bool {
        guard case .stop = self else { return true }
        
        return false
    }
    
    // MARK: - Initializer
    // `ends` with `from` or `lived`, `stage` without `ends`, or `lived` without `from` is no form of the three.
    init?(_ object: inout FieldObject, entity: String?, branches: [String]?, reader: FormReader) {
        let ends = reader.flag(object.field("ends"), holding: true)
        let stage = reader.stage(object.field("stage"), of: entity)
        let continued = entity.map { ReferenceRequirement.stop(of: $0, branches: branches) } ?? .event
        let from = reader.id(object.field("from"), of: continued)
        let lived = Span(object.field("lived"), reader: reader)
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
}
