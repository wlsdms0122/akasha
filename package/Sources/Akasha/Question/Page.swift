//
//  Page.swift
//  Akasha
//

/// A list question's `page`: the part of its list the answer gives, at most `size` entries after the first `skip`.
struct Page {
    // MARK: - Property
    let size: Int
    let skip: Int
    
    // MARK: - Initializer
    /// An object holding `size`, a positive integer, `skip`, where given, an integer not below 0, else `"form"` at it,
    /// and no other member. `skip` is 0 where not given.
    init?(_ field: Field?, reader: FormReader) {
        guard let field, var object = reader.object(field) else { return nil }
        
        let size = reader.positiveInteger(object.required("size", in: reader))
        let skipField = object.field("skip")
        var skip = reader.integer(skipField)
        object.close(in: reader)
        if let skipField, let given = skip, given < 0 {
            reader.report(.form, at: skipField.pointer)
            skip = nil
        }
        guard let size, skipField == nil || skip != nil else { return nil }
        
        self.size = size
        self.skip = skip ?? 0
    }
    
    // MARK: - Public
    /// The members of an answer with its list `list` holding only the entries at the page's positions in its order,
    /// and, where entries follow them, `more` after it, the count of those.
    func cut(_ members: [JSONMember], list: String) -> [JSONMember] {
        members.flatMap { member -> [JSONMember] in
            guard member.name.utf8.elementsEqual(list.utf8), case let .array(entries) = member.value else {
                return [member]
            }
            
            let start = min(skip, entries.count)
            let end = start + min(size, entries.count - start)
            let page = JSONMember(name: list, value: .array(Array(entries[start..<end])))
            guard end < entries.count else { return [page] }
            
            return [page, JSONMember(name: "more", value: JSONValue(entries.count - end))]
        }
    }
    
    // MARK: - Private
}
