//
//  BranchedConstraint.swift
//  Akasha
//

/// A time constraint a record makes, with the branch it is read in.
struct BranchedConstraint {
    // MARK: - Property
    let constraint: TimeConstraint
    /// `nil` for one that is read in no branch by itself, as where an event lies in time, and in a world without
    /// branches.
    let branch: String?
    
    // MARK: - Initializer
    init(_ constraint: TimeConstraint, in branch: String? = nil) {
        self.constraint = constraint
        self.branch = branch
    }
    
    // MARK: - Public
    /// The constraint `transform` gives of it, read where it is.
    func map(_ transform: (TimeConstraint) -> TimeConstraint) -> BranchedConstraint {
        BranchedConstraint(transform(constraint), in: branch)
    }
    
    // MARK: - Private
}
