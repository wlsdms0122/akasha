//
//  Entity.swift
//  Akasha
//

/// A record of type `entity` (AKASHA-5, Entities).
struct Entity: Equatable {
    // MARK: - Property
    static let placeKind = "place"
    
    let kind: String
    let name: String?
    let aliases: [String]?
    /// The place that holds it until an event moves it, a place only (AKASHA-11, Event fields read here).
    let within: String?
    let attributes: JSONObject?
    let relations: [EntityRelation]?
    
    var isPlace: Bool {
        kind == Entity.placeKind
    }
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        let start = reader.problemCount
        let kind = reader.string(object.required("kind", in: reader))
        let name = reader.string(object.field("name"))
        let aliases = reader.strings(object.field("aliases"))
        // Another kind does not give `within`, so it is `extra` there.
        let within = kind == Entity.placeKind ? reader.id(object.field("within"), of: .place) : nil
        let attributes = reader.jsonObject(object.field("attributes"))
        let relations = reader.array(object.field("relations"))?.compactMap { EntityRelation($0, reader: reader) }
        guard reader.problemCount == start, let kind else { return nil }
        
        self.kind = kind
        self.name = name
        self.aliases = aliases
        self.within = within
        self.attributes = attributes
        self.relations = relations
    }
    
    // MARK: - Public
    // MARK: - Private
}
