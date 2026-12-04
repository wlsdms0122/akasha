//
//  CanonRecord.swift
//  Akasha
//

// A record of the canon: its id, its form, and every id it refers to.
struct CanonRecord: Equatable {
    // MARK: - Property
    let id: String
    let form: RecordForm
    let references: [Reference]
    
    var event: Event? {
        guard case let .event(event) = form else { return nil }
        
        return event
    }
    
    var entity: Entity? {
        guard case let .entity(entity) = form else { return nil }
        
        return entity
    }
    
    // MARK: - Initializer
    init(id: String, form: RecordForm, references: [Reference]) {
        self.id = id
        self.form = form
        self.references = references
    }
    
    // MARK: - Public
    // MARK: - Private
}
