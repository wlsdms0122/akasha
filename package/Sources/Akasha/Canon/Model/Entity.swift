//
//  Entity.swift
//  Akasha
//

/// A record of type `entity`.
struct Entity: Equatable {
    // MARK: - Property
    /// Its fields besides `type` and `id`, as help lists them, `"name"?:` an optional one, and lines that say more.
    static let fields = [
        #""kind": <string>, what sort of entity it is; "place" is the one kind Akasha reads"#,
        #""name"?: <string>"#,
        #""aliases"?: [<string>]"#,
        #""within"?: <place id>, a place only: the place that holds it until an event moves it"#,
        #""attributes"?: {<string>: <value>}, its values before any event changes them"#,
        #""relations"?: [{"relation": <string>, "b": <entity id>, "value"?: <value but null>}], it is relation of b "#
            + "before any event changes it"
    ]
    /// Its fields Akasha computes nothing from, which are for people.
    static let unreadFields: Set<String> = ["name", "aliases"]
    
    static let placeKind = "place"
    
    let kind: String
    let name: String?
    let aliases: [String]?
    /// The place that holds it until an event moves it, a place only.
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
        let relationEntries = reader.array(object.field("relations"))?.compactMap { field in
            EntityRelation(field, reader: reader).map { (relation: $0, pointer: field.pointer) }
        }
        reader.consistentChanges((relationEntries ?? []).map { entry in
            let key = [entry.relation.relation, CodePointString(entry.relation.counterpart)]
            
            return (key: key, stage: nil, value: entry.relation.value, isStart: true, pointer: entry.pointer)
        })
        let relations = relationEntries?.map(\.relation)
        guard reader.problemCount == start, let kind else { return nil }
        
        self.kind = kind
        self.name = name
        self.aliases = aliases
        self.within = within
        self.attributes = attributes
        self.relations = relations
    }
    
    // MARK: - Public
    /// The fluents its `attributes` and `relations` start before every point of world time, as the entity `id`'s, each
    /// once.
    func fluents(of id: String) -> [Fluent] {
        var fluents = (attributes?.members ?? []).map { member in
            Fluent.attribute(entity: id, key: CodePointString(member.name), value: member.value)
        }
        for entry in relations ?? [] {
            let fluent = Fluent.relation(
                entity: id,
                relation: entry.relation,
                counterpart: entry.counterpart,
                value: entry.value
            )
            if !fluents.contains(fluent) {
                fluents.append(fluent)
            }
        }
        
        return fluents
    }
    
    // MARK: - Private
}
