//
//  EntityReference.swift
//  Akasha
//

/// A reference to a stage of an entity (AKASHA-8, References to an entity), `stage` naming the start that begins it.
struct EntityReference: Equatable {
    // MARK: - Property
    let entity: String
    let stage: String?
    
    // MARK: - Initializer
    /// An entity reference of AKASHA-5, Effects: an entity id, or `{"entity": <id>, "stage": <event id>}`.
    init?(_ field: Field, reader: FormReader) {
        guard case .object = field.value else {
            guard let entity = reader.id(field, of: .entity) else { return nil }
            
            self.init(entity: entity, stage: nil)
            return
        }
        
        self.init(entry: field, reader: reader, needsStage: true)
    }
    
    /// An entry of an event's `involves`: `{"entity": <id>, "stage"?: <event id>}`.
    init?(entry field: Field, reader: FormReader) {
        self.init(entry: field, reader: reader, needsStage: false)
    }
    
    private init?(entry field: Field, reader: FormReader, needsStage: Bool) {
        guard var object = reader.object(field) else { return nil }
        
        let start = reader.problemCount
        let entity = reader.id(object.required("entity", in: reader), of: .entity)
        let stageField = needsStage ? object.required("stage", in: reader) : object.field("stage")
        let stage = reader.stage(stageField, of: entity)
        object.close(in: reader)
        guard reader.problemCount == start, let entity else { return nil }
        
        self.init(entity: entity, stage: stage)
    }
    
    private init(entity: String, stage: String?) {
        self.entity = entity
        self.stage = stage
    }
    
    // MARK: - Public
    // MARK: - Private
}
