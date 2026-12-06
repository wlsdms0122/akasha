//
//  Statement.swift
//  Akasha
//

/// A record of type `statement`: a proposition the canon asserts.
struct Statement: Equatable {
    // MARK: - Property
    /// Its fields besides `type` and `id`, as help lists them, `"name"?:` an optional one, and lines that say more.
    static let fields = [
        #""holds": <proposition>, what the canon asserts: only the histories where it is true are left"#,
        #""branches"?: [<branch id>], as for an event"#
    ]
    
    let holds: Proposition
    /// The branches it holds in, every branch where `nil`.
    let branches: [String]?
    
    // MARK: - Initializer
    init?(_ object: inout FieldObject, reader: FormReader) {
        let start = reader.problemCount
        let holds = Proposition(object.required("holds", in: reader), reader: reader)
        let branches = reader.branches(object.field("branches"))
        guard reader.problemCount == start, let holds else { return nil }
        
        self.holds = holds
        self.branches = branches
    }
    
    // MARK: - Public
    /// Whether it holds in `branch`; `nil` is the one branch of a world without branches.
    func holds(in branch: String?) -> Bool {
        guard let branch else { return true }
        
        return branches?.contains(branch) ?? true
    }
    
    // MARK: - Private
}
