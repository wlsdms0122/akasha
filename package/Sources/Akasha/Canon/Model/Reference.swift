//
//  Reference.swift
//  Akasha
//

/// An id a record refers to, where, and what the record it names must be (AKASHA-1, Validation, the reference phase).
struct Reference: Equatable {
    // MARK: - Property
    let pointer: JSONPointer
    let target: String
    let requirement: ReferenceRequirement
    
    // MARK: - Initializer
    init(pointer: JSONPointer, target: String, requirement: ReferenceRequirement) {
        self.pointer = pointer
        self.target = target
        self.requirement = requirement
    }
    
    // MARK: - Public
    /// The reason at the reference phase of the record `id` holding it, `nil` where the record it names meets it.
    func reason(of id: String, in canon: Canon) -> ReferenceReason? {
        guard let record = canon.record(target) else {
            return ReferenceReason(id: id, field: pointer.text, target: target, problem: .absent)
        }
        guard !requirement.isMet(by: record, in: canon) else { return nil }
        
        return ReferenceReason(id: id, field: pointer.text, target: target, problem: .mismatch)
    }
    
    // MARK: - Private
}
