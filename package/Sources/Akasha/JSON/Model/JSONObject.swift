//
//  JSONObject.swift
//  Akasha
//

struct JSONObject: Equatable, Sendable {
    // MARK: - Property
    /// In ascending code point order of their names, which is the order of their UTF-8 bytes; the text forms write
    /// them so, and two objects of equal members hold them alike.
    let members: [JSONMember]
    
    // MARK: - Initializer
    init?(members: [JSONMember]) {
        let members = members.sorted { $0.name.utf8.lexicographicallyPrecedes($1.name.utf8) }
        let names = members.map { Array($0.name.utf8) }
        guard !zip(names, names.dropFirst()).contains(where: { $0 == $1 }) else { return nil }
        
        self.members = members
    }
    
    /// Members whose names the code gives, no two alike.
    init(distinct members: [JSONMember]) {
        guard let object = JSONObject(members: members) else { preconditionFailure("two members of one name") }
        
        self = object
    }
    
    // MARK: - Public
    subscript(name: String) -> JSONValue? {
        members.first { $0.name.utf8.elementsEqual(name.utf8) }?.value
    }
    
    // MARK: - Private
}
