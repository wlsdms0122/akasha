//
//  ReferenceRequirement.swift
//  Akasha
//

// What the record an id names must be (AKASHA-5, Fields; AKASHA-1, Refusals, `"mismatch"`).
enum ReferenceRequirement: Equatable {
    // MARK: - Property
    // Any record, as an open question's `about` names.
    case record
    case entity
    // An entity of kind `place`.
    case place
    case event
    case recurrence
    case branch
    case calendar
    // An event that holds a start of the entity: a `stage` (AKASHA-8, References to an entity).
    case start(of: String)
    // An event that holds exactly one stop of the entity, the `from` of an `exists` effect of an event holding in
    // `branches`, every branch where `nil` (AKASHA-8, Stages and personal time; AKASHA-9, Stages across branches).
    case stop(of: String, branches: [String]?)
    
    // MARK: - Initializer
    // MARK: - Public
    func isMet(by record: CanonRecord, in canon: Canon) -> Bool {
        switch self {
        case .record:
            return true
            
        case .entity:
            return record.entity != nil
            
        case .place:
            return record.entity?.isPlace == true
            
        case .event:
            return record.event != nil
            
        case .recurrence:
            return record.form == .recurrence
            
        case .branch:
            guard case .branch = record.form else { return false }
            
            return true
            
        case .calendar:
            return record.form == .calendar
            
        case let .start(entity):
            return record.event?.stageChanges(of: entity).contains { $0.isStart } == true
            
        case let .stop(entity, branches):
            guard let event = record.event, event.stageChanges(of: entity).filter({ !$0.isStart }).count == 1 else {
                return false
            }
            
            // AKASHA-9, Stages across branches: a stop in several branches is continued only in the branches it
            // holds in.
            let stopBranches = event.branches ?? canon.branches
            let startBranches = branches ?? canon.branches
            
            return stopBranches.count <= 1 || startBranches.allSatisfy { stopBranches.contains($0) }
        }
    }
    
    // MARK: - Private
}
