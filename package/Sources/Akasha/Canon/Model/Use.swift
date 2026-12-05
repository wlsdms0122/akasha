//
//  Use.swift
//  Akasha
//

/// An entry of an event's `uses`: a stage of the entity acts on knowing the event `of` names or the proposition
/// `that` gives, exactly one of them (AKASHA-5, Events; AKASHA-4).
struct Use: Equatable {
    // MARK: - Property
    let entity: String
    let stage: String?
    let knowledge: Knowledge
    
    // MARK: - Initializer
    init?(_ field: Field, reader: FormReader) {
        guard var object = reader.object(field) else { return nil }
        
        let start = reader.problemCount
        let entity = reader.id(object.required("entity", in: reader), of: .entity)
        let stage = reader.stage(object.field("stage"), of: entity)
        let knowledge = Knowledge(&object, eventName: "of", reader: reader)
        object.close(in: reader)
        guard reader.problemCount == start, let entity, let knowledge else { return nil }
        
        self.entity = entity
        self.stage = stage
        self.knowledge = knowledge
    }
    
    // MARK: - Public
    // MARK: - Private
}
