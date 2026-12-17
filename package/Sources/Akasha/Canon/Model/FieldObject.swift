//
//  FieldObject.swift
//  Akasha
//

/// An object being read into a form: it remembers the names its form gives, so that every other member is `extra`.
struct FieldObject {
    // MARK: - Property
    let pointer: JSONPointer
    
    private let object: JSONObject
    private var given: [String] = []
    
    // MARK: - Initializer
    init(object: JSONObject, pointer: JSONPointer) {
        self.object = object
        self.pointer = pointer
    }
    
    // MARK: - Public
    func holds(_ name: String) -> Bool {
        object[name] != nil
    }
    
    /// The names among `names` it holds, in the order of `names`.
    func held(among names: [String]) -> [String] {
        names.filter { holds($0) }
    }
    
    /// The member `name`, which its form gives, where it holds one.
    mutating func field(_ name: String) -> Field? {
        given.append(name)
        guard let value = object[name] else { return nil }
        
        return Field(value: value, pointer: pointer.appending(name))
    }
    
    mutating func required(_ name: String, in reader: FormReader) -> Field? {
        let field = field(name)
        if field == nil {
            reader.report(.missing, at: pointer.appending(name))
        }
        
        return field
    }
    
    /// Reports every member its form does not give.
    func close(in reader: FormReader) {
        for member in object.members where !given.contains(where: { $0.utf8.elementsEqual(member.name.utf8) }) {
            reader.report(.extra, at: pointer.appending(member.name))
        }
    }
    
    // MARK: - Private
}
