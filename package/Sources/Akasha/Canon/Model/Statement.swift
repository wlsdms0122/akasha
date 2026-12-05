//
//  Statement.swift
//  Akasha
//

/// A record of type `statement`: a proposition the canon asserts (AKASHA-2, Statements).
struct Statement: Equatable {
    // MARK: - Property
    let holds: Proposition
    /// The branches it holds in, every branch where `nil` (AKASHA-9).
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
    /// Whether it holds in `branch` (AKASHA-9, What holds in a branch); `nil` is the one branch of a world without
    /// branches.
    func holds(in branch: String?) -> Bool {
        guard let branch else { return true }
        
        return branches?.contains(branch) ?? true
    }
    
    // MARK: - Private
}
