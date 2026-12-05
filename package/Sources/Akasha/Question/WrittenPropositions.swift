//
//  WrittenPropositions.swift
//  Akasha
//

/// The propositions the records and an item write inside others, each with the JSON it is written as, by which a
/// thing of grounds names a proposition known or believed (AKASHA-6, Grounds).
struct WrittenPropositions {
    // MARK: - Property
    /// The members whose value is a proposition inside another form.
    private static let names: Set<String> = ["that", "holds", "claim", "not"]
    
    private let written: [(proposition: Proposition, json: JSONValue)]
    
    // MARK: - Initializer
    /// From each record of `canon`, and from an item read from `read` and written as `written`, which differ where
    /// marks are rewritten as their events.
    init(canon: Canon, read: JSONValue, written: JSONValue) {
        var pairs: [(proposition: Proposition, json: JSONValue)] = []
        Self.gather(read: read, written: written, into: &pairs)
        for record in canon.records {
            Self.gather(read: .object(record.object), written: .object(record.object), into: &pairs)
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
        read: JSONValue,
        written: JSONValue,
        into pairs: inout [(proposition: Proposition, json: JSONValue)]
    ) {
        switch (read, written) {
        case let (.object(read), .object(written)):
            for member in read.members {
                let counterpart = written[member.name] ?? member.value
                if names.contains(member.name) {
                    let field = Field(value: member.value, pointer: JSONPointer())
                    if let proposition = Proposition(field, reader: FormReader()) {
                        pairs.append((proposition: proposition, json: counterpart))
                    }
                }
                gather(read: member.value, written: counterpart, into: &pairs)
            }
            
        case let (.array(read), .array(written)) where read.count == written.count:
            for (element, counterpart) in zip(read, written) {
                gather(read: element, written: counterpart, into: &pairs)
            }
            
        default:
            break
        }
    }
}
