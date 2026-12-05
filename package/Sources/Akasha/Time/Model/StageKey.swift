//
//  StageKey.swift
//  Akasha
//

/// A stage of an entity (AKASHA-8, Stages and personal time), by the event that holds the start beginning it; `nil`
/// for a first stage whose start is not recorded.
struct StageKey: Hashable {
    // MARK: - Property
    let entity: String
    let start: String?
    
    // MARK: - Initializer
    init(entity: String, start: String?) {
        self.entity = entity
        self.start = start
    }
    
    // MARK: - Public
    // MARK: - Private
}
