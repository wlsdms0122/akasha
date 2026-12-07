//
//  WrittenPropositions.swift
//  Akasha
//

/// The propositions the records and an item write inside others, each with the JSON it is written as, by which a
/// thing of grounds names a proposition known or believed.
struct WrittenPropositions {
    // MARK: - Property
    /// The members whose value is a proposition inside another form.
    private static let names: Set<String> = ["that", "holds", "not"]
    
    private let written: [(proposition: Proposition, json: JSONValue)]
    
    // MARK: - Initializer
    /// From each record of `canon`, and from an item written as `item`, whose anchors may name the marks `marks` gives,
    /// the id of each mark's event by its name.
    init(canon: Canon, item: JSONValue, marks: [String: String]) {
        var pairs: [(proposition: Proposition, json: JSONValue)] = []
        Self.gather(item, marks: marks, into: &pairs)
        for record in canon.records {
            Self.gather(.object(record.object), marks: [:], into: &pairs)
        }
        
        self.written = pairs
    }
    
    // MARK: - Public
    /// The JSON the proposition is written as; `nil` where neither the records nor the item write it.
    func json(of proposition: Proposition) -> JSONValue? {
        written.first { $0.proposition == proposition }?.json
    }
    
    // MARK: - Private
    private static func gather(
        _ value: JSONValue,
        marks: [String: String],
        into pairs: inout [(proposition: Proposition, json: JSONValue)]
    ) {
        switch value {
        case let .object(object):
            for member in object.members {
                if names.contains(member.name) {
                    let field = Field(value: member.value, pointer: JSONPointer())
                    if let proposition = Proposition(field, reader: FormReader(marks: marks)) {
                        pairs.append((proposition: proposition, json: member.value))
                    }
                }
                gather(member.value, marks: marks, into: &pairs)
            }
            
        case let .array(elements):
            for element in elements {
                gather(element, marks: marks, into: &pairs)
            }
            
        default:
            break
        }
    }
}
